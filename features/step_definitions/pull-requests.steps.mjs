import { Given, When, Then, After } from '@cucumber/cucumber';
import assert from 'node:assert/strict';
import { spawn, spawnSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync, existsSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { ROOT } from './world.mjs';
import { yamlOf } from './branches.steps.mjs';

function git(world, ...args) {
  const result = spawnSync('git', ['-C', world.repo, '-c', 'user.name=test', '-c', 'user.email=test@localhost', ...args], { encoding: 'utf8' });
  assert.equal(result.status, 0, result.stderr);
}

function prepared(world, api) {
  world.api = api;
  git(world, 'init', '-q', '-b', 'main');
  git(world, 'add', '-A');
  git(world, 'commit', '-q', '-m', 'contracts');
  world.origin = mkdtempSync(join(tmpdir(), 'maw-origin-'));
  spawnSync('git', ['init', '-q', '--bare', world.origin]);
  git(world, 'remote', 'add', 'origin', world.origin);
  assert.equal(world.run('level1.sh', [world.repo, world.out]).status, 0);
  assert.equal(world.run('level1-branches.sh', [world.repo, world.out]).status, 0);
  checked(world, api, 'failed');
}

Given('le niveau 1 a préparé et contrôlé ses branches, Microcks rejetant {string}', function (api) {
  prepared(this, api);
});

/** The Azure Repos stand-in, started once per scenario: it keeps the pull requests created across the runs. */
async function azureRepos(world) {
  if (world.azure) return;
  const port = 18000 + Math.floor(Math.random() * 1000);
  world.record = join(world.repo, 'azure-repos.jsonl');
  world.azure = spawn('python3', [join(ROOT, 'features', 'support', 'azure-repos.py'), String(port), world.record], { stdio: 'ignore' });
  for (let i = 0; i < 50 && spawnSync('curl', ['-sf', `http://127.0.0.1:${port}/`]).status !== 0; i++) {
    await new Promise((done) => setTimeout(done, 100));
  }
  world.azureEnv = {
    FORGE: 'azure-devops', TF_BUILD: 'True', BASE_BRANCH: 'main',
    SYSTEM_ACCESSTOKEN: 'build-token', SYSTEM_COLLECTIONURI: `http://127.0.0.1:${port}/acme/`,
    SYSTEM_TEAMPROJECT: 'Contracts', BUILD_REPOSITORY_ID: 'repo-id', NO_PROXY: '127.0.0.1', no_proxy: '127.0.0.1',
  };
}

async function openPullRequests(world) {
  await azureRepos(world);
  world.result = world.run('open-level1-prs.sh', [world.repo, world.out], world.azureEnv);
  assert.equal(world.result.status, 0, world.result.stdout + world.result.stderr);
}

/** Only the verdict of the checks matters here: the checks themselves are scenarios of their own. */
function checked(world, api, microcks) {
  mkdirSync(join(world.out, api, 'judgement'), { recursive: true });
  writeFileSync(join(world.out, api, 'checks.json'), JSON.stringify({ lint: 'passed', microcks }));
  writeFileSync(join(world.out, api, 'judgement', 'judgement.json'), JSON.stringify({
    apis: [{ name: api, success: microcks === 'passed', failures: microcks === 'passed' ? [] : [{ operation: 'GET /x', example: 'nominal', message: 'required property' }] }],
  }));
}

When('le niveau 1 ouvre ses pull requests sur Azure Repos', async function () {
  await openPullRequests(this);
});

Given('le niveau 1 a ouvert sa pull request sur Azure Repos, Microcks rejetant {string}', async function (api) {
  prepared(this, api);
  await openPullRequests(this);
  assert.equal(created(this).length, 1);
});

Given('une personne a remplacé {string} par {string} sur la branche {string}', function (before, after, branch) {
  git(this, 'checkout', '-q', branch);
  const path = join(this.repo, 'apis', this.api, `${this.api}.examples.yaml`);
  const text = readFileSync(path, 'utf8');
  assert.ok(text.includes(before), `${before} is not on ${branch}`);
  writeFileSync(path, text.replaceAll(before, after));
  git(this, 'commit', '-q', '-am', 'a person completes the values');
  git(this, 'push', '-q', 'origin', branch);
  git(this, 'checkout', '-q', 'main');
  this.correction = after;
  this.pushed = spawnSync('git', ['-C', this.origin, 'rev-parse', branch], { encoding: 'utf8' }).stdout.trim();
});

Given('une personne a ajouté au contrat sur main l\'opération {string}', function (operation) {
  const [, path] = operation.split(' ');
  const contract = join(this.repo, 'apis', this.api, 'openapi.yaml');
  const added = spawnSync('python3', ['-c', `
import sys, yaml
contract = yaml.safe_load(open(sys.argv[1]))
paths = contract["paths"]
copy = yaml.safe_load(yaml.safe_dump(next(iter(paths.values()))))
for operation in copy.values():
    if isinstance(operation, dict) and "operationId" in operation:
        operation["operationId"] += "Summary"
paths[sys.argv[2]] = copy
open(sys.argv[1], "w").write(yaml.safe_dump(contract, sort_keys=False))
`, contract, path], { encoding: 'utf8' });
  assert.equal(added.status, 0, added.stderr);
  git(this, 'commit', '-q', '-am', 'a person adds an operation');
});

When('le niveau 1 est relancé sur Azure Repos, Microcks acceptant {string}', async function (api) {
  rmSync(this.out, { recursive: true, force: true });
  assert.equal(this.run('level1.sh', [this.repo, this.out]).status, 0);
  const branches = this.run('level1-branches.sh', [this.repo, this.out], this.azureEnv);
  assert.equal(branches.status, 0, branches.stdout + branches.stderr);
  this.branches = branches;
  checked(this, api, 'passed');
  await openPullRequests(this);
});

After(function () {
  this.azure?.kill();
});

function recorded(world) {
  assert.ok(existsSync(world.record), world.result.stdout + world.result.stderr);
  return readFileSync(world.record, 'utf8').trim().split('\n').map((line) => JSON.parse(line));
}

/** The pull requests created, not the labels added to one. */
function created(world) {
  return recorded(world).filter((request) => request.method === 'POST' && !request.path.includes('/pullrequests/'));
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

Then('Azure Repos ne reçoit aucune nouvelle pull request', function () {
  assert.equal(created(this).length, 1, this.result.stdout + this.result.stderr);
});

function onOrigin(world, branch) {
  return spawnSync('git', ['-C', world.origin, 'show', `${branch}:apis/${world.api}/${world.api}.examples.yaml`], { encoding: 'utf8' }).stdout;
}

Then('la branche {string} garde la correction de la personne', function (branch) {
  assert.ok(onOrigin(this, branch).includes(this.correction), this.result.stdout + this.result.stderr);
  // Pushed on top of the person's commit, never over it.
  assert.equal(spawnSync('git', ['-C', this.origin, 'merge-base', '--is-ancestor', this.pushed, branch]).status, 0);
  assert.notEqual(spawnSync('git', ['-C', this.origin, 'rev-parse', branch], { encoding: 'utf8' }).stdout.trim(), this.pushed);
});

Then('la branche {string} contient l\'exemple {string} de {string}', function (branch, name, operation) {
  assert.ok(yamlOf(onOrigin(this, branch)).operations?.[operation]?.[name], `no ${name} for ${operation} on ${branch}: ${this.branches.stdout}`);
});

Then('la branche {string} n\'a pas bougé', function (branch) {
  assert.equal(spawnSync('git', ['-C', this.origin, 'rev-parse', branch], { encoding: 'utf8' }).stdout.trim(), this.pushed);
});

Then('la description de la pull request est mise à jour', function () {
  const update = recorded(this).find((request) => request.method === 'PATCH');
  assert.ok(update, this.result.stdout + this.result.stderr);
  assert.equal(update.path, '/acme/Contracts/_apis/git/repositories/repo-id/pullrequests/1?api-version=7.1');
  assert.match(update.description, /Microcks: passed/);
});

Then('la pull request ne porte plus le label {string}', function (label) {
  assert.ok(recorded(this).some((request) => request.method === 'DELETE' && request.path.includes(`/pullrequests/1/labels/${label}?`)),
    this.result.stdout + this.result.stderr);
});

/** A CI checkout: main alone, one commit deep, with `origin` (actions/checkout's default). */
When('le niveau 1 est relancé sur Azure Repos depuis un clone superficiel de main, Microcks acceptant {string}', async function (api) {
  git(this, 'push', '-q', 'origin', 'main');
  const shallow = mkdtempSync(join(tmpdir(), 'maw-shallow-'));
  const cloned = spawnSync('git', ['clone', '-q', '--depth', '1', '--single-branch', '--branch', 'main', `file://${this.origin}`, shallow], { encoding: 'utf8' });
  assert.equal(cloned.status, 0, cloned.stderr);
  this.repo = shallow;
  this.out = join(shallow, '.proposals');
  assert.equal(this.run('level1.sh', [this.repo, this.out]).status, 0);
  const branches = this.run('level1-branches.sh', [this.repo, this.out], this.azureEnv);
  assert.equal(branches.status, 0, branches.stdout + branches.stderr);
  this.branches = branches;
  checked(this, api, 'passed');
  await openPullRequests(this);
});
