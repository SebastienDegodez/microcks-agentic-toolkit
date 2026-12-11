import { Given, When, Then } from '@cucumber/cucumber';
import assert from 'node:assert/strict';
import { readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

Given('un dépôt dont l\'API {string} a un exemple dont la réponse contredit le contrat', function (api) {
  this.addApi(api);
  const path = join(this.repo, 'apis', api, 'examples.yaml');
  // declaredHeadcount is an integer in the contract.
  writeFileSync(path, readFileSync(path, 'utf8').replace('declaredHeadcount: 8', 'declaredHeadcount: "eight"'));
});

When('Microcks juge le dépôt', function () {
  this.result = this.run('microcks-check.sh', [this.repo, this.out], { MICROCKS_URL: this.microcksUrl });
});

function judgement(world, api) {
  const entry = world.json(join(world.out, 'judgement.json')).apis.find((candidate) => candidate.name === api);
  assert.ok(entry, `${api} was not judged: ${world.result.stdout}${world.result.stderr}`);
  return entry;
}

Then('le jugement de {string} est réussi', function (api) {
  const entry = judgement(this, api);
  assert.equal(entry.success, true, JSON.stringify(entry, null, 2));
  assert.equal(this.result.status, 0);
});

Then('le jugement de {string} est en échec', function (api) {
  assert.equal(judgement(this, api).success, false);
  assert.notEqual(this.result.status, 0);
});

Then('le jugement nomme l\'opération {string}', function (operation) {
  const failures = this.json(join(this.out, 'judgement.json')).apis.flatMap((api) => api.failures);
  assert.ok(failures.some((failure) => failure.operation === operation), JSON.stringify(failures));
});
