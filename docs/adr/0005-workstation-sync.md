---
status: accepted
date: 2026-12-12
---

# Schedule per-user updates of mise, the checkout and selected tools

## Context and Problem Statement

A commit in the central repository does not update an idle Windows laptop. Even after `bootstrap --update` fetched a newer catalog, an installed UUID tool still satisfied the user's `latest` request and stayed on its old release. Updating mise itself also depends on how the executable was installed.

## Considered Options

* Run a scheduled sync in the enrolled Windows user's session.
* Rely on a one-time bootstrap or ask each employee to run individual upgrades.
* Use mise bootstrap pull mode, which has no native Windows service.

## Decision Outcome

Use Windows Task Scheduler to run the [sync entry point](../../scripts/sync-workstation.cmd) periodically as the enrolled user. The [sync script](../../scripts/sync-workstation.ps1) selects its own checkout as `MISE_CONFIG_DIR`, updates the active mise executable, then starts a fresh `mise bootstrap --update --yes` process. Use WinGet to update a standard WinGet installation. Use `mise self-update --no-plugins --minimum-release-age 0s` with unattended confirmation for a standalone release. Do not force a self-update over a packager-disabled binary.

Bootstrap fast-forwards the checkout, applies managed files and installs missing tools. The [post-tools hook](../../config.toml) runs `mise upgrade --global --yes` so floating global requests, including personal additions, advance within their declared ranges. It then reconciles selected Windows apps and configuration packages. Do not use `--bump`: an exact CLI pin remains exact, and a Node 26 request stays on 26.x.

### Consequences

* An enrolled user receives central changes on the next successful sync. Enrollment and scheduled-task registration are separate; an offline or signed-out workstation does not receive an immediate push.
* The task needs the user's PATH and noninteractive Git credentials. An updater failure stops the job; a later run can retry. WinGet installations follow WinGet's release timing, which can lag upstream.
* Global sync does not rewrite project pins or upgrade every inactive version in the shared store. `mise ls --current` distinguishes active selections from older installs.
