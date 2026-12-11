import { Given, When, Then, After } from '@cucumber/cucumber';
import assert from 'node:assert/strict';
import { spawn, spawnSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, readFileSync, writeFileSync, existsSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { ROOT } from './world.mjs';

function git(world, ...args) {
  const result = spawnSync('git', ['-C', world.repo, '-c', 'user.name=test', '-c', 'user.email=test@localhost', ...args], { encoding: 'utf8' });
  assert.equal(result.status, 0, result.stderr);
}

Given('le niveau 1 a préparé et contrôlé ses branches, Microcks rejetant {string}', function (api) {
  git(this, 'init', '-q', '-b', 'main');
  git(this, 'add', '-A');
  git(this, 'commit', '-q', '-m', 'contracts');
  const origin = mkdtempSync(join(tmpdir(), 'maw-origin-'));
  spawnSync('git', ['init', '-q', '--bare', origin]);
  git(this, 'remote', 'add', 'origin', origin);
  assert.equal(this.run('level1.sh', [this.repo, this.out]).status, 0);
  assert.equal(this.run('level1-branches.sh', [this.repo, this.out]).status, 0);
  // The checks themselves are scenarios of their own: here only their verdict matters.
  mkdirSync(join(this.out, api, 'judgement'), { recursive: true });
  writeFileSync(join(this.out, api, 'checks.json'), JSON.stringify({ lint: 'passed', microcks: 'failed' }));
  writeFileSync(join(this.out, api, 'judgement', 'judgement.json'), JSON.stringify({
    apis: [{ name: api, success: false, failures: [{ operation: 'GET /x', example: 'nominal', message: 'required property' }] }],
  }));
});

When('le niveau 1 ouvre ses pull requests sur Azure Repos', async function () {
  const port = 18000 + Math.floor(Math.random() * 1000);
  this.record = join(this.repo, 'azure-repos.jsonl');
  this.azure = spawn('python3', [join(ROOT, 'features', 'support', 'azure-repos.py'), String(port), this.record], { stdio: 'ignore' });
  for (let i = 0; i < 50 && spawnSync('curl', ['-sf', `http://127.0.0.1:${port}/`]).status !== 0; i++) {
    await new Promise((done) => setTimeout(done, 100));
  }
  this.result = this.run('open-level1-prs.sh', [this.repo, this.out], {
    FORGE: 'azure-devops', TF_BUILD: 'True', BASE_BRANCH: 'main',
    SYSTEM_ACCESSTOKEN: 'build-token', SYSTEM_COLLECTIONURI: `http://127.0.0.1:${port}/acme/`,
    SYSTEM_TEAMPROJECT: 'Contracts', BUILD_REPOSITORY_ID: 'repo-id', NO_PROXY: '127.0.0.1', no_proxy: '127.0.0.1',
  });
  assert.equal(this.result.status, 0, this.result.stdout + this.result.stderr);
});

After(function () {
  this.azure?.kill();
});

function created(world) {
  assert.ok(existsSync(world.record), world.result.stdout + world.result.stderr);
  return readFileSync(world.record, 'utf8').trim().split('\n').map((line) => JSON.parse(line));
}

Then('Azure Repos reçoit une pull request brouillon de {string} vers {string}', function (branch, base) {
  const [request] = created(this);
  assert.equal(request.path, '/acme/Contracts/_apis/git/repositories/repo-id/pullrequests?api-version=7.1');
  assert.equal(request.authorization, 'Bearer build-token');
  assert.equal(request.sourceRefName, `refs/heads/${branch}`);
  assert.equal(request.targetRefName, `refs/heads/${base}`);
  assert.equal(request.isDraft, true);
  this.request = request;
});

Then('elle porte les labels {string} et {string}', function (first, second) {
  assert.deepEqual(this.request.labels.map((label) => label.name), [first, second]);
});
