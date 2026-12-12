---
status: accepted
date: 2026-12-12
---

# Manage selected WinGet apps without downgrades or automatic removal

## Context and Problem Statement

Some Windows desktop applications must be installed through WinGet, but employees should discover and select them through the same `antenia:` catalog as internal tools. A desktop app may already be installed independently, may update itself, and generally has only one installation for the user. Mise can retain several recipe versions for that same app.

## Considered Options

* Publish a LeoHub recipe that delegates installation and upgrades to WinGet, with manual removal.
* Declare the app only in mise's `bootstrap.packages`; this covers profile installs but does not publish a `antenia:` tool for optional or project use.
* Track who installed the app and delegate removal to WinGet when mise discards its receipt. A reinstall of the same version cannot reliably be distinguished from the original installation.

## Decision Outcome

Select the adapter approach. Each recipe maps one stable catalog name to one exact WinGet ID. The catalog holds the recipe without a ZIP. `mise ls` reports the **recipe version**; WinGet reports the **installed application version**. Selecting the recipe authorizes management of an existing install in the declared scope regardless of who installed it. There is no ownership marker or side-by-side activation of vendor versions.

Keep the vendor version policy separate from the mise request. Requesting `latest` in mise selects the newest recipe; only the recipe's `winget_version` determines whether to track upstream releases.

| Recipe policy | If missing | If already installed |
| --- | --- | --- |
| Numeric `winget_version`, or omitted (defaults to recipe version) | Install with `--version` set to the pin. | Upgrade an older version to the pin. Leave an equal or newer version alone. If a pinned version comparison is not possible, report it and leave the app untouched. |
| `winget_version = "latest"` | Let WinGet select the newest applicable installer in the declared scope. | Use unpinned `winget upgrade` when reconciling; an already-current result is success. Global sync can pick up an upstream release without a new recipe. |

Authors can supply allowlisted `install` and `upgrade` argument arrays. The [adapter](../../scripts/winget-app.ps1) controls the ID, source, scope, version and noninteractive flags. Numeric comparisons use components, so `1.10` is newer than `1.9` and `1.2.3.0` equals `1.2.3`.

**Mise never uninstalls the WinGet app.** Unuse, uninstall and pruning can discard mise's local selection or receipt. Removing the Windows app requires a separate manual WinGet uninstall. Remove the active declaration first if the app should stay absent.

### Consequences

* A numeric vendor pin specifies the version to install or upgrade to, not a reason to downgrade a newer installation. Different project selections cannot switch the installed desktop app when the user changes directories.
* User scope is the default. A recipe can explicitly declare `winget_scope = "machine"` for an all-users installer, which may require administrator approval. A recipe for an installer that chooses its own scope can opt into `"auto"`: prefer an existing user installation, otherwise use an existing machine installation, or request user scope for a new install. Verify the resulting registration and upgrade it in the detected scope. The [per-operation options schema](../../scripts/winget-options.json) does not allow an argument to override that declaration.

### Confirmation

The [adapter lifecycle tests](../../tests/winget-app.ps1) use a WinGet test double to check pinned and floating requests, numeric comparisons, validation failures and the absence of an uninstall operation. They do not execute a vendor installer.
