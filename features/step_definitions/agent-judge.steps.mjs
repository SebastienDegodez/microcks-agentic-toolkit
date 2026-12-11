import { Given, When, Then } from '@cucumber/cucumber';
import assert from 'node:assert/strict';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { spawnSync } from 'node:child_process';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { commitAll, git } from './branches.steps.mjs';

/** The git bundle gh-aw hands the detection job: the branch the agent wants to deliver, built on the main branch. */
function deliver(world, branch, change) {
  if (world.commitLater) {
    commitAll(world);
    world.commitLater = false;
  }
  git(world, 'checkout', '-q', '-b', branch);
  change();
  git(world, 'add', '-A', 'apis');
  git(world, 'commit', '-q', '-m', 'the agent improves the examples');
  world.agent = join(world.repo, '.agent');
  mkdirSync(world.agent, { recursive: true });
  git(world, 'bundle', 'create', '-q', join(world.agent, 'aw-1.bundle'), branch);
  git(world, 'checkout', '-q', 'main');
  git(world, 'branch', '-q', '-D', branch);
}

Given('un dépôt git dont l\'API {string} a déjà des exemples écrits à la main', function (api) {
  this.addApi(api);
  this.commitLater = true;
});

Given('l\'agent veut livrer une branche {string} qui change {string}', function (branch, path) {
  deliver(this, branch, () => {
    const file = join(this.repo, path);
    const text = existsSync(file) ? readFileSync(file, 'utf8') : '';
    writeFileSync(file, `${text}# Changed by the agent.\n`);
  });
});

Given('l\'agent veut livrer une branche {string} qui écrit {string} :', function (branch, path, text) {
  deliver(this, branch, () => writeFileSync(join(this.repo, path), `${text}\n`));
});

When('le juge de l\'agent s\'exécute', function () {
  this.judged = join(this.repo, '.judged');
  this.result = this.run('judge-agent-output.sh', [this.repo, this.agent, this.judged], { MICROCKS_URL: this.microcksUrl ?? '' });
});

Then('le juge de l\'agent est en échec', function () {
  assert.notEqual(this.result.status, 0, this.result.stdout + this.result.stderr);
});

Then('le juge de l\'agent est réussi', function () {
  assert.equal(this.result.status, 0, this.result.stdout + this.result.stderr);
});

Then('le juge de l\'agent nomme le fichier {string}', function (path) {
  assert.match(this.result.stdout + this.result.stderr, new RegExp(path.replace(/[.*]/g, '\\$&')));
});

Then('Microcks n\'a pas jugé la branche', function () {
  assert.doesNotMatch(this.result.stdout, /Judging/);
  assert.doesNotMatch(this.result.stdout, /Linting/);
});

/** A valid examples file of the API, as an earlier run of the agent left it on its pull request. */
const EARLIER_RUN = `apiVersion: mocks.microcks.io/v1alpha1
kind: APIExamples
metadata:
  name: Customer accounts
  version: "1.0.0"
operations:
  GET /customers/by-siren/{siren}:
    bakery-in-brest:
      request:
        parameters:
          siren: "100000005"
      response:
        status: "200"
        mediaType: application/json
        body:
          customerId: C-1005
          siren: "100000005"
          name: Boulangerie du Château
          segment: TPE
          customerSince: "2018-06-01"
          declaredHeadcount: 5
`;

Given('la pull request de l\'agent {string} est ouverte sur origin', function (branch) {
  if (this.commitLater) {
    commitAll(this);
    this.commitLater = false;
  }
  this.origin = mkdtempSync(join(tmpdir(), 'maw-origin-'));
  spawnSync('git', ['init', '-q', '--bare', this.origin]);
  git(this, 'remote', 'add', 'origin', this.origin);
  git(this, 'push', '-q', 'origin', 'main');
  git(this, 'checkout', '-q', '-b', branch);
  writeFileSync(join(this.repo, 'apis', 'customer-accounts', 'customer-accounts.examples.yaml'), EARLIER_RUN);
  git(this, 'add', '-A', 'apis');
  git(this, 'commit', '-q', '-m', 'an earlier run of the agent');
  git(this, 'push', '-q', 'origin', branch);
  git(this, 'checkout', '-q', 'main');
});

/** gh-aw bundles only the commits the agent adds on top of the pull request's branch. */
Given('l\'agent veut ajouter à {string} un commit qui change {string}', function (branch, path) {
  git(this, 'checkout', '-q', branch);
  const file = join(this.repo, path);
  writeFileSync(file, `${readFileSync(file, 'utf8')}# Changed by the agent.\n`);
  git(this, 'commit', '-q', '-am', 'the agent improves the examples again');
  this.agent = join(this.repo, '.agent');
  mkdirSync(this.agent, { recursive: true });
  git(this, 'bundle', 'create', '-q', join(this.agent, 'aw-1.bundle'), branch, `^origin/${branch}`);
  git(this, 'checkout', '-q', 'main');
});

When('le juge de l\'agent s\'exécute depuis une copie de main seule', function () {
  const copy = mkdtempSync(join(tmpdir(), 'maw-judge-'));
  const cloned = spawnSync('git', ['clone', '-q', '--depth', '1', '--single-branch', '--branch', 'main', `file://${this.origin}`, copy], { encoding: 'utf8' });
  assert.equal(cloned.status, 0, cloned.stderr);
  this.judged = join(this.repo, '.judged');
  this.result = this.run('judge-agent-output.sh', [copy, this.agent, this.judged], { MICROCKS_URL: this.microcksUrl ?? '' });
});
