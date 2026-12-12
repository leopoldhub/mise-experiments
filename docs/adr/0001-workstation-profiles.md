---
status: accepted
date: 2026-12-12
---

# Assign workstation defaults through mise environments

## Context and Problem Statement

Developers, QA and product owners need different software on Windows. IT needs to change the defaults centrally, while an employee must be able to add a tool without changing roles or editing a shared file.

## Considered Options

* Adopt one global mise configuration and compose roles from named environments.
* Keep a separate config repository or Git branch for each role.
* Apply a project with `bootstrap --from` and leave tool selection scoped to that project.

## Decision Outcome

Adopt the central configuration with `--adopt` and save the selected environment with `--save-env`. A single checkout lets roles share declarations; global configuration makes the selected tools available outside the bootstrap project. `--adopt` chooses where the configuration lives; `-E` chooses the role.

The [environment sets](../../miserc.toml) give developers the digest environment and QA both digest and verify. PO loads only the shared configuration. The [global config](../../config.toml) directs new optional global tool selections to the untracked `config.local.toml`; the saved role lives in `miserc.local.toml`. Projects can commit their own `[tools]` requirements. Roles set defaults and do not restrict access to the catalog.

### Consequences

* A PO can add a QA tool without acquiring the QA profile. Personal additions survive central updates without dirtying the tracked configuration.
* Adoption needs a fresh config directory or an existing checkout of the same origin. On a workstation with personal mise configuration, the experiment can use a separate `MISE_CONFIG_DIR`. The install store is shared, but the two global configurations are not merged.
* Removing a role selection deactivates tools; it does not by itself uninstall their stored versions.
