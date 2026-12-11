import { Given, When, Then } from '@cucumber/cucumber';
import assert from 'node:assert/strict';
import { readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

Given('un dépôt dont l\'API {string} a un fichier d\'exemples dont un exemple n\'a pas de réponse', function (api) {
  this.addApi(api);
  const path = join(this.repo, 'apis', api, 'examples.yaml');
  writeFileSync(path, `${readFileSync(path, 'utf8').replace(/\n*$/, '\n')}    no-response:\n      request:\n        parameters:\n          siren: "100000009"\n`);
});

Given('un dépôt dont l\'API {string} a un contrat sans chemins', function (api) {
  this.write(`apis/${api}/openapi.yaml`, 'openapi: "3.0.3"\ninfo:\n  title: Broken\n');
});

When('le lint s\'exécute', function () {
  this.result = this.run('lint.sh', [this.repo, this.out]);
});

function lintOf(world, api) {
  const entry = world.json(join(world.out, 'lint.json')).apis.find((candidate) => candidate.name === api);
  assert.ok(entry, `${api} was not linted: ${world.result.stdout}${world.result.stderr}`);
  return entry;
}

Then('le lint de {string} est réussi', function (api) {
  const entry = lintOf(this, api);
  assert.equal(entry.success, true, JSON.stringify(entry, null, 2));
  assert.equal(this.result.status, 0);
});

Then('le lint de {string} est en échec', function (api) {
  assert.equal(lintOf(this, api).success, false);
  assert.notEqual(this.result.status, 0);
});

Then('le lint nomme le fichier {string}', function (file) {
  const problems = this.json(join(this.out, 'lint.json')).apis.flatMap((api) => api.problems);
  assert.ok(problems.some((problem) => problem.file === file), JSON.stringify(problems, null, 2));
});

Then('le lint signale la règle Microcks {string} sur {string}', function (rule, file) {
  const warnings = this.json(join(this.out, 'lint.json')).apis.flatMap((api) => api.warnings);
  assert.ok(warnings.some((warning) => warning.rule === rule && warning.file === file), JSON.stringify(warnings, null, 2));
});

When('les contrôles s\'exécutent', function () {
  this.result = this.run('checks.sh', [this.repo, this.out], { MICROCKS_URL: '' });
});

Then('les contrôles sont en échec', function () {
  assert.notEqual(this.result.status, 0, this.result.stdout + this.result.stderr);
});

Then('Microcks n\'a pas été lancé', function () {
  assert.equal(this.exists(join(this.out, 'judgement')), false);
  assert.match(this.result.stdout, /Microcks not run/);
});
