# LeoHub Windows workstation example

This Git repo is both a mise bootstrap project and a Scoop bucket named `company`. All three package declarations are in `bucket/`. For the public experiment, Scoop downloads the scripts from a pinned commit in this repo and the runtime ZIP from nodejs.org. No release build or upload is required. The example targets **x64 Windows, per user**.

| Role (`mise -E …`) | Installed by the example |
| --- | --- |
| `po` | Shared digest settings only |
| `developer` | Settings, package A (`leohub-digest`), and its Node 26 runtime |
| `qa` | Everything above plus package B (`leohub-verify`) |

`mise.toml` selects packages by role and copies `workstation.json` to `~/.config/leohub/`. Package A reads that file to choose its digest algorithm. Package B is a PowerShell command that invokes A, parses its JSON result, and exits nonzero if verification fails.

```text
leohub-verify (B, PowerShell) → leohub-digest (A, JavaScript) → leohub-node26 (Node 26.8.2)
```

Scoop's `depends` fields install that chain even if you request B alone. A's `package.json` declares `engines.node = "26.x"`; its Windows launcher invokes the `leohub-node26` shim explicitly. The runtime package exposes no `node` or `npm` shim, so another project can use a different Node major. The mise profile pins all three versions because Scoop dependencies identify apps, not version ranges. No `npm install` runs on workstations.

## Optional: publish to an internal static server

1. On a build machine with Python 3.10+, obtain the approved `node-v26.8.2-win-x64.zip` from your internal mirror or the [official Node distribution](https://nodejs.org/dist/v26.8.2/). Use the original ZIP; the build checks its SHA-256 against the [upstream checksum](https://nodejs.org/dist/v26.8.2/SHASUMS256.txt) recorded in `bucket/leohub-node26.json`.
2. From the repository root, run the following, substituting your static server's base URL and the ZIP's local path:

   ```powershell
   python scripts/build-release.py https://downloads.company.example/leohub C:\staging\node-v26.8.2-win-x64.zip
   ```

3. Upload the **contents** of `dist/` under that URL, preserving directories. The build stages the Node ZIP, creates reproducible ZIPs for A and B, and fills in the manifests' URLs and hashes.
4. Commit the sources, bucket manifests, and `mise.toml` to the default branch of your private Git repo **after** the files are available. For a new release, bump the changed app's manifest version and matching mise pin (and `package.json` for A), then rebuild. Keep released URLs immutable.

## Enroll a Windows user

Prerequisites: Git, Scoop, and a mise release with `bootstrap packages` and Scoop support on `PATH`. Use a normal user PowerShell session with read access to Git and the HTTPS host. The bucket name **must be `company`** because dependencies use that qualifier. If workstations have no public internet access, provision Scoop and mirror its own update source and enabled buckets internally too: `scoop update` refreshes more than the company bucket.

```powershell
$repo = 'https://github.com/leopoldhub/mise-experiments.git'
scoop bucket add company $repo                 # once per user
mise -E qa bootstrap --from $repo --update --yes
```

### Try the dependency chain

In the QA user's PowerShell session:

```powershell
$file = Join-Path $env:TEMP 'QA sample.txt'
Set-Content -LiteralPath $file -Value 'test artifact' -Encoding ascii
$expected = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash
leohub-node26 --version             # v26.8.2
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
