import { execFile } from 'node:child_process';
import { promisify } from 'node:util';

const run = promisify(execFile);
const options = { windowsHide: true, maxBuffer: 8 * 1024 * 1024 };

export function parsePorts(input) {
  const values = input.split(/[\s,]+/).filter(Boolean);
  for (const value of values) {
    if (!/^\d+$/.test(value) || Number(value) < 1 || Number(value) > 65535) {
      throw new Error(`Invalid TCP port: ${value}`);
    }
  }
  return [...new Set(values.map(Number))];
}

export function parseListeners(output) {
  const listeners = new Map();
  for (const line of output.split(/\r?\n/)) {
    const match = /^\s*TCP\s+(\S+):(\d+)\s+\S+\s+LISTENING\s+(\d+)\s*$/i.exec(line);
    if (!match) continue;
    const [, address, portText, pidText] = match;
    const port = Number(portText), pid = Number(pidText);
    if (pid === 0 || port < 1 || port > 65535) continue;
    const key = `${port}:${pid}`;
    if (!listeners.has(key) || address === '0.0.0.0' || address === '[::]') {
      listeners.set(key, { port, pid, address });
    }
  }
  return [...listeners.values()].sort((a, b) => a.port - b.port || a.pid - b.pid);
}

export async function scanListeners() {
  const { stdout } = await run('netstat.exe', ['-ano'], options);
  return parseListeners(stdout);
}

export async function processNames() {
  const names = new Map();
  try {
    const { stdout } = await run('tasklist.exe', ['/FO', 'CSV', '/NH'], options);
    for (const line of stdout.split(/\r?\n/)) {
      const match = /^"((?:[^"]|"")+)","(\d+)"/.exec(line);
      if (match) names.set(Number(match[2]), match[1].replaceAll('""', '"'));
    }
  } catch { /* PIDs and addresses remain available when names cannot be read. */ }
  return names;
}

export function stopPid(pid) {
  return run('taskkill.exe', ['/F', '/PID', String(pid)], options);
}

// A process may listen on several selected ports. Terminate it only once.
export async function stopPorts(ports, listeners, stop = stopPid) {
  const outcomes = new Map();
  const results = [];
  for (const port of ports) {
    const matches = listeners.filter(entry => entry.port === port);
    const errors = [];
    if (!matches.length) errors.push('No matching listening process');
    for (const { pid } of matches) {
      if (!outcomes.has(pid)) {
        try {
          await stop(pid);
          outcomes.set(pid, null);
        } catch (error) {
          outcomes.set(pid, `PID ${pid}: ${error.message}`);
        }
      }
      if (outcomes.get(pid)) errors.push(outcomes.get(pid));
    }
    results.push({ port, errors });
  }
  return results;
}
