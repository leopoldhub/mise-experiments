function PLUGIN:BackendUninstall(ctx)
    local file = require("file")
    -- Use the installed receipt even if this release is no longer in the catalog.
    if file.exists(file.join_path(ctx.install_path, "winget.json")) then
        require("winget").run("Uninstall", ctx.install_path)
    end
end
