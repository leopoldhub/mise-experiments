# Windows catalog and workstation defaults

The [published catalog](../../artifacts/catalog.json) records the available versions. At the reset baseline each `antenia:` package has one LeoHub release: **`1.0.0`**. The Windows application version can differ from its recipe version.

| Package ID | Selection | Command, vendor ID or effect |
| --- | --- | --- |
| `antenia:claude-desktop` | Common | Microsoft Store `9P6K58THS811`, user scope |
| `antenia:leohub` | Common | `leohub list`, `leohub join PROFILE`, `leohub leave` |
| `antenia:git` | dev | `Git.Git`, auto scope |
| `antenia:heidisql` | dev | `HeidiSQL.HeidiSQL`, auto scope |
| `antenia:https` | dev | `leohub-https.cmd apply`; developer CA, trust stores and Tomcat connectors |
| `antenia:jetbrains-toolbox` | dev | `JetBrains.Toolbox`, user scope |
| `antenia:notepad-plus-plus` | dev | `Notepad++.Notepad++`, machine scope |
| `antenia:tortoisesvn` | dev | `TortoiseSVN.TortoiseSVN`, machine scope, vendor build `1.14.9.29743` |
| `antenia:winscp` | dev | `WinSCP.WinSCP`, auto scope |
| `antenia:bruno` | Optional | `Bruno.Bruno`, auto scope |
| `antenia:docker-desktop` | Optional | `Docker.DockerDesktop`, machine scope |
| `antenia:kill-port` | Optional | `kill-port [ports...]`, `--interactive`, `--yes`, `--version` |
| `antenia:replace-password-heidi` | Optional | `replace-password-heidi`, with `--dry-run`, `--user`, `--target` and legacy single-dash options |
| `antenia:sharex` | Optional | `ShareX.ShareX`, auto scope |
| `antenia:wsl` | Optional | `leohub-wsl.cmd apply`; enables WSL without installing a distribution |

[Common defaults](../../common.toml) apply to Windows enrollment with or without a profile. The [dev profile](../../profiles/dev.toml) also requests Temurin JDK 8, 17 and 25, Node 26, Maven 3.10, Tomcat 9 and 10.1, mkcert and Claude Code. `leohub list` reads profile names from the enrolled checkout; only one profile can be active. A retired profile falls back to common defaults at sync.

All listed WinGet recipes except TortoiseSVN follow the latest applicable vendor release. TortoiseSVN requests all MSI features, including `svn.exe`, on install and upgrade. An equal or newer installation is left in place; use the installer’s Modify option if that installation lacks the CLI. Machine scope can require elevation. Auto scope checks user then machine scope, requests user scope for a fresh install and verifies the resulting registration.

## Windows account settings

Enrollment and sync set `FOXNET_DIR`, `GED_DIR`, `NOVANET_DIR`, `OWLNET_DIR` and `PORTAIL_APP_FOLDER` to `C:\tools\applications` for the enrolled user. The declarations live in [user-environment.json](../../user-environment.json). Existing applications may need a restart to see them.

`antenia:https` runs with Python 3.14, Temurin 17 and mkcert. The initial apply clears the dedicated `C:\SSL` directory when its `.generated` marker is absent. The package restricts access to the account, SYSTEM and local Administrators. Subsequent runs reuse the local CA and leaf key; the leaf certificate covers `localhost`, `127.0.0.1` and `::1` and renews within 30 days of expiry. An invalid or missing CA in a marked directory causes an error rather than silent CA replacement.

Only the public root goes into `CurrentUser\Root`. The application store password lives in `anteniacert.pass`; `java-trust.jks` combines the Temurin 17 `cacerts` with the development CA and uses the public truststore password `changeit`. The package merges the three JSSE truststore properties into the user’s `JAVA_TOOL_OPTIONS`. It manages HTTP/HTTPS connectors on 8080/8443 in mise-managed Tomcats and Tomcats directly under `C:\tools`, preserving unrelated connectors such as AJP.
