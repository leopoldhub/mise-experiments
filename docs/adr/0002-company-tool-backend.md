---
status: accepted
date: 2026-12-12
---

# Expose internal tools through the native `leohub:` mise backend

## Context and Problem Statement

A package outside an employee's profile must still be discoverable, installable by name and usable as a versioned requirement in a project's `mise.toml`. Company CLIs can be written in different languages and can call one another. Mise must also manage their SDKs.

## Considered Options

* Implement a mise backend for the company's catalog.
* Declare `http:` URLs in each environment and use an extra environment or custom task for optional tools.
* Distribute the CLIs and their runtimes through a private Scoop bucket.

## Decision Outcome

Register the Lua `leohub:` backend during bootstrap for every profile, even one that selects no tools. Its [hooks](../../hooks/) list packages and versions, install a release and expose its executable directory. Profiles, `mise search leohub:`, `mise use -g leohub:verify` and project declarations such as `"leohub:verify" = "1.3.1"` all address the same tool. `http:` alone would require the download configuration to be loaded already; Scoop would put installation and version selection outside the required mise workflow.

Keep SDKs as mise tools. For example, [digest](../../config.digest.toml) selects `node = "26"`, while [verify](../../config.verify.toml) depends on digest. Mise's `depends` orders installation of selected tools; it does not select missing dependencies. The sample `qa` profile therefore selects the full chain up front. For standalone use, the verifier explicitly invokes its required digest release through `mise exec`; the digest launcher selects Node 26.

### Consequences

* One-off runs, personal defaults and project pins use standard mise commands. Publishing a tool does not add it to anyone's profile.
* Runtime dependencies can install on first use when mise's exec auto-install is enabled. With it disabled, callers must install those dependencies first.
* The company maintains the catalog lookup and installation hooks, including archive verification as specified in [ADR-0003](0003-git-release-catalog.md).
