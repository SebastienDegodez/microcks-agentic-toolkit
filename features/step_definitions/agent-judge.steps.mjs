import { Given, When, Then } from '@cucumber/cucumber';
import assert from 'node:assert/strict';
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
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
