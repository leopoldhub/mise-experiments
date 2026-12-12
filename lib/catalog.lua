local file = require("file")
local path = file.join_path(RUNTIME.pluginDirPath, "artifacts", "catalog.json")
return require("json").decode(file.read(path))
