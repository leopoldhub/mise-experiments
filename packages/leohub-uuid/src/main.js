import { randomUUID } from 'node:crypto';

const args = process.argv.slice(2);
const count = args.length === 0 ? 1 : Number(args[1]);
if ((args.length && (args.length !== 2 || args[0].toLowerCase() !== '-count')) ||
    !Number.isInteger(count) || count < 1 || count > 2147483647) {
  console.error('Usage: leohub-uuid [-Count positive-integer]');
  process.exitCode = 1;
} else {
  for (let i = 0; i < count; i++) console.log(randomUUID());
}
