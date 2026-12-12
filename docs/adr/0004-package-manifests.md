---
status: accepted
date: 2026-12-12
---

# Declare packaging in `package.toml` and invoke Node packages with `npm start`

## Context and Problem Statement

Package authors need to declare a name, version, runtime, files and commands without changing a central build script for each tool. A Node package should still run in development using the same `scripts.start` entry point as the installed CLI.

## Considered Options

* Give each package a LeoHub `package.toml`; generate its Windows launcher at publication.
* Put a custom `leohub` object and the full mise invocation in `package.json`.
* Maintain file lists centrally and require authors to supply platform-specific wrappers.

## Decision Outcome

Use `package.toml` for LeoHub release metadata: the catalog name and version, description, mise tools, optional build command, files to ship and run command. Keep `package.json` for ordinary npm metadata, including `scripts.start` and dependencies. For Node applications, the package manifest declares `run = "npm start"`; the npm start script chooses the JavaScript entry point.

For Windows, the publisher generates one `.cmd` launcher in `bin/`, with the payload in `app/`. The launcher selects the runtime, runs in the installed app directory, forwards arguments and propagates the exit code. File-oriented tools can resolve relative input paths against the original caller's directory. Keep `.cmd` rather than asking authors to maintain PowerShell wrappers or introducing a compiled launcher.

Standalone single-file Python CLIs now also support a native launcher; see [archive package fields](../reference/packages.md#archive-packages).

### Consequences

* Build tools belong on the publishing machine. A Node package with runtime dependencies can use `npm ci` with a committed lockfile and include the resolved dependencies in its ZIP. A workstation can run the package without resolving libraries from npm.
* Publishers must include all runtime files and choose a new release version when their contents change. These launchers target Windows; preserving older ZIPs does not imply new releases have Unix entry points.
