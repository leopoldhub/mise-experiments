import { createReadStream } from 'node:fs';
import { resolve } from 'node:path';
import { pipeline } from 'node:stream/promises';
import { parse } from 'csv-parse';

async function summarize() {
  const [file, column, ...extra] = process.argv.slice(2);
  if (!file || !column || extra.length) throw new Error('Usage: leohub-csv-summary <file.csv> <column>');
  const input = resolve(process.env.LEOHUB_CALLER_CWD || process.env.INIT_CWD || process.cwd(), file);
  const counts = new Map();
  let index = -1;
  let rows = 0;
  await pipeline(createReadStream(input), parse({ bom: true, skip_empty_lines: true }), async records => {
    for await (const record of records) {
      if (index === -1) {
        index = record.indexOf(column);
        if (index === -1) throw new Error(`Missing CSV column: ${column}`);
        if (record.lastIndexOf(column) !== index) throw new Error(`Ambiguous CSV column: ${column}`);
        continue;
      }
      const value = record[index];
      counts.set(value, (counts.get(value) ?? 0) + 1);
      rows++;
    }
  });
  if (index === -1) throw new Error('CSV file has no header');
  console.log(JSON.stringify({ column, rows, counts: Object.fromEntries(counts) }));
}

summarize().catch(error => {
  console.error(error.message);
  process.exitCode = 1;
});
