#!/usr/bin/env node
import { program } from 'commander';
import chalk from 'chalk';
import ora from 'ora';
import inquirer from 'inquirer';
import { parsePorts, scanListeners, processNames, stopPorts } from './ports.js';

const BACK = 'back';

async function browse() {
  console.log(chalk.bold('\n  Kill Port - Interactive Mode\n'));
  while (true) {
    const { input } = await inquirer.prompt([{
      type: 'input', name: 'input', message: 'Port(s) to kill (comma/space separated, or Enter to browse):',
      validate(value) {
        if (!value.trim()) return true;
        try { return parsePorts(value).length > 0 || 'Enter at least one port'; }
        catch (error) { return error.message; }
      },
    }]);
    if (input.trim()) return { ports: parsePorts(input) };

    const spinner = ora('Scanning for listening ports...').start();
    let listeners, names;
    try { [listeners, names] = await Promise.all([scanListeners(), processNames()]); }
    finally { spinner.stop(); }
    if (!listeners.length) {
      console.log(chalk.yellow('No listening TCP ports found.'));
      return { ports: [] };
    }
    const { selection } = await inquirer.prompt([{
      type: 'checkbox', name: 'selection', message: 'Select listeners to stop:', pageSize: 20,
      choices: [
        { name: chalk.gray('← Back (type a port instead)'), value: BACK }, new inquirer.Separator(),
        ...listeners.map(entry => ({
          name: `${chalk.cyan(String(entry.port).padStart(5))} │ ${names.get(entry.pid) ?? 'unknown'} │ PID ${entry.pid} (${entry.address})`,
          value: entry,
        })),
      ],
      validate: answer => answer.length > 0 || 'Select at least one listener (use Space to toggle)',
    }]);
    if (!selection.includes(BACK)) return { ports: [...new Set(selection.map(entry => entry.port))], selection };
  }
}

program.name('kill-port').description('Kill processes listening on specified TCP ports').version('1.0.0')
  .argument('[ports...]', 'port number(s) to kill')
  .option('-i, --interactive', 'scan and select ports from a list')
  .option('-y, --yes', 'skip confirmation (non-interactive mode)')
  .action(async (args, opts) => {
    const interactive = opts.interactive || (!args.length && process.stdin.isTTY === true);
    if (!interactive && !args.length) throw new Error('Provide TCP port numbers or use --interactive.');
    if (process.platform !== 'win32') throw new Error('This tool requires Windows.');
    if (!process.stdin.isTTY && (interactive || !opts.yes)) throw new Error('A terminal is required for prompts; use --yes with explicit ports.');
    const { ports, selection } = interactive ? await browse() : { ports: parsePorts(args.join(' ')) };
    if (!ports.length) {
      if (!interactive) throw new Error('No ports specified.');
      return;
    }
    if (interactive || !opts.yes) {
      const { confirmed } = await inquirer.prompt([{
        type: 'confirm', name: 'confirmed', default: true,
        message: `Stop listening processes on ${ports.map(p => chalk.yellow(p)).join(', ')}?`,
      }]);
      if (!confirmed) { console.log('Cancelled.'); return; }
    }
    const spinner = ora('Stopping listeners...').start();
    let results;
    try {
      const current = await scanListeners();
      // Do not stop a different process that took over a port while the menu was open.
      const targets = selection ? current.filter(entry => selection.some(s => s.port === entry.port && s.pid === entry.pid)) : current;
      results = await stopPorts(ports, targets);
    } finally { spinner.stop(); }
    for (const { port, errors } of results) {
      console.log(errors.length ? chalk.red(`Port ${port}: ${errors.join('; ')}`) : chalk.green(`Port ${port}: stopped`));
    }
    const stopped = results.filter(r => !r.errors.length).length;
    console.log(chalk.bold(`Done. ${stopped}/${ports.length} port(s) stopped.`));
    if (stopped !== ports.length) process.exitCode = 1;
  });

try { await program.parseAsync(); }
catch (error) { console.error(chalk.red(error.message)); process.exitCode = 1; }
