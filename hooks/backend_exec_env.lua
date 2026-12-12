function PLUGIN:BackendExecEnv(ctx)
    local bin = require("file").join_path(ctx.install_path, "bin")
    return { env_vars = { { key = "PATH", value = bin } } }
end
