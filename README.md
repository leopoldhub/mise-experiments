# LeoHub tools for Windows workstations

LeoHub provides the `antenia:` mise backend for Antenia’s workstation packages. Enroll once to make its catalog available; then use ordinary mise commands for company packages, whether or not they are in your workstation profile. The repository provides the backend and publisher. Workstation profiles can select company packages and SDKs directly from mise. An authenticated Git checkout is sufficient: there is no Scoop, npm or PyPI registry to run.

## Enroll or update

With mise 2026.12.6 or newer installed, enroll in the [dev profile](profiles/dev.toml) from your home directory in a regular Windows PowerShell session:

```powershell
$configDir = (mise --no-config doctor --json | ConvertFrom-Json).dirs.config
mise -E dev bootstrap --from https://github.com/leopoldhub/mise-experiments.git --from-dir (Join-Path $configDir 'leohub') --update --yes
```

The dev profile requests Temurin JDKs 8, 17 and 25, Node.js 26, Maven 3.10, Apache Tomcat 9 and 10.1, and the latest mkcert CLI. Tomcat 10.1 needs Java 11 or newer; select the profile’s JDK 17 or 25 when running it. On Windows, Git tracks the latest applicable WinGet release for the current user. TortoiseSVN 1.14.9 (WinGet version `1.14.9.29743`) installs machine-wide and may prompt for administrator approval. On install and upgrade its MSI receives `ADDLOCAL=ALL`, including the Explorer integration and `svn.exe`. Verify in a new terminal with `svn --version --quiet`. If an equal or newer installation lacks the CLI, sync keeps that version; use the installer’s Modify option to add the command-line tools. Java 8 is first on the profile’s PATH by default. To run with a different JDK, use e.g. `mise exec java@temurin-17 -- java -version`. Omit `-E dev` for enrollment without profile tools.

On a fresh device, install mise first with `winget install --id jdx.mise --exact` and open a new PowerShell window. Mise can provision missing Git before cloning. For a private repo, use its authenticated Git URL.

`--from-dir` takes a filesystem path. `dirs.config` is the directory mise actually uses, including `MISE_CONFIG_DIR` or XDG overrides. Omit `--from-dir` and mise instead uses its data directory for the checkout. Here we keep the checkout under the active config for both manual and scheduled sync; enrollment without a profile still loads the [common tools](common.toml). To assign defaults later, add `profiles/<name>.toml` with the required mise declarations and enroll with `mise -E <name> bootstrap ...`. The [bootstrap project](mise.toml) uses mise's dotfile support to write **one** global defaults fragment, `conf.d/00-leohub-defaults.toml`. The fragment includes the common tools first, then the selected profile, if any. Mise loads `conf.d/*.toml` **before** the user's `config.toml` and `config.local.toml`, so their values win on overlapping keys. Nothing is written to those personal files or their Git history, and no global mise environment selection needs changing. `mise config ls` shows the load order. Single-file global config overrides disable fragment discovery.

The dev profile also selects Claude Code (`claude@latest`) through mise. For every Windows enrollment, including those without a named profile, WinGet installs and updates [Claude Desktop](https://apps.microsoft.com/detail/9p6k58ths811) for the enrolled user from the `msstore` source.

On Windows, the `dev` profile also installs JetBrains Toolbox, HeidiSQL, Notepad++, and WinSCP from WinGet and tracks their latest applicable versions. Notepad++ installs machine-wide and may prompt for administrator approval.

ShareX and Bruno are optional. To select either for your account:

```powershell
mise use -g antenia:sharex
mise use -g antenia:bruno
```

### List, join, or leave a workstation profile

The `leohub` command (`antenia:leohub`) is included in common Windows enrollment. On an existing workstation, run `mise bootstrap --update --yes` from your home directory once to pick it up.

```powershell
leohub list       # Show profiles in this enrollment’s checkout and the current selection
leohub join dev   # Switch to dev and apply its tools with mise bootstrap
leohub leave      # Return to common defaults
```

One profile is active at a time. Leaving keeps your enrollment and personal tool selections; it does not uninstall desktop applications. `list` works offline against the local checkout. Run the normal sync to discover newly published profiles.

### Optional: WSL and Docker Desktop

Neither tool is selected by default. To enable WSL on Windows, and optionally install Docker Desktop with the WSL 2 backend, run these in order (skip the first command if WSL 2 is already set up):

```powershell
mise use -g antenia:wsl@1.2.0
mise use -g antenia:docker-desktop@latest
```

Docker Desktop uses WinGet (`Docker.DockerDesktop`, machine scope, latest applicable vendor release). The WSL package runs `wsl.exe --install --no-distribution` to enable the platform, requesting elevation for initial setup. It does not install, launch, register, unregister, or check for Ubuntu or any other distribution. An empty distribution list is valid. Existing distributions are left in place.

If Windows reports successful activation pending a restart, restart manually before using WSL or Docker. Older `1.1.x` pins still have the Ubuntu behavior; select `1.2.0` to switch. Docker Desktop needs hardware virtualization and [WSL 2.1.5 or later](https://docs.docker.com/desktop/features/wsl/); on an older WSL installation, run `wsl --update`. Start Docker Desktop from Start, then use `wsl --version` and `docker version` to check the WSL runtime and Docker client/server.

### Development HTTPS (Windows `dev` profile)

`antenia:https` runs its Python apply script with mise-managed Python 3.13 on installation and on workstation sync. **On first apply, or if you remove `C:\SSL\.generated`, it clears the contents of `C:\SSL` before generating a local CA.** Use this dedicated directory only for this setup. The enrolled account must own and be able to write it. The package restricts access to the account, SYSTEM and local Administrators before generating private keys. Keys and passwords are generated on the workstation, never published in the package.

The RSA application certificate covers `localhost`, `127.0.0.1`, and `::1`. In a marked directory the CA/key are reused, the leaf is reissued when missing, invalid or within 30 days of expiry, and application stores are derived from that same key and certificate. A missing or invalid CA/key in a marked directory stops the run instead of silently changing the trust anchor. The generated `anteniacert.pass` protects both application stores. `java-trust.jks` combines the Temurin 17 distribution's `cacerts` with the development CA; the public truststore password is `changeit`.

Only the **public** development root is added to Windows `CurrentUser\Root`. The three JSSE truststore properties are merged into the **user** `JAVA_TOOL_OPTIONS`; unrelated options are retained. The package replaces active HTTP/HTTPS connectors in installed mise Tomcats and Tomcat homes directly below `C:\tools`. AJP connectors and unrelated XML elements remain in place. The connectors use ports 8080/8443; only one such server can bind these ports at once. The enrolled account needs write access to the target `conf/server.xml` files.

Reopen the terminal/IDE and restart Tomcat to pick up environment and connector changes. To reapply or check a running server:

```powershell
mise exec -- leohub-https.cmd apply
[Environment]::GetEnvironmentVariable('JAVA_TOOL_OPTIONS', 'User')
curl.exe -I https://localhost:8443/
```

### Windows account environment

On enrollment and sync, LeoHub sets `FOXNET_DIR`, `GED_DIR`, `NOVANET_DIR`, `OWLNET_DIR`, and `PORTAIL_APP_FOLDER` to `C:\tools\applications` for the **current Windows user**, including when no profile is selected. The declarations are in [user-environment.json](user-environment.json). They apply outside mise as well; existing processes may need to be restarted to inherit the new values. To check the saved value directly, run `[Environment]::GetEnvironmentVariable('FOXNET_DIR', 'User')` in PowerShell.

### Optional: test enrollment in isolation

To test another LeoHub checkout on an already enrolled device, open a **new PowerShell window**, start in `$HOME`, and set the following **before running mise**:

```powershell
Set-Location $HOME
$env:MISE_CONFIG_DIR = Join-Path $env:LOCALAPPDATA 'LeoHub\mise-config'
$env:MISE_DATA_DIR   = Join-Path $env:MISE_CONFIG_DIR 'data'
$env:MISE_CACHE_DIR  = Join-Path $env:MISE_CONFIG_DIR 'cache'
$env:MISE_STATE_DIR  = Join-Path $env:MISE_CONFIG_DIR 'state'

mise bootstrap --from https://github.com/leopoldhub/mise-experiments.git --from-dir (Join-Path $env:MISE_CONFIG_DIR 'leohub') --update --yes
mise config ls
```

The `MISE_CONFIG_DIR` line alone separates the profile and checkout, **not** the installed backend. The data directory separates plugins, installs and shims, the cache separates catalog lookups, and the state directory separates mise's local bookkeeping. If your shell explicitly overrides any of those subdirectories (e.g. `MISE_PLUGINS_DIR`), unset or redirect that override in the test shell too. Use the same variables when reopening the test environment; closing the window leaves the main environment selected in other windows. Use `mise bootstrap --update --yes` in the test shell for subsequent updates; do not register the workstation's scheduled task there.

This is mise isolation, not a separate Windows user: managed files outside mise, WinGet installations and configuration-package effects still target the same account. Use a disposable user or VM to isolate those effects as well. Avoid `#` in the checkout path: mise 2026.12.6 interprets it as a Git ref in a plugin source.

### If an older `--adopt` checkout cannot fast-forward

If `mise bootstrap --update` reports local changes to a tracked `config.toml` **at the root of the mise config directory**, check the layout before retrying. Older enrollments used that directory itself as the company Git checkout. In the fragment layout the checkout is its `leohub/` child, and `config.toml` belongs to the user. A fetch can succeed even though Git refused to merge. Stashing and reapplying the whole old file is not a migration: it contains the old company hooks and plugin path as well as local edits.

For an isolated test, leave the old directory intact. In a new PowerShell window follow the isolated enrollment commands above, using a fresh sibling such as `LeoHub\mise-config-v2` in the first assignment. This preserves the old working tree, Git index and any ignored `*.local.toml` files. After verifying the new enrollment with `mise config ls`, carry over the desired personal declarations only. Use `git -C <old-directory> diff HEAD -- config.toml` to distinguish tracked edits from the old company baseline; also check `config.local.toml` for optional selections, which that diff won't show. Do not copy the old company bootstrap or plugin configuration over the new defaults.

### Keep an enrolled workstation in sync

After enrollment, run this from your home directory:

```powershell
mise bootstrap --update --yes
```

The global fragment declares the LeoHub checkout in `[bootstrap.repos]` and remembers the selected profile. Mise fast-forwards the checkout, refreshes the defaults fragment and applies the profile in the same run. No repository URL or `-E` flag is needed. The `post-tools` hook upgrades global tools within their effective version requests. If your main mise directory is itself a Git checkout with an upstream, mise may also fast-forward that checkout as part of its normal `--update` behavior.

If an assigned profile is retired, sync drops its defaults and leaves the workstation enrolled without a profile. Personal tool requests are not removed; remove any obsolete catalog pins from the file shown by `mise config ls` if they block updates.

Use the enrollment command again only to change profile, or once to update an older **fragment-based** enrollment whose fragment does not yet declare `[bootstrap.repos]`.

- A request for `latest` follows the newest eligible release; a major-version request stays within that major. Exact pins change only when their effective declaration changes. An exact personal or project pin is not automatically converted to `latest`.
- Publishing a package does not select it for everyone. Removing it from a profile stops selecting it through that profile; cached versions may still appear in `mise ls`. Use `mise ls --current` for active selections. Source edits reach installed tools via a **new published release**, not by replacing an existing ZIP.
- This upgrades the active global environment, not every project or inactive install. Local overrides still apply. The linked backend reads releases from the checkout; mise may cache search results. The “no release date ... allowed” warning does not block upgrades.

Git does not push changes onto an idle workstation. To check hourly on Windows, first pull this version of the repo, then register the following task **once** in the enrolled user's PowerShell session. A job that calls `scripts/sync-workstation.cmd` already picks up changes to the updater. If your job calls `mise bootstrap` directly, change its action to the script below to update mise itself.

```powershell
$configDir = (mise --no-config doctor --json | ConvertFrom-Json).dirs.config
$sync = (Resolve-Path (Join-Path $configDir 'leohub\scripts\sync-workstation.cmd')).Path
$action = New-ScheduledTaskAction -Execute $env:ComSpec -Argument ('/d /c ""{0}""' -f $sync)
$trigger = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Hours 1)
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
Register-ScheduledTask -TaskName 'LeoHub workstation sync' -Action $action -Trigger $trigger -Settings $settings
```

The job runs in the user's session, using the global mise directory that contains the company checkout. It needs `mise` on the user's `PATH` and noninteractive Git read access. Offline machines catch up on a later successful run. `Get-ScheduledTaskInfo -TaskName 'LeoHub workstation sync'` reports the last run time and result (0 for success).

The scheduled script updates the active `mise.exe` **before** launching a fresh bootstrap process. For a standard WinGet installation (per-user or machine Packages/Links path), it requests the newest `jdx.mise` available from the `winget` source. WinGet's “no applicable update” result is a success. For a standalone binary it runs `mise self-update --yes --no-plugins --minimum-release-age 0s` for the latest upstream stable release. WinGet can lag upstream; choose the standalone installer if upstream release timing matters. The script does not force-update a binary whose packager disabled self-update. Other updater errors stop the job and are retried on its next scheduled run. The user's PowerShell policy must permit the checkout's deployment scripts.

### Migrate existing package selections

On an already enrolled workstation, update the package keys in personal and project mise configs from the old `leohub:` prefix to `antenia:`, keeping their versions and options. For example, `"leohub:kill-port" = "1.0.1"` becomes `"antenia:kill-port" = "1.0.1"`. From your home directory run `mise bootstrap --update --yes` to refresh the managed profiles and register the renamed backend. Then run `mise install` in any project whose declarations you changed. The `kill-port` command and release filenames are unchanged.

## Discover, install and run optional packages

The catalog lists the available `antenia:` tools, descriptions and versions. From an enrolled PowerShell session:

```powershell
mise search antenia:
$tool = Read-Host 'Tool ID from the catalog (including antenia:)'
mise ls-remote $tool
mise use -g "${tool}@latest"
mise tool $tool
mise where $tool
```

`mise install` installs without recording a selection. `mise use -g` also saves a personal default. New optional selections go to the standard global `config.toml` unless you have configured a different write target. Existing entries in `config.local.toml` still load and take precedence; no migration is needed. For a tool already declared by a profile, put personal overrides in `config.local.toml` rather than editing the generated defaults fragment. Use `mise exec -- <command> <arguments>` with the executable supplied by the release.

To find and stop a local Windows TCP listener:

```powershell
mise use -g antenia:kill-port@1.0.1
kill-port
```

Press Enter at the port prompt to browse listeners by port, process name, PID and address. You can also pass ports directly (`kill-port 3000 8080`). The command asks before stopping processes; add `--yes` to skip confirmation when passing ports directly.

### Replace a saved HeidiSQL password (optional, Windows)

Close HeidiSQL to avoid it saving stale session settings on exit. Select the command once, then preview or update the sessions for a **database username**:

```powershell
mise use -g antenia:replace-password-heidi
replace-password-heidi --user someuser --dry-run
replace-password-heidi --user someuser
```

The command prompts for the new password without echoing it and asks before writing. It updates only the saved `Password` in matching registry sessions, including nested groups, under `HKCU:\Software\HeidiSQL\Servers` by default. It does not change the database account itself. Use `--target` to select another sessions key. With no arguments it prompts for username, password and dry-run mode. For existing automation, the legacy single-dash flags still work: supplying both `-user` and `-password` runs without prompting (`-non-interactive` rejects missing values). A password passed on the command line can appear in history or process listings. Use `--help` for all options.

## Optional WinGet desktop apps

WinGet-backed tools use the same catalog identifiers and profile declarations as internal tools. Mise reports the **recipe version**; `winget list --id <vendor-id> --exact` reports the actual app version. A recipe's `winget` field is its exact vendor ID. Select one recipe version across projects: the Windows installation is shared within its scope.

| Recipe policy | Installation and sync |
| --- | --- |
| Numeric `winget_version` (defaults to the recipe version) | Install the pin if absent, or upgrade an older copy to it. Keep an equal or newer copy. If the versions cannot be compared, leave the app untouched and report the mismatch. |
| `winget_version = "latest"` | Install or upgrade without a vendor version pin. A globally selected app follows the newest applicable release in the declared scope on sync, regardless of who installed it. |

Optional `winget_options.install` and `winget_options.upgrade` lists pass one argument per token, subject to the [supported options](scripts/winget-options.json). The `winget_source` defaults to `"winget"`; set it to `"msstore"` for Microsoft Store product IDs. The default `winget_scope` is `"user"`; explicitly set it to `"machine"` for an all-users installer. `"auto"` looks in user scope first, then machine scope, requests user scope for a fresh install and rechecks both scopes afterward. Upgrades target the detected scope. Explicit user and machine recipes stay scope-strict; command options cannot override it. Publish a new recipe revision to change these settings. A WinGet recipe needs no ZIP or launcher.

**Mise never uninstalls the Windows app.** To stop syncing a personal selection, remove the declaration from the file shown by `mise tool`. Removing the actual app requires a separate manual `winget uninstall --id <vendor-id> --exact --source winget --scope user`. If the effective configuration still requests it, sync can reinstall it.

## Require a package in a project

In the project directory, `mise use --pin <tool-id>@<version>` records the exact release in `mise.toml`. Commit that file. Any enrolled teammate can run `mise install` to install the declared tools, regardless of their workstation profile. `mise exec <tool-id>@<version> -- <command>` runs a version once without adding a personal or project declaration.

## Package sources and published artifacts

- `packages/leohub-<name>/` contains `package.toml` (LeoHub release and launch settings), `src/` and, for Node apps, an ordinary npm `package.json`. For packages with dependencies, commit `package-lock.json` here too.
- `artifacts/releases/` contains immutable, versioned ZIPs. `artifacts/catalog.json` records their descriptions, versions and SHA-256 hashes. The Lua backend reads this catalog; workstations install from the archives, never from the source folders.
- New releases target Windows. Each ZIP contains `bin/<command>.cmd` and an `app/` directory. The publisher generates the `.cmd` as the Windows entry point. Prefer Python for package scripts: declare the interpreter in `tools`, use a run command such as `python apply.py`, and list the Python modules in `files`. Already published ZIPs retain their original contents.

An archive package's `package.toml` declares its catalog `name`, release `version`, `description`, runtime `tools`, `run` command and `files` to ship. `build` is optional and runs in a temporary copy of the package before collecting files. The generated command is `leohub-<name>.cmd`. For a standalone, single-file Python CLI, `python_console = "script.py"` replaces `run` and packages `<name>.exe` with a distlib launcher and embedded Python entry point; no batch file or PowerShell is involved. Set `short_launcher = true` to also ship `<name>.cmd`. For a Node app with dependencies, commit the npm lockfile, install the required dependencies during the build and include them in the release.

The Node `package.json` contains standard npm metadata, including `"scripts": { "start": "node src/main.js" }`. From the package directory you can use `npm start -- <arguments>`. The generated Windows launcher selects the runtime, runs the same command in the installed app directory, forwards user arguments and returns the exit code. It suppresses npm's banner for machine-readable output and preserves the caller's directory for relative file arguments. No launcher details belong in `package.json`.

## Idempotent configuration packages (Windows)

A package can expose an `apply` subcommand that sets its user-level configuration. Its ordinary `.cmd` launcher remains the manual entry point (for example `mise exec -- leohub-<name>.cmd apply`). To opt in to automatic execution, add **one** of these values in that package's `package.toml` and publish a new version:

| Field | When the same `apply` command runs |
| --- | --- |
| `apply = "install"` | After the backend verifies and extracts this release on install, reinstall, or upgrade, including manual `mise use` outside the role. |
| `apply = "sync"` | All of the above, and again after the tools upgrade phase on each Windows bootstrap while this release is selected globally. |
| Omitted | No automatic execution (the default for ordinary CLI tools). |

The publisher records the policy **per release** in the catalog. Implement `apply` to succeed without changes when the target already matches, to tolerate retries after partial changes, and to exit nonzero on failure. A first installation during bootstrap may run it twice. Select one version of a sync-time configuration package per user to avoid applying conflicting versions. The sync pass uses global selections, not every package on disk. A failed install-time apply fails the install; a failed sync-time apply fails the bootstrap and is retried at the next sync. This does not roll back external changes or undo them on uninstall. Commands run as the enrolled user; machine-level policies need a deployment context with those permissions.

## Build the catalog packages

From a clone of this repository with mise installed:

```sh
mise trust
mise install
mise run build
```

This installs the project’s Python and Node.js build tools and builds every current package into `dist/` (catalog and release ZIPs). To build just one package, run `mise run build packages/leohub-kill-port`. Node dependencies are installed from the package lockfile in a temporary build directory. Building does not enroll the machine or install the catalog packages.

The build also creates `dist/leohub-static.tar.gz`, a snapshot of the files needed on workstations. Extract it at the document root to preserve their relative paths:

- `mise.toml` (enrollment settings), `defaults.toml.tera`, `common.toml`, `profiles/`, and `user-environment.json` supply enrollment settings.
- `metadata.lua`, `hooks/`, `lib/`, and the Windows runtime scripts and WinGet options under `scripts/` support discovery, installation, and sync.
- `artifacts/catalog.json` and `artifacts/releases/` hold published releases, including older pins, plus any new versions in the local build catalog. If the working tree rebuilds an already published version, the hosted snapshot keeps the published checksum and ZIP. Use a new version to distribute changed bytes.

The archive omits package authoring sources, build tools, tests, and Git metadata. It prepares the files for hosting; the current enrollment and update commands still require a Git origin.

## Publish a company package

1. Update its sources and choose a new release version in `package.toml`. The publisher reads the name and version there, independently of npm metadata. After changing dependencies, update the lockfile with npm. Node packages need no npm publication.
2. From the repo root, run `mise exec -- python scripts/build-release.py <package-directory>` to write the release into `artifacts/`. Only the build machine needs the library registry (or its npm cache/internal mirror). The publisher stages a clean build, generates the launcher, and writes the archive and catalog record.
3. Commit source, lockfile, ZIP and catalog together. Choose a new version if the contents change; publishing refuses to replace a different archive for the same version. Optional tools need no profile edit. Change a profile pin only when rolling out a new default.
