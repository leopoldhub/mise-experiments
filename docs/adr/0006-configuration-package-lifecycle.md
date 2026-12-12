---
status: accepted
date: 2026-12-12
---

# Apply configuration packages on install and optionally on every sync

## Context and Problem Statement

Some internal packages ensure user settings rather than provide a daily-use CLI. Installing new files is insufficient if the desired setting must change immediately or be restored after a local edit. An employee should also be able to run the same repair manually.

## Considered Options

* Ship an idempotent `apply` command and declare when LeoHub invokes it.
* Use an npm lifecycle script or rely on employees to run a repair command.
* Attach a tool post-install command only to the role that selects the package.

## Decision Outcome

For a simple managed file, use mise's dotfile support directly. The shared [workstation.json](../../workstation.json), for instance, contains the example digest algorithm; mise copies it and the digest app interprets it. For executable configuration logic, give the package an `apply` subcommand and record one optional policy **per release** in `package.toml`:

| Policy | Trigger |
| --- | --- |
| Omitted | No automatic apply. |
| `apply = "install"` | The [install hook](../../hooks/backend_install.lua) invokes the newly verified and extracted release's launcher with `apply`, including on reinstall or upgrade. |
| `apply = "sync"` | The same install action, plus [reapplication after tool upgrades](../../scripts/apply-selected.ps1) on Windows while the package is globally selected. |

Use the installed command for manual repair as well. This works for optional installs outside a role; npm's `postinstall` would not run when mise extracts a prebuilt archive.

### Consequences

* A first bootstrap may apply the same release twice. Authors must make `apply` idempotent, safe to retry after partial changes, and nonzero on failure.
* Sync reconciles one selected version of a configuration package per user. Failures are reported; external changes are not automatically rolled back or undone on uninstall.
* Commands run with the enrolled user's permissions. Declaring a package does not grant privileges for machine-level registry or certificate changes.
