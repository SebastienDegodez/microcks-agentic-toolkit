import { Given, When, Then } from '@cucumber/cucumber';
import assert from 'node:assert/strict';
import { cpSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { spawnSync } from 'node:child_process';
import { ROOT } from './world.mjs';

const REMOTE_IMPORT = /(?:SebastienDegodez|acme)\/microcks-agentic-toolkit\/\.github\/workflows\/shared\/microcks-agent\.md@\S+/;

/** The consumer workflow, its remote import pointed at the shared file of this checkout so that it compiles offline. */
function consumer(world, host) {
  const text = readFileSync(join(ROOT, 'examples', 'consumer', host, 'improve-examples.md'), 'utf8');
  const workflows = join(world.repo, '.github', 'workflows');
  mkdirSync(join(workflows, 'shared'), { recursive: true });
  cpSync(join(ROOT, '.github', 'workflows', 'shared'), join(workflows, 'shared'), { recursive: true });
  writeFileSync(join(workflows, 'improve-examples.md'), text.replace(REMOTE_IMPORT, 'shared/microcks-agent.md'));
  spawnSync('git', ['init', '-q', world.repo]);
}

function compile(world, env = {}) {
  const ghAw = process.env.GH_AW_BIN ?? 'gh-aw';
  world.compiled = spawnSync(ghAw, ['compile', 'improve-examples', '--no-emit-attestation'], {
    cwd: world.repo,
    encoding: 'utf8',
    env: { ...process.env, ...env },
  });
  if (world.compiled.status !== 0 && /unknown flag/.test(world.compiled.stderr)) {
    world.compiled = spawnSync(ghAw, ['compile', 'improve-examples'], { cwd: world.repo, encoding: 'utf8', env: { ...process.env, ...env } });
  }
}

function lock(world) {
  return readFileSync(join(world.repo, '.github', 'workflows', 'improve-examples.lock.yml'), 'utf8');
}

Given('le workflow d\'un dépôt qui importe l\'agent commun avec le moteur Copilot par défaut', function () {
  consumer(this, 'github.com');
});

Given('le workflow d\'un dépôt qui importe l\'agent commun avec le point d\'entrée Copilot {string}', function (target) {
  consumer(this, 'ghe.com');
  assert.match(readFileSync(join(this.repo, '.github', 'workflows', 'improve-examples.md'), 'utf8'), new RegExp(target));
});

When('le workflow est compilé', function () {
  compile(this);
});

When('le workflow est compilé pour l\'hôte {string}', function (host) {
  compile(this, { GH_HOST: host });
});

Then('la compilation réussit', function () {
  assert.equal(this.compiled.status, 0, this.compiled.stdout + this.compiled.stderr);
});

Then('le workflow compilé ouvre au plus {int} pull requests en brouillon, étiquetées {string} et {string}', function (max, first, second) {
  const config = JSON.parse(lock(this).match(/GH_AW_SAFE_OUTPUTS_CONFIG: "(.*)"/)?.[1]?.replace(/\\"/g, '"') ?? '{}');
  const pullRequest = config.create_pull_request;
  assert.ok(pullRequest, 'no create_pull_request safe output in the compiled workflow');
  assert.equal(pullRequest.max, max);
  assert.equal(pullRequest.draft, true);
  assert.deepEqual(pullRequest.labels, [first, second]);
});

Then('le workflow compilé n\'autorise de changement qu\'aux fichiers {string} et {string}', function (examples, metadata) {
  const config = JSON.parse(lock(this).match(/GH_AW_SAFE_OUTPUTS_CONFIG: "(.*)"/)[1].replace(/\\"/g, '"'));
  assert.deepEqual(config.create_pull_request.allowed_files, [examples, metadata]);
});

Then('le workflow compilé ne vise aucun hôte {string}', function (host) {
  assert.doesNotMatch(lock(this), new RegExp(host.replace('.', '\\.')));
});

Then('le workflow compilé envoie l\'inférence à {string}', function (target) {
  assert.ok(lock(this).includes(`\\"targets\\":{\\"copilot\\":{\\"host\\":\\"${target}\\"}}`), 'the API proxy does not target ' + target);
});

Then('le workflow compilé autorise le domaine {string}', function (domain) {
  const allowed = lock(this).match(/GH_AW_ALLOWED_DOMAINS: "([^"]*)"/)[1].split(',');
  assert.ok(allowed.includes(domain), allowed.join(', '));
});

Given('le workflow github.com et le workflow GHE.com fournis en exemple', function () {
  this.github = readFileSync(join(ROOT, 'examples', 'consumer', 'github.com', 'improve-examples.md'), 'utf8');
  this.ghe = readFileSync(join(ROOT, 'examples', 'consumer', 'ghe.com', 'improve-examples.md'), 'utf8');
});

Then('ils ne diffèrent que par les blocs {string}, {string} et {string}', function (first, second, third) {
  // A block is its key, its indented lines, and the comment lines just above it.
  const without = (text, block) => text.replace(new RegExp(`^(?:#.*\\n)*${block}:.*\\n(?:[ ]+.*\\n)*`, 'm'), '');
  const rest = (text) => [first, second, third].reduce(without, text);
  assert.equal(rest(this.github), rest(this.ghe));
});

Then('le workflow GHE.com donne au job la permission {string}', function (permission) {
  const [scope, level] = permission.split(': ');
  const block = this.ghe.match(/^permissions:\n((?:[ ]+.*\n)*)/m)[1];
  assert.match(block, new RegExp(`^\\s+${scope}: ${level}$`, 'm'));
  const github = this.github.match(/^permissions:\n((?:[ ]+.*\n)*)/m)[1];
  assert.doesNotMatch(github, new RegExp(scope));
});

Then('le workflow compilé n\'ajoute ses commits et sa description qu\'à au plus {int} pull requests ouvertes, titrées {string} et étiquetées {string}', function (max, prefix, label) {
  const config = JSON.parse(lock(this).match(/GH_AW_SAFE_OUTPUTS_CONFIG: "(.*)"/)[1].replace(/\\"/g, '"'));
  for (const type of ['push_to_pull_request_branch', 'update_pull_request']) {
    const output = config[type];
    assert.ok(output, `no ${type} safe output in the compiled workflow`);
    assert.equal(output.max, max, type);
    assert.equal(output.target, '*', type);
    assert.equal(output.required_title_prefix ?? output.title_prefix, prefix, `${type}: ${JSON.stringify(output)}`);
    assert.deepEqual(output.required_labels ?? output.labels, [label], `${type}: ${JSON.stringify(output)}`);
  }
  assert.equal(config.update_pull_request.allow_title ?? config.update_pull_request.title ?? false, false);
});

Given('le workflow github.com fourni en exemple', function () {
  consumer(this, 'github.com');
});

When('il est compilé', function () {
  compile(this);
});

function safeOutputs(world) {
  return JSON.parse(lock(world).match(/GH_AW_SAFE_OUTPUTS_CONFIG: "(.*)"/)[1].replace(/\\"/g, '"'));
}

Then('il se lance quand le label {string} est posé sur une pull request, et retire ce label', function (label) {
  const text = lock(this);
  assert.match(text, /pull_request:\n\s+types:\n\s+- labeled/);
  assert.match(text, new RegExp(`github\\.event\\.label\\.name == '${label}'`));
  assert.match(text, /remove.*label/i);
});

Then('il n\'ajoute ses commits qu\'aux pull requests titrées {string} et étiquetées {string}', function (prefix, label) {
  const output = safeOutputs(this).push_to_pull_request_branch;
  assert.equal(output.required_title_prefix ?? output.title_prefix, prefix, JSON.stringify(output));
  assert.deepEqual(output.required_labels ?? output.labels, [label], JSON.stringify(output));
});

Then('il réécrit seulement sa propre section de la description', function () {
  const output = safeOutputs(this).update_pull_request;
  assert.equal(output.operation ?? output.default_operation, 'replace-island', JSON.stringify(output));
});

Then('il étiquette {string} les pull requests qu\'il change', function (label) {
  const output = safeOutputs(this).add_labels;
  assert.ok(output, 'no add_labels safe output');
  assert.deepEqual(output.allowed, [label], JSON.stringify(output));
});
