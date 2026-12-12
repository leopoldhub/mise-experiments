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
| `developer` | `node@26`, `leohub:digest@1.1.0` |
| `qa` | Developer tools plus `leohub:verify@1.2.0` |

Every profile installs the backend from the adopted checkout and copies `workstation.json` to `~/.config/leohub/workstation.json`. That file chooses the sample digest algorithm (`sha256` or `sha512`). Run `mise bootstrap --update --yes` to fetch the latest catalog and apply the saved profile. For recurring Windows updates, schedule that command as the enrolled user with the same `MISE_CONFIG_DIR`. The linked backend reads releases from the checkout; mise may cache search and version lists.

## Discover, install and run optional packages

`leohub:uuid` is optional in every profile. After updating the checkout, generate a UUID for test data:

```powershell
mise ls-remote leohub:uuid
mise use -g leohub:uuid@1.1.0
mise exec -- leohub-uuid.cmd            # one UUID v4
mise exec -- leohub-uuid.cmd -Count 5   # five UUIDs, one per line
```

To explore and install other tools, for example from a PO workstation:

```powershell
mise search leohub:                 # list the catalog with descriptions
mise search leohub:ver              # find a matching tool
mise ls-remote leohub:verify        # available versions
mise install leohub:verify@1.2.0    # install only, without selecting a default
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

The **tool identifier** is `leohub:verify`; its **Windows executable** is `leohub-verify.cmd`. The verifier runs `mise exec leohub:digest@1.1.0` and the digest launcher runs `mise exec node@26`. With mise's default exec auto-install setting, a PO selecting only the verifier gets its runtimes on first use; neither dependency is added to the user's global selections. QA explicitly selects all three so bootstrap installs them up front. If auto-install is disabled, install the runtime dependencies first with `mise install leohub:digest@1.1.0 node@26`. Node comes from mise's Node backend (`MISE_NODE_MIRROR_URL` can point at an internal mirror).

## Require a package in a project

In the project directory, `mise use --pin leohub:verify@1.2.0` records the release for the project rather than the user. Equivalently, commit this `mise.toml`:

```toml
[tools]
"leohub:verify" = "1.2.0"
```

An enrolled teammate runs `mise install` in the project and then `mise exec -- leohub-verify.cmd ...`. The project requirement does not depend on the teammate having selected the QA role or having run `mise use -g` first. Use `mise exec leohub:verify@1.2.0 -- leohub-verify.cmd ...` for a one-off invocation without changing any config.

## Publish a company package

- `metadata.lua` and `hooks/backend_*.lua` implement the standard mise backend interface: list tools, list versions, install a release and expose its `bin/` directory. `lib/catalog.lua` lists descriptions and versions with SHA-256 per archive. The installer accepts only catalog entries and checks the archive before extraction.
- `packages/` contains the CLI sources and platform launchers. `scripts/build-release.py` builds immutable, reproducible ZIPs in `releases/` (Python is needed only on the publisher machine). For example, after updating the digest sources and its `package.json` version, run `python scripts/build-release.py leohub-digest 1.2.0`.
- Append the new version and printed hash to the tool in `lib/catalog.lua` (oldest first). Commit the sources, ZIP and catalog together. To roll that release out by default, also change the pin in `config.digest.toml` or `config.verify.toml`. A catalog entry alone makes a tool available without adding it to any role.
