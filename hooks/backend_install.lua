function PLUGIN:BackendInstall(ctx)
    local tool = require("catalog")[ctx.tool]
    if not tool then error("Unknown LeoHub tool: " .. ctx.tool) end
    for _, release in ipairs(tool.releases) do
        if release.version == ctx.version then
            local name = "leohub-" .. ctx.tool .. "-" .. release.version .. ".zip"
            local archive = require("file").join_path(RUNTIME.pluginDirPath, "artifacts", "releases", name)
            require("checksum").verify(archive, "sha256:" .. release.sha256)
            require("archiver").decompress(archive, ctx.install_path, { strip_components = 0 })
            return {}
        end
    end
    error("No LeoHub release for " .. ctx.tool .. "@" .. ctx.version)
end
