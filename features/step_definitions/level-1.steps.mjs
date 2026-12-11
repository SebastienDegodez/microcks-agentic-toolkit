import { Given, When, Then } from '@cucumber/cucumber';
import assert from 'node:assert/strict';
import { copyFileSync, readFileSync } from 'node:fs';
import { spawnSync } from 'node:child_process';
import { join } from 'node:path';

Given('un dépôt dont l\'API {string} n\'a qu\'un contrat', function (api) {
  this.contractOnly(api);
});

Given('dont l\'API {string} n\'a qu\'un contrat', function (api) {
  this.contractOnly(api);
});

Given('un dépôt dont l\'API {string} a déjà des exemples écrits à la main', function (api) {
  this.addApi(api);
});

Given('un dépôt dont l\'API {string} a un contrat qui n\'est pas de l\'OpenAPI', function (api) {
  this.write(`apis/${api}/openapi.yaml`, 'not: an openapi document\n');
});

When('le niveau 1 s\'exécute', function () {
  this.result = this.run('level1.sh', [this.repo, this.out]);
});

When('le niveau 1 s\'exécute deux fois', function () {
  this.first = this.run('level1.sh', [this.repo, join(this.repo, '.first')]);
  this.second = this.run('level1.sh', [this.repo, join(this.repo, '.second')]);
});

function manifest(world) {
  return world.json(join(world.out, 'manifest.json'));
}

function apiOf(world, name) {
  const api = manifest(world).apis.find((entry) => entry.name === name);
  assert.ok(api, `no API ${name} in the manifest`);
  return api;
}

Then('une proposition d\'APIExamples existe pour {string}', function (api) {
  assert.ok(this.exists(join(this.out, api, 'examples.yaml')), this.result.stdout + this.result.stderr);
});

Then('aucune proposition n\'existe pour {string}', function (api) {
  assert.ok(!this.exists(join(this.out, api, 'examples.yaml')));
});

Then('la proposition couvre l\'opération {string}', function (operation) {
  const proposals = manifest(this).apis.flatMap((api) => api.operations);
  const covered = proposals.find((entry) => entry.key === operation);
  assert.ok(covered?.proposed.length > 0, `${operation} has no proposed example`);
});

Then('le manifeste liste l\'opération {string} de {string}', function (operation, api) {
  assert.ok(apiOf(this, api).operations.some((entry) => entry.key === operation));
});

Then('le manifeste compte {int} exemple(s) existant(s) pour {string}', function (count, api) {
  assert.equal(apiOf(this, api).existingExamples, count);
});

Then('le manifeste signale que {string} n\'a aucune réponse d\'erreur proposée', function (operation) {
  const entry = manifest(this).apis.flatMap((api) => api.operations).find((op) => op.key === operation);
  assert.ok(entry.gaps.includes('no-error-response'), JSON.stringify(entry));
});

Then('le manifeste dit que le niveau 1 ajoute {int} exemple(s) à {string}', function (count, file) {
  const api = manifest(this).apis.find((entry) => entry.examplesFile === file);
  assert.ok(api, `no API writes ${file}`);
  assert.equal(api.operations.reduce((sum, operation) => sum + operation.new.length, 0), count);
});

Then('les deux propositions pour {string} sont identiques octet pour octet', function (api) {
  assert.equal(this.first.status, 0, this.first.stderr);
  const first = readFileSync(join(this.repo, '.first', api, 'examples.yaml'));
  const second = readFileSync(join(this.repo, '.second', api, 'examples.yaml'));
  assert.ok(first.equals(second));
});

Then('le niveau 1 échoue en nommant l\'API {string}', function (api) {
  assert.notEqual(this.result.status, 0);
  assert.match(this.result.stdout + this.result.stderr, new RegExp(api));
  assert.ok(manifest(this).failures.some((failure) => failure.api === api));
});

function proposedExample(world, api, operation, name) {
  // The scripts read YAML with PyYAML: the scenario reads it the same way.
  const read = spawnSync('python3', ['-c', 'import json, sys, yaml; print(json.dumps(yaml.safe_load(open(sys.argv[1]))))',
    join(world.out, api, 'examples.yaml')], { encoding: 'utf8' });
  const proposal = JSON.parse(read.stdout);
  const example = proposal.operations?.[operation]?.[name];
  assert.ok(example, `no example ${name} for ${operation}`);
  return example;
}

Then('l\'exemple {string} de {string} demande {string} par l\'en-tête Accept', function (name, operation, mediaType) {
  assert.equal(proposedExample(this, 'pastry', operation, name).request.headers?.Accept, mediaType);
});

Then('l\'exemple {string} de {string} n\'a pas d\'en-tête Accept', function (name, operation) {
  assert.equal(proposedExample(this, 'pastry', operation, name).request.headers?.Accept, undefined);
});

Given('le niveau 1 a ajouté sa proposition pour {string} au dépôt', function (api) {
  const run = this.run('level1.sh', [this.repo, this.out]);
  assert.equal(run.status, 0, run.stdout + run.stderr);
  copyFileSync(join(this.out, api, 'examples.yaml'), join(this.repo, 'apis', api, `${api}.examples.yaml`));
});
