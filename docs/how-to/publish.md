# Build and publish an Antenia package

Use a contributor clone with mise installed and access to the build dependencies. From the repository root:

```sh
mise trust
mise install
mise run build
```

Look in `dist/` for the local catalog, release ZIPs and `leohub-static.tar.gz`. Building does not enroll the machine. To rebuild just one package while editing it, run `mise run build packages/leohub-kill-port`.

## Publish a change

1. Edit the appropriate `packages/leohub-<name>/package.toml` and sources. For a new tool, create a directory following the [manifest reference](../reference/packages.md). For an existing release, choose a **new recipe version**. Keep vendor versions in `winget_version`. Commit `package-lock.json` when changing Node dependencies.
2. Build the package locally. For an archive package, inspect the ZIP in `dist/releases/` and exercise its Windows entry point. For a WinGet recipe, check its exact ID, source, scope and vendor version policy in `dist/catalog.json`.
3. Run the publisher with the directory you just verified. For example:

   ```sh
   mise exec -- python scripts/build-release.py packages/leohub-kill-port
   ```

4. Review the diff and commit the source, `artifacts/catalog.json` and any generated release ZIP together. Keep existing releases available for pinned projects. The `1.0.0` catalog reset was a one-time replacement; the publisher still rejects changed bytes under an existing version.
5. Push the commit. Users can sync and find the tool with `mise search antenia:`. To roll it out as a default, change the relevant profile; a catalog addition alone is optional.

## Prepare a workstation snapshot for static hosting

Run `mise run build` after publishing and inspect `tar -tzf dist/leohub-static.tar.gz`. Extract the archive at the document root to preserve its paths. It includes the published catalog and matching release bytes, plus local versions not yet published. A local rebuild of an existing version does not replace its published ZIP in the snapshot. See the [archive layout](../reference/packages.md#outputs). Serving those files over HTTP alone does not change the Git-based enrollment or update commands.
