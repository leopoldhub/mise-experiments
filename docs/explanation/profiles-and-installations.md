# Why leaving a profile can leave an application installed

A profile answers a question about a workstation: which tools should be available to someone doing this job? It can answer that question without knowing who installed an application or whether a particular project still needs it. Those distinctions matter when a developer changes roles.

Consider HeidiSQL. Joining `dev` selects an Antenia recipe for it. If the user already has a suitable installation, the recipe can manage that installation through WinGet. Another project might also request HeidiSQL. Treating the profile as the owner would mean that leaving `dev` could remove an application the user installed years ago. LeoHub therefore withdraws the profile’s request and leaves the Windows application alone.

Personal choices survive for a related reason. Enrollment writes a small managed fragment under `conf.d/`, which includes common defaults and the selected profile. Mise reads the user’s `config.toml` and `config.local.toml` later. Switching profiles replaces the managed selection without asking Git to merge anyone’s personal settings. A project can still commit an exact package version so teammates share a tool without needing the same workstation profile.

A LeoHub release number identifies what the recipe or archive delivers. For kill-port it identifies a particular ZIP that mise verifies and extracts. For TortoiseSVN it identifies instructions for obtaining a Windows installer: mise can report `1.0.0` while Windows reports `1.14.9`. Keeping those numbers separate lets the company change installation policy independently of vendor releases.

Git gives each enrolled workstation the same catalog, backend and package checksums. A sync pulls changes and reapplies selected configuration; the remote server doesn’t push work onto idle machines. An installed tool at an existing version may stay cached even when the checkout changes. This is why the publisher normally requires a new version for changed bytes, and why the [one-time catalog reset](../how-to/catalog-reset.md) needs special handling.

For the design alternatives and trade-offs, see the [architecture decision records](../adr/README.md).
