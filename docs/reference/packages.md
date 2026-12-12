# Package and artifact reference

The [publisher](../../scripts/build-release.py) reads `packages/leohub-<name>/package.toml`. The catalog ID is `antenia:<name>`. LeoHub release numbers are independent of Node metadata, SDK versions and WinGet installer versions.

| Common field | Meaning |
| --- | --- |
| `name` | Lowercase letters and digits, with optional hyphen-separated components. |
| `version` | Three numeric components for archives; two to four for WinGet recipes. |
| `description` | Text returned by `mise search`. |

## Archive packages

| Field | Meaning |
| --- | --- |
| `tools` | Runtime selectors passed to `mise exec`; also used by the build command. |
| `run` | Application command, e.g. `python apply.py` or `npm start`. The publisher generates `bin/leohub-<name>.cmd`. |
| `short_launcher` | `true` adds `bin/<name>.cmd` for the same `run` command. |
| `python_console` | Alternative to `run`: a single `.py` file and one versioned Python tool. Generates `bin/<name>.exe` with a distlib launcher and embedded Python entry point. Incompatible with `apply`. |
| `build` | Optional command run in a temporary copy before collecting files. |
| `files` | List of files or directories to include under `app/`; may be empty for standalone Python CLIs. |
| `apply` | Omitted: manual CLI. `install`: run `apply` after install or reinstall. `sync`: also run `apply` after global tool upgrades during Windows bootstrap. |

The `.cmd` launcher runs from the installed `app/`, forwards arguments and returns the exit code. `LEOHUB_CALLER_CWD` records the caller’s directory. For Node packages `scripts.start` belongs in `package.json`; the launcher uses `npm start --` and suppresses npm’s banner. The [kill-port manifest](../../packages/leohub-kill-port/package.toml) uses `npm ci` with a committed lockfile and ships runtime dependencies. Workstations need the runtime but do not fetch npm dependencies.

Apply commands run as the enrolled user. An install during sync can run `apply` twice, so it must tolerate repeats and retries after partial changes. A failure at install fails the install; a failure during sync stops the sync. Uninstall does not undo external changes.

## WinGet recipes

| Field | Meaning |
| --- | --- |
| `winget` | Exact WinGet package ID or Store product ID; one-to-one mapping to the catalog name. No ZIP or launcher. |
| `winget_source` | `winget` (default) or `msstore`. |
| `winget_scope` | `user` (default), `machine`, or `auto`. Explicit scopes remain strict during detection and upgrades. |
| `winget_version` | Omitted: use recipe version. Numeric: install the pin or upgrade an older copy; leave equal/newer copies alone. `latest`: let WinGet choose on each install or global sync. |
| `winget_options.install`, `winget_options.upgrade` | Arrays of individual arguments allowed by the [option schema](../../scripts/winget-options.json). Cannot override identity, source or scope. |

Mise records the recipe; `winget list --id <vendor-id> --exact` reports the application. If a pinned version cannot be compared, the adapter reports the mismatch without changing the app.

## Outputs

| Path | Contents |
| --- | --- |
| `artifacts/catalog.json` | Published descriptions and release records. Archive records have `sha256` and optional `apply`; WinGet records carry the vendor policy. |
| `artifacts/releases/leohub-<name>-<version>.zip` | Published Windows package. The backend verifies the checksum before extracting it. |
| `dist/catalog.json`, `dist/releases/` | Local build output from working-tree manifests. A full build lists all current packages; a single-package build updates the local catalog. |
| `dist/leohub-static.tar.gz` | Workstation layout: enrollment-only `mise.toml`, defaults template, common config, profiles, account environment, backend metadata/hooks/Lua libraries, runtime scripts and WinGet options, `artifacts/catalog.json` and referenced ZIPs. Excludes Git metadata, tests and authoring sources. |
