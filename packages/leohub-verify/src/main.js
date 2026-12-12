import { spawnSync } from 'node:child_process';
import { resolve } from 'node:path';

function verify() {
  const [file, expected, ...extra] = process.argv.slice(2);
  if (!file || !expected || extra.length) throw new Error('Usage: leohub-verify <file> <digest>');
  const input = resolve(process.env.LEOHUB_CALLER_CWD || process.env.INIT_CWD || process.cwd(), file);
  const result = spawnSync('mise', ['exec', 'leohub:digest@1.2.1', '--', 'leohub-digest.cmd', input], {
    encoding: 'utf8', stdio: ['ignore', 'pipe', 'inherit'],
  });
  if (result.error) throw result.error;
  if (result.status !== 0) {
    process.exitCode = result.status ?? 1;
    return;
  }
  const { algorithm, digest } = JSON.parse(result.stdout);
  if (digest !== expected.toLowerCase()) throw new Error(`${algorithm} mismatch: ${file}`);
  console.log(`Verified ${file} (${algorithm})`);
}

try {
  verify();
} catch (error) {
  console.error(error.message);
  process.exitCode = 1;
}
