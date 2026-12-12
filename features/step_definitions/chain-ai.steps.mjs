import { Given, When, Then } from '@cucumber/cucumber';
import assert from 'node:assert/strict';
import { mkdirSync, writeFileSync, readFileSync, existsSync, chmodSync } from 'node:fs';
import { join } from 'node:path';

// gh stands in for GitHub: it writes down each call instead of sending it.
function fakeGh(world) {
  const bin = join(world.repo, '.bin');
  mkdirSync(bin, { recursive: true });
  writeFileSync(join(bin, 'gh'), `#!/usr/bin/env bash\nprintf '%s\\n' "$*" >> "${join(world.repo, 'gh-calls.log')}"\n`);
  chmodSync(join(bin, 'gh'), 0o755);
  return bin;
}

Given('un dépôt dont le workflow IA est {string}', function (workflow) {
  this.chain = { AI_WORKFLOW: workflow, COPILOT_TOKEN_SET: 'false', COPILOT_REQUESTS: 'false' };
});

Given('un dépôt sans workflow IA', function () {
  this.chain = { AI_WORKFLOW: '', COPILOT_TOKEN_SET: 'false', COPILOT_REQUESTS: 'false' };
});

Given('le secret COPILOT_GITHUB_TOKEN est présent', function () {
  this.chain.COPILOT_TOKEN_SET = 'true';
});

Given('le workflow IA appelle Copilot avec la permission du job', function () {
  this.chain.COPILOT_REQUESTS = 'true';
});

When('le niveau 1 a fini sans erreur', function () {
  const bin = fakeGh(this);
  this.result = this.run('start-ai-workflow.sh', [], {
    ...this.chain,
    PATH: `${bin}:${process.env.PATH}`,
    GITHUB_REPOSITORY: 'acme/contracts',
    DEFAULT_BRANCH: 'main',
  });
  assert.equal(this.result.status, 0, this.result.stdout + this.result.stderr);
  const log = join(this.repo, 'gh-calls.log');
  this.ghCalls = existsSync(log) ? readFileSync(log, 'utf8').trim().split('\n') : [];
});

Then('le workflow {string} est lancé sur {string}', function (workflow, branch) {
  assert.deepEqual(this.ghCalls, [
    `api -X POST repos/acme/contracts/actions/workflows/${workflow}/dispatches -f ref=${branch}`,
  ]);
});

Then('aucun workflow n\'est lancé', function () {
  assert.deepEqual(this.ghCalls, []);
});

Then('le message cite {string}', function (text) {
  assert.match(this.result.stdout + this.result.stderr, new RegExp(text));
});
