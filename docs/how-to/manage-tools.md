# Manage profiles and tool selections

Use an enrolled Windows account. The examples use `mise exec --` so they work without adding mise shims to PowerShell’s PATH. With mise activated, you can invoke `leohub`, `kill-port` and other selected commands directly.

## Join or leave the developer profile

Before joining `dev`, check the [profile contents and HTTPS effects](../reference/catalog.md). **First-time HTTPS setup clears `C:\SSL` if `C:\SSL\.generated` is absent.** Move any unrelated files out of that directory first. Machine-wide installers can request elevation.

```powershell
mise exec -- leohub list
mise exec -- leohub join dev
mise exec -- leohub list
```

The last command should report `Current profile: dev`. If a newly published profile isn’t listed, [sync the checkout](sync.md) first. On a new machine you can join in one step by adding `-E dev` before `bootstrap` in the [enrollment command](../tutorials/first-workstation.md).

To return to common defaults, run `mise exec -- leohub leave`. Your personal and project declarations still apply. Leaving does not remove desktop apps or undo changes already made to Windows.

## Choose an optional tool

From your home directory, run `mise search antenia:`. To select ShareX for your Windows account:

```powershell
mise use -g antenia:sharex
mise tool antenia:sharex
winget list --id ShareX.ShareX --exact
```

The second command identifies the mise selection; the third identifies the installed Windows app. Substitute `antenia:bruno` and `Bruno.Bruno` for Bruno. For a personal override of a managed default, use `config.local.toml` in the mise config directory. Avoid editing the generated defaults fragment. To stop syncing an optional app, remove its personal declaration from the file shown by `mise tool`. Use Windows Installed apps to uninstall the app itself if desired.

## Pin a package for teammates

From the project directory, select a release and commit the resulting `mise.toml` (and the updated lockfile if your project tracks one):

```powershell
mise use --pin antenia:kill-port@1.0.0
```

An enrolled teammate can now run `mise install` in that directory, then `mise exec -- kill-port --version`. No global selection or developer profile is required.
