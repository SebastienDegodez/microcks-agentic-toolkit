import { Given, When, Then } from '@cucumber/cucumber';
import assert from 'node:assert/strict';
import { ROOT } from './world.mjs';

When('on cherche les références non épinglées du dépôt', function () {
  this.result = this.run('check-pinned-actions.sh', [ROOT]);
});

Given('un workflow qui utilise {string}', function (reference) {
  this.write('.github/workflows/build.yml', `on: push\njobs:\n  build:\n    runs-on: ubuntu-latest\n    steps:\n      - uses: ${reference}\n`);
});

When('on cherche les références non épinglées de ce workflow', function () {
  this.result = this.run('check-pinned-actions.sh', [this.repo]);
});

Then('il n\'y en a aucune', function () {
  assert.equal(this.result.status, 0, this.result.stdout + this.result.stderr);
});

Then('la référence {string} est signalée', function (reference) {
  assert.notEqual(this.result.status, 0);
  assert.match(this.result.stdout + this.result.stderr, new RegExp(`\\.github/workflows/build\\.yml.*${reference.replace(/[.*+?^${}()|[\]\\/]/g, '\\$&')}`));
});
