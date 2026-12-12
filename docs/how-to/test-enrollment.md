# Test a separate enrollment or recover a conflicting checkout

Use a disposable Windows account or VM to isolate desktop apps, certificate stores and environment changes. Separate mise directories alone isolate the backend, installs and configuration, **not** the Windows account or machine-wide effects.

## Set up a second mise environment

Open a new PowerShell window. Before running mise, redirect all four directories to a fresh location:

```powershell
Set-Location $HOME
$env:MISE_CONFIG_DIR = Join-Path $env:LOCALAPPDATA 'LeoHub\mise-config-test'
$env:MISE_DATA_DIR   = Join-Path $env:MISE_CONFIG_DIR 'data'
$env:MISE_CACHE_DIR  = Join-Path $env:MISE_CONFIG_DIR 'cache'
$env:MISE_STATE_DIR  = Join-Path $env:MISE_CONFIG_DIR 'state'
mise bootstrap --from https://github.com/leopoldhub/mise-experiments.git --from-dir (Join-Path $env:MISE_CONFIG_DIR 'leohub') --update --yes
mise config ls
```

Redirect any explicit subdirectory overrides such as `MISE_PLUGINS_DIR` too. Avoid `#` in the path: mise interprets it as a ref in plugin sources. Check `mise config ls` for the test fragment before applying a profile. Use the same variables when reopening the test environment. Skip scheduled-task registration for this checkout.

## Recover a conflicting checkout

If `mise bootstrap --update` reports local changes to a tracked root `config.toml`, check whether the global config directory itself is the old company Git checkout. In the current layout the company repo is its `leohub/` child. A successful fetch does not mean Git applied the update.

Leave the old tree intact. Enroll in a fresh sibling directory using the steps above. Compare `git -C <old-directory> diff HEAD -- config.toml` and inspect ignored `*.local.toml` files. After verifying the new enrollment, copy the personal declarations you need. Do not copy the old company bootstrap hooks or plugin paths over the new defaults. In a current-layout checkout with legitimate local edits, resolve those edits before retrying the fast-forward.
