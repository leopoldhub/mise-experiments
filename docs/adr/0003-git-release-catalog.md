---
status: accepted
date: 2026-12-12
---

# Distribute immutable company releases in the configuration repository

## Context and Problem Statement

The company can provide authenticated Git and static HTTPS, but cannot publish its packages to public registries or assume an internal package service. Projects need to install an exact release even after a newer one ships.

## Considered Options

* Commit sources, a generated catalog and immutable release artifacts in separate directories of one repository.
* Keep declarations in Git but require a static HTTPS host for all artifacts.
* Keep only the newest artifact or install directly from the latest source checkout.

## Decision Outcome

Keep authoring files under [packages/](../../packages/) and installable ZIPs under [artifacts/releases/](../../artifacts/releases/). The [publisher](../../scripts/build-release.py) generates the [catalog](../../artifacts/catalog.json) from package manifests and records a SHA-256 for each archive release. The backend verifies the archive before extraction. A source change reaches workstations by publishing a new version, not by replacing a ZIP under an existing version. Commit the source, artifact and catalog change together.

Git alone can deliver these internal packages; SDKs and vendor installers retain their own sources. Serving the same artifacts over HTTPS would require a separate host. Keep previously published archives and cataloged versions so older project pins remain installable. WinGet recipes are the [documented exception](0007-winget-desktop-apps.md): their installers are not stored in Git.

The [1.0.0 catalog reset](../how-to/catalog-reset.md) is a one-time exception to version retention. Subsequent publications still use this policy.

### Consequences

* A catalog release and a profile rollout can happen separately. A checksum mismatch fails installation rather than executing changed contents under the old version.
* Retaining ZIPs grows the repository. Pruning local mise installs can reclaim workstation space without withdrawing a release from other users.
* The hash checks content against the trusted checkout. It is not an independent publisher signature.
