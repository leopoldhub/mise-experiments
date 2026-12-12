# LeoHub Windows workstation example

Mise manages the Node SDK. Scoop distributes two internal commands: `leohub-verify` (B, PowerShell) depends on `leohub-digest` (A, JavaScript). Their manifests are in `bucket/` and use checksum-verified files from a pinned Git commit. Neither manifest installs Node.

| Role (`mise -E …`) | Installed by the example |
| --- | --- |
| `po` | Shared digest settings only |
| `developer` | Settings, mise-managed Node 26, and package A |
| `qa` | Everything above plus package B |

`mise.developer.toml` and `mise.qa.toml` declare `node = "26"` under `[tools]`. A's `package.json` declares `engines.node = "26.x"`. Its launcher runs `mise exec node@26 -- node …`, so A works from a regular PowerShell session, even inside a project that selects another Node major. Using `--from` installs the SDK without making this repo the user's global mise configuration. No npm registry is needed.

## Enroll a new Windows user

Start with WinGet and current mise (`winget install --id jdx.mise --exact`), then open a regular, non-administrator PowerShell session. [Mise can install missing Git before cloning](https://mise.jdx.dev/bootstrap/from-repository.html) through the available host package manager. If Git was just installed and is not visible yet, reopen PowerShell and repeat the command.

For **developer or QA**, run the enrollment task once:

```powershell
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser  # if scripts aren't already enabled
mise -E enroll bootstrap --from https://github.com/leopoldhub/mise-experiments.git --only task --yes
```

This task runs the official user-scope Scoop installer if needed and registers this repository as `company`. Mise's [Scoop package support](https://mise.jdx.dev/bootstrap/packages/scoop.html) requires Scoop on `PATH`; a `scoop:` declaration cannot install Scoop itself. Open a new PowerShell window after enrollment so it sees Scoop's shims. **PO** users can skip enrollment and run the next command with `-E po`.

```powershell
mise -E qa bootstrap --from https://github.com/leopoldhub/mise-experiments.git --update --yes
```

Use `-E developer` instead of `-E qa` for the developer role. On an already enrolled workstation with the `company` bucket, just run the role command.

## Optional: publish the apps to an internal static server

From the repository root on a build machine with Python 3.10+:

```powershell
python scripts/build-release.py https://downloads.company.example/leohub
```

Upload the **two app ZIPs** from `dist/` under that URL, preserving their directory structure, then commit the generated manifests. For an app release, bump its manifest version and mise package pin (and `package.json` for A) before rebuilding. Keep released URLs immutable. Node is fetched separately by mise; for restricted networks configure mise's Node mirror (`MISE_NODE_MIRROR_URL`) and provision approved sources for Git and Scoop as well.

### Try the dependency chain

In the QA user's PowerShell session:

```powershell
$file = Join-Path $env:TEMP 'QA sample.txt'
Set-Content -LiteralPath $file -Value 'test artifact' -Encoding ascii
$expected = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash
mise exec node@26 -- node --version # v26.x
leohub-digest $file                 # JSON: algorithm and digest
leohub-verify $file $expected       # Verified ... (sha256)
Add-Content -LiteralPath $file -Value 'changed'
leohub-verify $file $expected       # mismatch; $LASTEXITCODE is 1
```

### Pick up central changes

In Task Scheduler create a task for the enrolled user, running at logon and periodically while logged in. Use the absolute path to `mise.exe` as the program, and the following arguments (replace the role and URL):

```text
-E qa bootstrap --from https://github.com/leopoldhub/mise-experiments.git --update --yes
```

The account needs noninteractive Git and download access. Use the user's credentials, not `SYSTEM`, because both the Scoop installation and settings belong to that user. The next successful run picks up new pins and reapplies the managed settings, including local edits. To see configuration updates without a package release, change `algorithm` from `sha256` to `sha512`, commit, and reapply; compare against `Get-FileHash -Algorithm SHA512`. Removing a package from a role does not uninstall an existing copy; use an explicit `state = "absent"` declaration if a role transition requires removal.
