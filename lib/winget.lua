local M = {}

function M.install(path, release)
    if RUNTIME.osType ~= "windows" then error("WinGet packages require Windows") end
    local command = "$ErrorActionPreference = 'Stop'; & ./scripts/winget-app.ps1 -InstallPath $env:LEOHUB_INSTALL -Id $env:LEOHUB_ID -Version $env:LEOHUB_VERSION -Source $env:LEOHUB_SOURCE -Scope $env:LEOHUB_SCOPE -OptionsJson $env:LEOHUB_OPTIONS"
    local env = {
        LEOHUB_INSTALL = path,
        LEOHUB_ID = release.winget,
        LEOHUB_VERSION = release.winget_version or release.version,
        LEOHUB_SOURCE = release.winget_source or "winget",
        LEOHUB_SCOPE = release.winget_scope or "user",
        LEOHUB_OPTIONS = require("json").encode(release.winget_options or {}),
    }
    require("cmd").exec(command, {
        cwd = RUNTIME.pluginDirPath,
        shell = { "powershell.exe", "-NoProfile", "-NonInteractive", "-Command" },
        env = env,
    })
end

return M
