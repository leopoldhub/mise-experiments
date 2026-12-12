import assert from 'node:assert/strict';
import test from 'node:test';
import { parseListeners, parsePorts, stopPorts } from '../src/ports.js';

test('only accepts complete decimal TCP ports and removes duplicates', () => {
  assert.deepEqual(parsePorts('1, 80 080,65535'), [1, 80, 65535]);
  for (const invalid of ['0', '65536', '3000abc', '-1', '80.5']) {
    assert.throws(() => parsePorts(invalid), /Invalid TCP port/);
  }
});

test('stops only exact local listener ports and stops a shared PID once', async () => {
  const listeners = parseListeners([
    'TCP    0.0.0.0:80      0.0.0.0:0      LISTENING    12',
    'TCP    [::]:80         [::]:0         LISTENING    12',
    'TCP    127.0.0.1:8080  0.0.0.0:0      LISTENING    13',
    'TCP    [::1]:81        [::]:0         LISTENING    12',
    'TCP    127.0.0.1:82    127.0.0.1:80   ESTABLISHED  14',
    'UDP    0.0.0.0:82      *:*                         15',
  ].join('\r\n'));
  const stopped = [];
  const results = await stopPorts([80, 81, 82], listeners, async pid => stopped.push(pid));
  assert.deepEqual(stopped, [12]);
  assert.deepEqual(results.map(result => result.errors.length), [0, 0, 1]);
});
