import { setWorldConstructor, Before, After, setDefaultTimeout } from '@cucumber/cucumber';
import { cpSync, mkdtempSync, rmSync, mkdirSync, writeFileSync, readFileSync, existsSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { spawnSync } from 'node:child_process';

export const ROOT = resolve(import.meta.dirname, '..', '..');
/** The contracts and the level 1 seed the scenarios start from: a copy of the demo contracts repository. */
export const FIXTURES = join(ROOT, 'features', 'fixtures');
setDefaultTimeout(10 * 60 * 1000);

/** A throwaway copy of a contracts repository: only the APIs a scenario names, plus the team settings. */
class RepositoryWorld {
  constructor() {
    this.repo = mkdtempSync(join(tmpdir(), 'maw-repo-'));
    this.out = join(this.repo, '.proposals');
    cpSync(join(FIXTURES, '.foundry'), join(this.repo, '.foundry'), { recursive: true });
    this.runs = [];
  }

  addApi(name) {
    cpSync(join(FIXTURES, 'apis', name), join(this.repo, 'apis', name), { recursive: true });
  }

  contractOnly(name) {
    mkdirSync(join(this.repo, 'apis', name), { recursive: true });
    cpSync(join(FIXTURES, 'apis', name, 'openapi.yaml'), join(this.repo, 'apis', name, 'openapi.yaml'));
  }

  write(path, text) {
    mkdirSync(join(this.repo, path, '..'), { recursive: true });
    writeFileSync(join(this.repo, path), text);
  }

  run(script, args, env = {}) {
    const result = spawnSync('bash', [join(ROOT, 'scripts', script), ...args], {
      encoding: 'utf8',
      env: { ...process.env, ...env },
    });
    this.runs.push(result);
    return result;
  }

  json(path) {
    return JSON.parse(readFileSync(path, 'utf8'));
  }

  exists(path) {
    return existsSync(path);
  }
}

setWorldConstructor(RepositoryWorld);

After(function () {
  rmSync(this.repo, { recursive: true, force: true });
});

// A fresh Microcks for each @microcks scenario, as each CI job starts its own: a re-import into a running Microcks
// would mix the examples of two scenarios.
Before({ tags: '@microcks' }, function () {
  const image = process.env.MICROCKS_IMAGE ?? 'quay.io/microcks/microcks-uber:latest-native';
  const started = spawnSync('docker', ['run', '-d', '--rm', '-p', '0:8080', image], { encoding: 'utf8' });
  if (started.status !== 0) throw new Error(`Microcks did not start: ${started.stderr}`);
  this.microcks = started.stdout.trim();
  const port = spawnSync('docker', ['port', this.microcks, '8080/tcp'], { encoding: 'utf8' }).stdout.trim().split('\n')[0].split(':').pop();
  this.microcksUrl = `http://localhost:${port}`;
  const ready = spawnSync('bash', ['-c', `for i in $(seq 1 120); do curl -sf ${this.microcksUrl}/api/health >/dev/null && exit 0; sleep 1; done; exit 1`]);
  if (ready.status !== 0) throw new Error('Microcks did not become healthy in 120 s');
});

After({ tags: '@microcks' }, function () {
  if (this.microcks) spawnSync('docker', ['rm', '-f', this.microcks]);
});
