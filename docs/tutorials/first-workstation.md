# Enroll your first Windows workstation

In this tutorial you’ll enroll a fresh Windows account with common defaults, inspect the catalog, and run a package once. Use a Windows workstation or VM intended for enrollment, with WinGet, internet access and read access to the LeoHub Git repository. Enrollment installs Claude Desktop and the LeoHub CLI and sets the [account environment variables](../reference/catalog.md#windows-account-settings).

1. In a regular PowerShell session, install mise:

   ```powershell
   winget install --id jdx.mise --exact
   ```

   Open a new PowerShell window and run `mise --version`. You need **2026.12.6 or newer**.

2. Start in your home directory and enroll without a named profile:

   ```powershell
   Set-Location $HOME
   $configDir = (mise --no-config doctor --json | ConvertFrom-Json).dirs.config
   mise bootstrap --from https://github.com/leopoldhub/mise-experiments.git --from-dir (Join-Path $configDir 'leohub') --update --yes
   ```

   Wait for bootstrap to finish. Run `mise config ls` and look for `conf.d/00-leohub-defaults.toml`. This is where your workstation picks up LeoHub’s defaults.

3. Ask the installed CLI which profile you joined:

   ```powershell
   mise exec -- leohub list
   ```

   On this fresh account you should see `Current profile: (none)` and `dev` in the available profiles. You already have access to the catalog.

4. Look up an optional tool and run its version command:

   ```powershell
   mise search antenia:kill-port
   mise ls-remote antenia:kill-port
   mise exec antenia:kill-port@1.0.0 -- kill-port --version
   ```

   The search result names the package `antenia:kill-port`. The last command prints `1.0.0`; it doesn’t stop a process or save a global selection. Run `mise exec -- leohub list` again: your profile is still `(none)`.

To keep a tool for daily use or join `dev`, see [Manage tools and profiles](../how-to/manage-tools.md).
