# LeoHub tools for Windows workstations

`leohub:` is a mise backend. Enroll once to make its catalog available; then use ordinary mise commands for company packages, whether or not they are in your workstation profile. This repository contains the Lua backend, catalog, package sources, verified release ZIPs, and profiles. An authenticated Git checkout is sufficient: there is no Scoop, npm or PyPI registry to run.

## Enroll or update

Use mise 2026.12.6 or newer. On Windows, `winget install --id jdx.mise --exact` installs mise; open a new PowerShell window afterward. From your home directory:

```powershell
# For the experiment alongside an existing personal mise config:
$env:MISE_CONFIG_DIR = Join-Path $env:LOCALAPPDATA 'LeoHub\mise-config'
$repo = 'https://github.com/leopoldhub/mise-experiments.git'
mise -E po bootstrap --adopt $repo --update --save-env --yes
```

Substitute `developer` or `qa` to choose that role. Omit the `MISE_CONFIG_DIR` assignment only if you intend to adopt the repo as your normal global configuration and its directory is fresh or already a checkout of this repo. In an isolated setup, set the same variable in each new shell before using the company config. Choose a checkout path without `#`: mise 2026.12.6 interprets it as a Git ref in a plugin source. Use your authenticated Git URL for a private deployment. Current mise can install missing Git via the host package manager before cloning.

| Role | Automatically selected tools |
| --- | --- |
| `po` | None; all company packages are still discoverable |
| `developer` | `node@26`, `leohub:digest@1.2.1` |
| `qa` | Developer tools plus `leohub:verify@1.3.1` |

Every profile installs the backend from the adopted checkout and copies `workstation.json` to `~/.config/leohub/workstation.json`. That file chooses the sample digest algorithm (`sha256` or `sha512`).

### Keep an enrolled workstation in sync

Run `mise bootstrap --update --yes` as the enrolled user. `--update` fast-forwards the adopted Git checkout. Bootstrap applies the managed files and installs missing profile tools. This repo's `post-tools` hook then runs `mise upgrade --global --yes` to check active workstation version requests, including optional tools in `config.local.toml`. No separate `mise upgrade` or `--upgrade` flag is needed with this configuration.

- A request for `latest` follows the newest eligible release; `node = "26"` stays on 26.x. Exact pins change only when their effective declaration changes. An exact personal or project pin is not automatically converted to `latest`.
- Publishing a package does not select it for everyone. Removing it from a profile stops selecting it through that profile; cached versions may still appear in `mise ls`. Use `mise ls --current` for active selections. Source edits reach installed tools via a **new published release**, not by replacing an existing ZIP.
- This upgrades the active global environment, not every project or inactive install. Local overrides still apply. The linked backend reads releases from the checkout; mise may cache search results. The “no release date ... allowed” warning does not block upgrades.

Git does not push changes onto an idle workstation. To check hourly on Windows, first pull this version of the repo, then register the following task **once** in the enrolled user's PowerShell session. A job that calls `scripts/sync-workstation.cmd` already picks up changes to the updater. If your job calls `mise bootstrap` directly, change its action to the script below to update mise itself.

```powershell
$configDir = if ($env:MISE_CONFIG_DIR) { $env:MISE_CONFIG_DIR } else { Join-Path $HOME '.config\mise' }
$sync = (Resolve-Path (Join-Path $configDir 'scripts\sync-workstation.cmd')).Path
$action = New-ScheduledTaskAction -Execute $env:ComSpec -Argument ('/d /c ""{0}""' -f $sync)
$trigger = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Hours 1)
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
Register-ScheduledTask -TaskName 'LeoHub workstation sync' -Action $action -Trigger $trigger -Settings $settings
```

The job runs in the user's session, with the checkout that supplied the script as `MISE_CONFIG_DIR`. It needs `mise` on the user's `PATH` and noninteractive Git read access. Offline machines catch up on a later successful run. `Get-ScheduledTaskInfo -TaskName 'LeoHub workstation sync'` reports the last run time and result (0 for success).

The scheduled script updates the active `mise.exe` **before** launching a fresh bootstrap process. For a standard WinGet installation (per-user or machine Packages/Links path), it requests the newest `jdx.mise` available from the `winget` source. WinGet's “no applicable update” result is a success. For a standalone binary it runs `mise self-update --yes --no-plugins --minimum-release-age 0s` for the latest upstream stable release. WinGet can lag upstream; choose the standalone installer if upstream release timing matters. The script does not force-update a binary whose packager disabled self-update. Other updater errors stop the job and are retried on its next scheduled run. The user's PowerShell policy must permit the checkout's deployment scripts.

## Discover, install and run optional packages

`leohub:uuid` is optional in every profile. After updating the checkout, generate a UUID for test data:

```powershell
mise ls-remote leohub:uuid
mise use -g leohub:uuid@latest          # follow new releases on workstation sync
mise exec -- leohub-uuid.cmd            # one UUID v4
mise exec -- leohub-uuid.cmd -Count 5   # five UUIDs, one per line
```

`leohub:csv-summary` is another optional tool. It reads a CSV as a stream and counts rows by the named column. Its release includes `csv-parse`, pinned in the npm lockfile, so quoted commas, multiline fields, and a UTF-8 BOM work without installing libraries on the workstation:

```powershell
mise use -g leohub:csv-summary@1.0.1
@('owner,status', '"QA, Europe",pass', 'Engineering,fail', 'Design,pass') | Set-Content -Encoding utf8 'QA results.csv'
mise exec -- leohub-csv-summary.cmd 'QA results.csv' status
# {"column":"status","rows":3,"counts":{"pass":2,"fail":1}}
```

To explore and install other tools, for example from a PO workstation:

```powershell
mise search leohub:                 # list the catalog with descriptions
mise search leohub:ver              # find a matching tool
mise ls-remote leohub:verify        # available versions
mise install leohub:verify@1.3.1    # install only, without selecting a default
mise use -g leohub:verify           # install and select a personal default
mise tool leohub:verify             # inspect backend, versions and config source
mise ls --current                   # active selections
mise where leohub:verify            # installation path
```

`-g` writes a **new optional selection** to `config.local.toml` in the active global config directory. It is ignored by Git and survives profile updates. You do not need to restate your role or previous selections. For a tool already declared by the active role, `mise use -g` can update its existing declaration; use a project config for project-specific pins.

```powershell
$file = Join-Path $env:TEMP 'QA sample.txt'
Set-Content -LiteralPath $file -Value 'test artifact' -Encoding ascii
$expected = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash
mise exec -- leohub-verify.cmd $file $expected   # Verified ... (sha256)
```

The **tool identifier** is `leohub:verify`; its **Windows executable** is `leohub-verify.cmd`. The verifier runs `mise exec leohub:digest@1.2.1` and the digest launcher runs `mise exec node@26`. With mise's default exec auto-install setting, a PO selecting only the verifier gets its runtimes on first use; neither dependency is added to the user's global selections. QA explicitly selects all three so bootstrap installs them up front. If auto-install is disabled, install the runtime dependencies first with `mise install leohub:digest@1.2.1 node@26`. Node comes from mise's Node backend (`MISE_NODE_MIRROR_URL` can point at an internal mirror).

## Optional WinGet desktop apps

`leohub:powertoys` appears in the same mise catalog as the internal CLIs. After `mise bootstrap --update --yes`, use these commands from the enrolled PowerShell session:

```powershell
mise search leohub:powertoys
mise ls-remote leohub:powertoys
mise use -g leohub:powertoys@latest
winget list --id Microsoft.PowerToys --exact
```

PowerToys stays pinned to its catalog-approved WinGet version (`0.102.3290`). Even `mise use -g leohub:powertoys@latest` means the latest **LeoHub manifest**: it does not override the vendor pin. A matching installation skips upgrades entirely; a missing or mismatched managed installation requests the exact vendor version.

For upstream tracking, the optional `leohub:vscode` manifest sets `winget_version = "latest"`. Try `mise use -g leohub:vscode@latest`. LeoHub omits `--version` on first install and on the scheduled `winget upgrade` for a globally selected, LeoHub-owned app. This follows WinGet's newest applicable user-scope release without publishing a new LeoHub manifest. A no-update result is normal. `mise ls` shows the manifest version; `winget list --id Microsoft.VisualStudioCode --exact` shows the actual installed app version. A pre-existing external app satisfies a floating request but is neither upgraded nor uninstalled by LeoHub.

A numeric `version` always identifies the LeoHub recipe. Omit `winget_version` to pin the vendor app to that same number (the original behavior), set it to a numeric string for a separate vendor pin, or explicitly use `"latest"`. Optional command arguments work with either policy. Example for an x64 fleet:

```toml
name = "vscode"
version = "1.1.0"  # publish a new recipe revision when changing options
winget = "Microsoft.VisualStudioCode"
winget_version = "latest"
description = "Visual Studio Code for Windows x64"

[winget_options]
install = ["--architecture", "x64"]
upgrade = ["--architecture", "x64"]
```

Each operation takes an argument array (one token per item, not shell code). Install and upgrade support `--architecture`, `--locale`, `--installer-type`, `--location`, `--custom`, `--override`, and `--log`; upgrade also supports `--uninstall-previous`. Uninstall supports `--log`, `--purge`, and `--preserve` where applicable. Uninstall uses the receipt's saved options and actual installed version; ID, source, scope, version and noninteractive flags remain adapter-controlled. Publish a new manifest revision to change these settings. The published VS Code recipe has no architecture restriction.

**Default removal keeps the Windows app.** To remove a personal selection and its unused mise installation, run:

```powershell
$configDir = if ($env:MISE_CONFIG_DIR) { $env:MISE_CONFIG_DIR } else { Join-Path $HOME '.config\mise' }
mise unuse --path (Join-Path $configDir 'config.local.toml') leohub:powertoys
```

When mise actually removes the current receipt, LeoHub drops its ownership marker without calling WinGet. No uninstall history is retained. If another tracked configuration still requests the tool, `unuse` may keep the installation. `mise uninstall leohub:powertoys@0.102.3290` removes an installed receipt directly but leaves declarations intact, so the next bootstrap can install it again.

**To remove the Windows app as well**, opt in *before* removing the receipt. Set `LEOHUB_WINGET_REMOVE` to the exact WinGet ID for that invocation only. For the same personal selection:

```powershell
$env:LEOHUB_WINGET_REMOVE = 'Microsoft.PowerToys'
try {
    mise unuse --path (Join-Path $configDir 'config.local.toml') leohub:powertoys
} finally {
    Remove-Item Env:LEOHUB_WINGET_REMOVE
}
```

The same opt-in works with `mise uninstall`. Do not persist it in your profile or scheduled task. A boolean such as `true` or a different app ID does not authorize removal. Even with the matching ID, the uninstall hook calls WinGet only for the current LeoHub-owned receipt and recorded installed version; it leaves a pre-existing, superseded or externally upgraded app alone. Ownership is still tracked **during management** so normal updates respect independently installed apps. Once detached, you can remove the app directly with WinGet later if desired.

A WinGet app is a single Windows installation, not an SDK with side-by-side versions. Select one version across your profiles/projects; switching directories doesn't switch the desktop app. The adapter doesn't force a downgrade. Set `winget = "Publisher.AppId"` in a `package.toml` along with the name, recipe version and description (see `packages/leohub-powertoys/package.toml`). Run the normal publisher; it records the mapping without a ZIP. Keep that ID stable across releases. This adapter is for packages with a **user-scope installer**; it does not install or remove machine-wide software.

## Require a package in a project

In the project directory, `mise use --pin leohub:verify@1.3.1` records the release for the project rather than the user. Equivalently, commit this `mise.toml`:

```toml
[tools]
"leohub:verify" = "1.3.1"
```

An enrolled teammate runs `mise install` in the project and then `mise exec -- leohub-verify.cmd ...`. The project requirement does not depend on the teammate having selected the QA role or having run `mise use -g` first. Use `mise exec leohub:verify@1.3.1 -- leohub-verify.cmd ...` for a one-off invocation without changing any config.

## Package sources and published artifacts

- `packages/leohub-<name>/` contains `package.toml` (LeoHub release and launch settings), `src/` and, for Node apps, an ordinary npm `package.json`. For packages with dependencies, commit `package-lock.json` here too.
- `artifacts/releases/` contains immutable, versioned ZIPs. `artifacts/catalog.json` records their descriptions, versions and SHA-256 hashes. The Lua backend reads this catalog; workstations install from the archives, never from the source folders.
- New releases target Windows. Each ZIP contains `bin/<command>.cmd` and an `app/` directory. The publisher generates the `.cmd`; package authors do not write PowerShell or shell launchers. Already published ZIPs retain their original contents.

For example, `packages/leohub-uuid/package.toml` is the publisher's manifest:

```toml
name = "uuid"
version = "1.2.1"
description = "Generate a version 4 UUID for test data"
tools = ["node@26"]
run = "npm start"
files = ["package.json", "src"]
```

`name` selects the `leohub:uuid` catalog entry and `leohub-uuid.cmd` executable. `files` lists the build outputs to ship. `build` is optional: CSV summary declares `build = "npm ci --omit=dev --ignore-scripts --no-audit --no-fund"` and includes `node_modules` in `files`. Build commands run in a temporary copy of the package. `tools` selects the mise tools used for build and run.

The Node `package.json` contains standard npm metadata, including `"scripts": { "start": "node src/main.js" }`. From the package directory you can use `npm start -- <arguments>`. The generated Windows launcher selects the runtime, runs the same command in the installed app directory, forwards user arguments and returns the exit code. It suppresses npm's banner for machine-readable output and preserves the caller's directory for relative file arguments. No launcher details belong in `package.json`.

## Idempotent configuration packages (Windows)

A package can expose an `apply` subcommand that sets its user-level configuration. Its ordinary `.cmd` launcher remains the manual entry point (for example `mise exec -- leohub-<name>.cmd apply`). To opt in to automatic execution, add **one** of these values in that package's `package.toml` and publish a new version:

| Field | When the same `apply` command runs |
| --- | --- |
| `apply = "install"` | After the backend verifies and extracts this release on install, reinstall, or upgrade, including manual `mise use` outside the role. |
| `apply = "sync"` | All of the above, and again after the tools upgrade phase on each Windows bootstrap while this release is selected globally. |
| Omitted | No automatic execution (the default for ordinary CLI tools). |

The publisher records the policy **per release** in the catalog. Implement `apply` to succeed without changes when the target already matches, to tolerate retries after partial changes, and to exit nonzero on failure. A first installation during bootstrap may run it twice. Select one version of a sync-time configuration package per user to avoid applying conflicting versions. The sync pass uses global selections, not every package on disk. A failed install-time apply fails the install; a failed sync-time apply fails the bootstrap and is retried at the next sync. This does not roll back external changes or undo them on uninstall. Commands run as the enrolled user; machine-level policies need a deployment context with those permissions.

## Publish a company package

1. Update its sources and choose a new release version in `package.toml`. The publisher reads the name and version there, independently of npm metadata. After changing dependencies, update the lockfile with npm. Node packages need no npm publication.
2. From the repo root, on a publisher with Python 3.11+ and mise available, run for example `python scripts/build-release.py packages/leohub-csv-summary`. Only the build machine needs the library registry (or its npm cache/internal mirror). The publisher stages a clean build, generates the launcher, and writes the archive and catalog record.
3. Commit source, lockfile, ZIP and catalog together. Choose a new version if the contents change; publishing refuses to replace a different archive for the same version. Optional tools need no profile edit. Change a profile pin only when rolling out a new default.
