# LeoHub: Windows workstation tools managed by mise

This repo is a global mise configuration for a company workstation. **Mise installs and runs both company packages and Node.** The versioned ZIPs in `releases/` travel with the Git checkout, so private Git access is enough to distribute the company tools. There is no separate package registry or Scoop installation. Node 26 comes from mise's Node backend; set `MISE_NODE_MIRROR_URL` if workstations require an internal Node mirror.

| Role | Active tools |
| --- | --- |
| `po` | No tools by default; bootstrap copies the sample digest algorithm setting |
| `developer` | `node@26`, `http:leohub-digest@1.1.0` (A) |
| `qa` | Developer tools plus `http:leohub-verify@1.1.0` (B) |

## Enroll a fresh Windows user

Install current mise (`winget install --id jdx.mise --exact`) and open a new PowerShell session. From your home directory:

```powershell
$repo = 'https://github.com/leopoldhub/mise-experiments.git'
mise -E qa bootstrap --adopt $repo --save-env --yes
mise ls --current
```

Substitute `developer` or `po` for `qa`. Use your authenticated Git URL for a private repo. `--adopt` makes the checkout the user's **global mise configuration**; use a fresh mise config directory for this experiment. `--save-env` remembers the role locally. Current mise can install missing Git via the host package manager before cloning. A private repo still needs working Git credentials.

### Test alongside an existing global config

If `--adopt` reports that `~/.config/mise` already exists and is not a Git checkout with an origin, adoption stopped before installing anything. For an experiment, use a separate config directory in the current PowerShell session:

```powershell
$env:MISE_CONFIG_DIR = Join-Path $env:LOCALAPPDATA 'LeoHub\mise-config'
mise -E qa bootstrap --adopt https://github.com/leopoldhub/mise-experiments.git --save-env --yes
mise ls --current
```

Keep this variable set for the verification and update commands below. The QA tools and your personal tools share mise's install store, but their configurations are not merged. Close this PowerShell window to return to your usual config. To resume QA testing in a new window, set the same variable again; the checkout and saved role are already there. A scheduled update for this isolated setup must set the same variable before running mise.

## Add an internal package outside your role

Roles are defaults. From the enrolled user's home directory, select the role **and** the optional command by name. For example, a PO can add the verifier without switching to QA:

```powershell
mise -E po,leohub-verify bootstrap --update --save-env --yes
mise ls --current
mise where http:leohub-verify
```

The `leohub-verify` selection in `miserc.toml` loads both `digest` and `verify`, so the user gets B, A and Node 26. To add only A, use `po,leohub-digest`. For a developer who wants B, use `developer,leohub-verify`. Keep `MISE_CONFIG_DIR` set if using the isolated setup above.

`-E` replaces the selected list; include your role and any previous extras you want to keep. `--save-env` writes the list to the ignored `miserc.local.toml` on this machine. Later `mise bootstrap --update --yes` retains those choices and follows the centrally declared package versions. To return to PO defaults, run `mise -E po bootstrap --save-env --yes`; this deactivates the tools without uninstalling cached versions.

## Verify the QA installation

Run these from an ordinary PowerShell window; `mise exec` does not require shell activation:

```powershell
mise where http:leohub-digest
mise where http:leohub-verify
mise exec -- node --version
$file = Join-Path $env:TEMP 'QA sample.txt'
Set-Content -LiteralPath $file -Value 'test artifact' -Encoding ascii
$expected = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash
mise exec -- leohub-digest.cmd $file             # JSON from A
mise exec -- leohub-verify.cmd $file $expected   # B runs A and prints Verified
Add-Content -LiteralPath $file -Value 'changed'
mise exec -- leohub-verify.cmd $file $expected   # mismatch; $LASTEXITCODE is 1
```

A is a JavaScript CLI. Its launcher selects mise's Node 26 even if the calling project uses another Node major. B is a PowerShell CLI that calls A and checks its JSON result. `config.toml` deploys the shared digest algorithm to `~/.config/leohub/workstation.json`.

The package declarations are in `config.digest.toml` and `config.verify.toml`. Each specifies a version, archive URL, SHA-256, executable directory, and `depends`. In mise, `depends` **orders installation**; it does not select a missing dependency. That's why `miserc.toml` selects the digest environment for both developer and QA, and adds the verify environment for QA. The `http:` prefix names mise's built-in download backend; it also supports local `file:` URLs, which this repo uses.

## Update or change roles

```powershell
mise bootstrap --update --yes                          # fetch and apply the saved role
mise -E developer bootstrap --update --save-env --yes  # switch to developer
```

For automatic updates, configure a Windows scheduled task to run `mise.exe bootstrap --update --yes` as the enrolled user, from their home directory, at logon and periodically. Reapplying restores the managed settings and installs new versions declared in Git. Switching roles changes the active tools; it does not delete previously installed versions from mise's store.

## Release an internal tool

1. Edit the sources under `packages/`. Choose a new version, and for A update `package.json` to match.
2. From the repo root, build the chosen package (Python 3 on the publisher machine only). For example, after changing A to `1.2.0`:

   ```powershell
   python scripts/build-release.py leohub-digest 1.2.0
   ```

3. Set `version` and `checksum` in the corresponding tool declaration to the new version and the hash printed by the build. Commit the source, ZIP and declaration together. Keep release filenames immutable.

For a static HTTPS host instead of Git-distributed ZIPs, upload the same archives there and change `vars.release_url` in `config.toml` to that directory's HTTPS URL. The profiles, dependencies, checksums and install commands stay the same.
