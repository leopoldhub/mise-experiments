---
status: accepted
date: 2026-12-12
---

# Layer workstation defaults into the main mise configuration

## Context and Problem Statement

How can a Windows workstation receive a centrally maintained set of default tools and settings while letting its user add an optional tool? The profile mechanism must work regardless of how the company eventually groups its users.

## Considered Options

* Install company defaults as an early fragment in the existing global configuration.
* Adopt the entire company repository as the global configuration.
* Keep a separate config repository or Git branch for each role.
* Apply a project with `bootstrap --from` and leave tool selection scoped to that project.

## Decision Outcome

Install LeoHub as a defaults layer in the user’s main global mise configuration. `mise bootstrap --from` fetches the [bootstrap project](../../mise.toml) into its own checkout. Mise renders the [defaults template](../../defaults.toml.tera) into `conf.d/00-leohub-defaults.toml`, which includes the [profile](../../profiles/) selected with `-E`. Mise reads the user's `config.toml` and `config.local.toml` later, so their declarations take precedence. `--adopt` cannot layer defaults over an unrelated checkout and is not the enrollment entry point.

Keep the selected profile in the managed fragment rather than changing the user's `miserc.local.toml`. Leave the global tool write target to mise and the user: new optional selections default to `config.toml`. Projects can commit their own `[tools]` requirements. Profiles set defaults and do not restrict access to the catalog.

### Consequences

* Users can add tools from outside their assigned profile without switching profiles. Personal additions survive central updates without dirtying the tracked configuration.
* A personal configuration or Git checkout stays in place. Enrollment requires no manual backup, migration or alternate `MISE_CONFIG_DIR`. An isolated config directory is an option for testing.
* Removing a role selection deactivates tools; it does not by itself uninstall their stored versions.
