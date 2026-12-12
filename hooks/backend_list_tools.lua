function PLUGIN:BackendListTools(ctx)
    local tools = {}
    for name, tool in pairs(require("catalog")) do
        table.insert(tools, { name = name, description = tool.description })
    end
    table.sort(tools, function(a, b) return a.name < b.name end)
    return { tools = tools }
end
