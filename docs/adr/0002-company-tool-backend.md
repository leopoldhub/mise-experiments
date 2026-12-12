---
status: accepted
date: 2026-12-12
---

# Expose internal tools through the native `antenia:` mise backend

## Context and Problem Statement

A package outside an employee's profile must still be discoverable, installable by name and usable as a versioned requirement in a project's `mise.toml`. Company CLIs can be written in different languages and can call one another. Mise must also manage their SDKs.

## Considered Options

* Implement a mise backend for the company's catalog.
* Declare `http:` URLs in each environment and use an extra environment or custom task for optional tools.
* Distribute the CLIs and their runtimes through a private Scoop bucket.

## Decision Outcome

Register the Lua `antenia:` backend during bootstrap for every profile, even one that selects no tools. Its [hooks](../../hooks/) list packages and versions, install a release and expose its executable directory. A catalog identifier can be discovered with `mise search`, selected with `mise use`, or pinned in a project's `[tools]` table. `http:` alone would require the download configuration to be loaded already; Scoop would put installation and version selection outside the required mise workflow.

Keep SDKs as mise tools. Mise's `depends` orders installation of selected tools; it does not select missing dependencies. A profile that needs dependencies installed during enrollment must declare them. A tool that can be installed independently must also arrange for its required runtime and commands to be available when invoked.

### Consequences

* One-off runs, personal defaults and project pins use standard mise commands. Publishing a tool does not add it to anyone's profile.
* Runtime dependencies can install on first use when mise's exec auto-install is enabled. With it disabled, callers must install those dependencies first.
* The company maintains the catalog lookup and installation hooks, including archive verification as specified in [ADR-0003](0003-git-release-catalog.md).
