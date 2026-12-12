function PLUGIN:BackendInstall(ctx)
    local tool = require("catalog")[ctx.tool]
    if not tool then error("Unknown LeoHub tool: " .. ctx.tool) end
    for _, release in ipairs(tool.releases) do
        if release.version == ctx.version then
            if release.winget then
                require("winget").run("Install", ctx.install_path, release.winget, release.version)
                return {}
            end
            local name = "leohub-" .. ctx.tool .. "-" .. release.version .. ".zip"
            local archive = require("file").join_path(RUNTIME.pluginDirPath, "artifacts", "releases", name)
            require("checksum").verify(archive, "sha256:" .. release.sha256)
            require("archiver").decompress(archive, ctx.install_path, { strip_components = 0 })
            if release.apply then
                if RUNTIME.osType ~= "windows" then error("Configuration packages require Windows") end
                -- Use the freshly extracted launcher, not whichever version is active on PATH.
                local bin = require("file").join_path(ctx.install_path, "bin")
                local launcher = "leohub-" .. ctx.tool .. ".cmd"
                require("cmd").exec('".\\' .. launcher .. '" apply', { cwd = bin })
            end
            return {}
        end
    end
    error("No LeoHub release for " .. ctx.tool .. "@" .. ctx.version)
end
