# Move to the rebuilt 1.0.0 catalog

Use this once on a workstation or project that used the catalog before the release reset. All 15 Antenia recipes now have one published version, `1.0.0`. In particular, the `1.0.0` ZIPs for **HTTPS, WSL and kill-port** have different contents from the previous ZIPs with those names. A cached installation can look current while still running the old code.

1. From your home directory, use `mise config ls` and `mise ls --current` to locate your selections. Change personal and project pins for removed `antenia:` versions to `1.0.0`. Rename any old `leohub:` package keys to `antenia:`. Keep any unrelated SDK and vendor version pins. Leave the managed profile and defaults fragment to LeoHub.
2. Before running sync-time `apply` hooks, refresh the enrolled checkout. For the standard enrollment layout:

   ```powershell
   Set-Location $HOME
   $configDir = (mise --no-config doctor --json | ConvertFrom-Json).dirs.config
   git -C (Join-Path $configDir 'leohub') pull --ff-only
   mise ls-remote antenia:kill-port
   ```

   Use your enrollment’s checkout path if different. The catalog should list only `1.0.0`. If Git reports a conflict, follow [Recover a conflicting checkout](test-enrollment.md). For an enrollment that still lacks the `antenia:` plugin registration, repeat the [enrollment command](../tutorials/first-workstation.md) with the intended profile.
3. For each of HTTPS, WSL and kill-port that you **use and already have installed at `1.0.0`**, force a reinstall. For example:

   ```powershell
   mise install --force antenia:kill-port@1.0.0
   ```

   Substitute the relevant ID. Reinstalling HTTPS or WSL runs its `apply` command: review the [Windows effects](../reference/catalog.md) first. Do not select or reinstall WSL just to migrate an unrelated package.
4. From your home directory run `mise bootstrap --update --yes`. In each affected project, refresh any tracked mise lockfile for the new selections, then run `mise install`. Check `mise ls --current` for active versions. An older version still present in `mise ls --installed` is a local copy, not a published release.

For TortoiseSVN, mise should report recipe `1.0.0`. WinGet still targets application build `1.14.9.29743`; the recipe does not downgrade a newer installation.
