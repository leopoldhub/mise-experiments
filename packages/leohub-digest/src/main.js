#!/usr/bin/env node
import { createHash } from 'node:crypto';
import { createReadStream } from 'node:fs';
import { readFile } from 'node:fs/promises';
import { homedir } from 'node:os';
import { join, resolve } from 'node:path';

async function main() {
  if (process.versions.node.split('.')[0] !== '26') {
    throw new Error(`Node 26 is required; found ${process.version}`);
  }
  const [file, ...extra] = process.argv.slice(2);
  if (!file || extra.length) throw new Error('Usage: leohub-digest <file>');

  const configPath = join(homedir(), '.config', 'leohub', 'workstation.json');
  const { algorithm } = JSON.parse(await readFile(configPath, 'utf8'));
  if (!['sha256', 'sha512'].includes(algorithm)) {
    throw new Error(`Unsupported digest algorithm in ${configPath}: ${algorithm}`);
  }
  const hash = createHash(algorithm);
  for await (const chunk of createReadStream(resolve(process.env.LEOHUB_CALLER_CWD || process.env.INIT_CWD || process.cwd(), file))) hash.update(chunk);
  console.log(JSON.stringify({ algorithm, digest: hash.digest('hex') }));
}

main().catch(error => {
  console.error(error.message);
  process.exitCode = 1;
});
