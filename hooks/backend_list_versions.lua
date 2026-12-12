function PLUGIN:BackendListVersions(ctx)
    local tool = require("catalog")[ctx.tool]
    if not tool then error("Unknown LeoHub tool: " .. ctx.tool) end
    local versions = {}
    for _, release in ipairs(tool.releases) do
        table.insert(versions, release.version)
    end
    return { versions = versions }
end
