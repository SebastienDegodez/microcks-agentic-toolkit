import { Given, When, Then } from '@cucumber/cucumber';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { join } from 'node:path';

function git(world, ...args) {
  const result = spawnSync('git', ['-C', world.repo, '-c', 'user.name=test', '-c', 'user.email=test@localhost', ...args], { encoding: 'utf8' });
  assert.equal(result.status, 0, result.stderr);
  return result.stdout.trim();
}

function commitAll(world) {
  git(world, 'init', '-q', '-b', 'main');
  git(world, 'add', '-A');
  git(world, 'commit', '-q', '-m', 'contracts');
}

Given('un dépôt git dont l\'API {string} n\'a qu\'un contrat', function (api) {
  this.contractOnly(api);
  this.commitLater = true;
});

Given('un dépôt git dont l\'API {string} a déjà fusionné la proposition du niveau 1', function (api) {
  this.contractOnly(api);
  commitAll(this);
  this.run('level1.sh', [this.repo, this.out]);
  this.run('level1-branches.sh', [this.repo, this.out]);
  git(this, 'merge', '-q', `level-1/${api}`);
  git(this, 'branch', '-q', '-D', `level-1/${api}`);
});

When('le niveau 1 prépare ses branches', function () {
  if (this.commitLater) commitAll(this);
  this.branches = this.run('level1-branches.sh', [this.repo, this.out]);
  assert.equal(this.branches.status, 0, this.branches.stdout + this.branches.stderr);
});

Then('la branche {string} ajoute {string}', function (branch, path) {
  this.branch = branch;
  assert.ok(git(this, 'diff', '--name-only', 'main', branch).split('\n').includes(path));
  this.proposed = git(this, 'show', `${branch}:${path}`);
});

Then('le fichier proposé commence par {string}', function (line) {
  assert.equal(this.proposed.split('\n')[0], line);
});

Then('la branche {string} ne touche aucun autre fichier', function (branch) {
  assert.equal(git(this, 'diff', '--name-only', 'main', branch).split('\n').length, 1);
});

Then('aucune branche n\'est préparée pour {string}', function (api) {
  assert.equal(git(this, 'branch', '--list', `level-1/${api}`), '');
});

Given('dont l\'API {string} a déjà des exemples écrits à la main', function (api) {
  this.addApi(api);
});
