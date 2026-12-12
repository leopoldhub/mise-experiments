# LeoHub architecture decisions

These [MADR](https://adr.github.io/madr/) records document the architecture accepted for the Windows workstation prototype. The sample profiles, packages, version pins and configuration values illustrate how the design works. The production rollout will define its own target users, software catalog and workstation settings.

For enrollment, commands and release instructions, see the [workstation guide](../../README.md).

| ADR | Decision |
| --- | --- |
| [0001](0001-workstation-profiles.md) | Assign workstation defaults through mise environments; keep personal selections local. |
| [0002](0002-company-tool-backend.md) | Expose internal tools through the native `leohub:` mise backend. |
| [0003](0003-git-release-catalog.md) | Distribute a catalog and immutable release artifacts in the configuration repository. |
| [0004](0004-package-manifests.md) | Separate LeoHub packaging metadata from runtime metadata and generate Windows launchers. |
| [0005](0005-workstation-sync.md) | Schedule per-user updates of mise, the checkout and selected tools. |
| [0006](0006-configuration-package-lifecycle.md) | Apply configuration packages on installation and optionally at every sync. |
| [0007](0007-winget-desktop-apps.md) | Manage selected WinGet apps without downgrades or automatic removal. |
