import { Given, When, Then } from '@cucumber/cucumber';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { join } from 'node:path';
import { readFileSync, writeFileSync } from 'node:fs';

export function git(world, ...args) {
  const result = spawnSync('git', ['-C', world.repo, '-c', 'user.name=test', '-c', 'user.email=test@localhost', ...args], { encoding: 'utf8' });
  assert.equal(result.status, 0, result.stderr);
  return result.stdout.trim();
}

export function commitAll(world) {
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

/** The scripts read YAML with PyYAML: the scenarios read it the same way. */
export function yamlOf(text) {
  const read = spawnSync('python3', ['-c', 'import json, sys, yaml; print(json.dumps(yaml.safe_load(sys.stdin.read())))'],
    { input: text, encoding: 'utf8' });
  assert.equal(read.status, 0, read.stderr);
  return JSON.parse(read.stdout);
}

function proposes(world, branch, path) {
  world.branch = branch;
  assert.ok(git(world, 'diff', '--name-only', 'main', branch).split('\n').includes(path),
    `${branch} does not change ${path}: ${world.branches?.stdout ?? ''}`);
  world.proposed = git(world, 'show', `${branch}:${path}`);
}

Then('la branche {string} ajoute {string}', function (branch, path) {
  proposes(this, branch, path);
  assert.equal(spawnSync('git', ['-C', this.repo, 'cat-file', '-e', `main:${path}`]).status === 0, false, `${path} is already on main`);
});

Then('la branche {string} modifie {string}', function (branch, path) {
  proposes(this, branch, path);
  git(this, 'cat-file', '-e', `main:${path}`);
});

Given('dont une personne a écrit le fichier {string} :', function (path, text) {
  this.write(path, `${text}\n`);
  this.person = text;
});

Given('une personne a remplacé {string} par {string} dans {string}', function (before, after, path) {
  const file = join(this.repo, path);
  const text = readFileSync(file, 'utf8');
  assert.ok(text.includes(before), `${before} is not in ${path}`);
  writeFileSync(file, text.replaceAll(before, after));
  git(this, 'commit', '-q', '-am', 'a person corrects the examples');
});

function exampleOf(document, operation, name) {
  const example = document.operations?.[operation]?.[name];
  assert.ok(example, `no example ${name} for ${operation}`);
  return example;
}

Then('le fichier proposé garde tel quel l\'exemple {string} de {string} écrit par la personne', function (name, operation) {
  assert.deepEqual(exampleOf(yamlOf(this.proposed), operation, name), exampleOf(yamlOf(this.person), operation, name));
  // Not a line of the person's file is changed or lost, their comments included: level 1 only adds lines.
  const proposed = this.proposed.split('\n');
  let at = 0;
  for (const line of this.person.split('\n')) {
    while (at < proposed.length && proposed[at] !== line) at += 1;
    assert.ok(at < proposed.length, `the line "${line}" of the person's file is gone:\n${this.proposed}`);
    at += 1;
  }
});

Then('le fichier proposé contient l\'exemple {string} de {string}', function (name, operation) {
  exampleOf(yamlOf(this.proposed), operation, name);
});

Then('l\'exemple {string} de {string} du fichier proposé demande {string} par l\'en-tête Accept', function (name, operation, mediaType) {
  assert.equal(exampleOf(yamlOf(this.proposed), operation, name).request.headers?.Accept, mediaType);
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
