# LeoHub tools for Windows workstations

`leohub:` is a mise backend. Enroll once to make its catalog available; then use ordinary mise commands for company packages, whether or not they are in your workstation profile. This repository contains the Lua backend, catalog, package sources, verified release ZIPs, and profiles. An authenticated Git checkout is sufficient: there is no Scoop, npm or PyPI registry to run.

## Enroll or update

Install LeoHub **into the user's main global mise configuration**. Use mise 2026.12.6 or newer (`winget install --id jdx.mise --exact` on a fresh Windows workstation). In a regular PowerShell session, run the company's enrollment script with the assigned profile. For this GitHub repository:

```powershell
$repo = 'https://github.com/leopoldhub/mise-experiments.git'
$installer = Join-Path $env:TEMP 'leohub-enroll.ps1'
Invoke-WebRequest -UseBasicParsing 'https://raw.githubusercontent.com/leopoldhub/mise-experiments/main/scripts/enroll.ps1' -OutFile $installer
$profileName = Read-Host 'Assigned LeoHub profile'
& $installer -Repository $repo -Profile $profileName
```

For an internal repository, distribute the same `scripts/enroll.ps1` through your trusted company channel and pass its Git URL. The script clones the company files under `leohub/` in the active global config directory and installs `conf.d/00-leohub-defaults.toml`. Mise loads this fragment before `config.toml` and `config.local.toml`, so existing personal tools remain active and personal pins win on conflicts. Enrollment does not rewrite either personal file, change the personal Git origin, or change the user's mise environment selection. The company profile is recorded in its own fragment. Rerun enrollment with a different `-Profile` to change it, or omit `-Profile` to refresh the existing choice. A conflicting file at LeoHub's reserved fragment path is never overwritten.

This setup uses normal global config discovery; the single-file `MISE_GLOBAL_CONFIG_FILE` override disables fragments. The enrollment script can ask mise to install a missing Git through WinGet. A private repo needs working Git credentials.

The available profiles are defined under [profiles/](profiles/). Even a profile without default tools makes the full company catalog available.

### Optional: test enrollment in isolation

To try enrollment without changing your main configuration, set `$env:MISE_CONFIG_DIR = Join-Path $env:LOCALAPPDATA 'LeoHub\mise-config'` in a dedicated PowerShell window before running the enrollment command. Closing that window drops the session override. The test checkout is separate from the main configuration; this isolates config selection, not the install store or files applied by bootstrap. Avoid `#` in the test path: mise 2026.12.6 interprets it as a Git ref in a plugin source.

### Keep an enrolled workstation in sync

Rerun the enrollment command without `-Profile` to fast-forward the **company** checkout, refresh its defaults and run `mise bootstrap --yes`. Plain `mise bootstrap` reapplies the currently installed defaults; `--update` alone does not fetch this nested checkout. The `post-tools` hook runs `mise upgrade --global --yes` within the effective version requests, including personal pins, then reconciles selected Windows apps and configuration packages.

- A request for `latest` follows the newest eligible release; a major-version request stays within that major. Exact pins change only when their effective declaration changes. An exact personal or project pin is not automatically converted to `latest`.
- Publishing a package does not select it for everyone. Removing it from a profile stops selecting it through that profile; cached versions may still appear in `mise ls`. Use `mise ls --current` for active selections. Source edits reach installed tools via a **new published release**, not by replacing an existing ZIP.
- This upgrades the active global environment, not every project or inactive install. Local overrides still apply. The linked backend reads releases from the checkout; mise may cache search results. The “no release date ... allowed” warning does not block upgrades.

Git does not push changes onto an idle workstation. To check hourly on Windows, first pull this version of the repo, then register the following task **once** in the enrolled user's PowerShell session. A job that calls `scripts/sync-workstation.cmd` already picks up changes to the updater. If your job calls `mise bootstrap` directly, change its action to the script below to update mise itself.

```powershell
$configDir = if ($env:MISE_CONFIG_DIR) { $env:MISE_CONFIG_DIR } else { Join-Path $HOME '.config\mise' }
$sync = (Resolve-Path (Join-Path $configDir 'leohub\scripts\sync-workstation.cmd')).Path
$action = New-ScheduledTaskAction -Execute $env:ComSpec -Argument ('/d /c ""{0}""' -f $sync)
$trigger = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Hours 1)
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
Register-ScheduledTask -TaskName 'LeoHub workstation sync' -Action $action -Trigger $trigger -Settings $settings
```

The job runs in the user's session, using the global mise directory that contains the company checkout. It needs `mise` on the user's `PATH` and noninteractive Git read access. Offline machines catch up on a later successful run. `Get-ScheduledTaskInfo -TaskName 'LeoHub workstation sync'` reports the last run time and result (0 for success).

The scheduled script updates the active `mise.exe` **before** launching a fresh bootstrap process. For a standard WinGet installation (per-user or machine Packages/Links path), it requests the newest `jdx.mise` available from the `winget` source. WinGet's “no applicable update” result is a success. For a standalone binary it runs `mise self-update --yes --no-plugins --minimum-release-age 0s` for the latest upstream stable release. WinGet can lag upstream; choose the standalone installer if upstream release timing matters. The script does not force-update a binary whose packager disabled self-update. Other updater errors stop the job and are retried on its next scheduled run. The user's PowerShell policy must permit the checkout's deployment scripts.

## Discover, install and run optional packages

The catalog is the source of current tool names, descriptions and versions. From an enrolled PowerShell session:

```powershell
mise search leohub:
$tool = Read-Host 'Tool ID from the catalog (including leohub:)'
mise ls-remote $tool
mise use -g "${tool}@latest"
mise tool $tool
mise where $tool
```

`mise install` installs without recording a selection. `mise use -g` also saves a personal default. New optional selections normally go to `config.local.toml` unless the user's own settings choose another write target. For a tool already declared by a profile, put personal overrides in `config.local.toml` rather than editing the generated defaults fragment. Use `mise exec -- <command> <arguments>` with the executable supplied by the release.

## Optional WinGet desktop apps

WinGet-backed tools use the same catalog identifiers and profile declarations as internal tools. Mise reports the **recipe version**; `winget list --id <vendor-id> --exact` reports the actual app version. A recipe's `winget` field is its exact vendor ID. Select one recipe version across projects: the current-user WinGet installation is shared.

| Recipe policy | Installation and sync |
| --- | --- |
| Numeric `winget_version` (defaults to the recipe version) | Install the pin if absent, or upgrade an older copy to it. Keep an equal or newer copy. If the versions cannot be compared, leave the app untouched and report the mismatch. |
| `winget_version = "latest"` | Install or upgrade without a vendor version pin. A globally selected app follows the newest applicable user-scope release on sync, regardless of who installed it. |

Optional `winget_options.install` and `winget_options.upgrade` lists pass one argument per token, subject to the [supported options](scripts/winget-options.json). The adapter retains control of ID, source, scope, version and noninteractive flags. Publish a new recipe revision to change these settings. A WinGet recipe needs no ZIP or launcher.

**Mise never uninstalls the Windows app.** To stop syncing a personal selection, remove the declaration from the file shown by `mise tool`. Removing the actual app requires a separate manual `winget uninstall --id <vendor-id> --exact --source winget --scope user`. If the effective configuration still requests it, sync can reinstall it.

## Require a package in a project

In the project directory, `mise use --pin <tool-id>@<version>` records the exact release in `mise.toml`. Commit that file. Any enrolled teammate can run `mise install` to install the declared tools, regardless of their workstation profile. `mise exec <tool-id>@<version> -- <command>` runs a version once without adding a personal or project declaration.

## Package sources and published artifacts

- `packages/leohub-<name>/` contains `package.toml` (LeoHub release and launch settings), `src/` and, for Node apps, an ordinary npm `package.json`. For packages with dependencies, commit `package-lock.json` here too.
- `artifacts/releases/` contains immutable, versioned ZIPs. `artifacts/catalog.json` records their descriptions, versions and SHA-256 hashes. The Lua backend reads this catalog; workstations install from the archives, never from the source folders.
- New releases target Windows. Each ZIP contains `bin/<command>.cmd` and an `app/` directory. The publisher generates the `.cmd`; package authors do not write PowerShell or shell launchers. Already published ZIPs retain their original contents.

An archive package's `package.toml` declares its catalog `name`, release `version`, `description`, runtime `tools`, `run` command and `files` to ship. `build` is optional and runs in a temporary copy of the package before collecting files. The generated command is `leohub-<name>.cmd`. For a Node app with dependencies, commit the npm lockfile, install the required dependencies during the build and include them in the release.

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
2. From the repo root, on a publisher with Python 3.11+ and mise available, run for example `python scripts/build-release.py <package-directory>`. Only the build machine needs the library registry (or its npm cache/internal mirror). The publisher stages a clean build, generates the launcher, and writes the archive and catalog record.
3. Commit source, lockfile, ZIP and catalog together. Choose a new version if the contents change; publishing refuses to replace a different archive for the same version. Optional tools need no profile edit. Change a profile pin only when rolling out a new default.
