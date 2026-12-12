local M = {}

function M.run(action, path, release)
    if RUNTIME.osType ~= "windows" then error("WinGet packages require Windows") end
    local command = "$ErrorActionPreference = 'Stop'; & ./scripts/winget-app.ps1 " .. action .. " -InstallPath $env:LEOHUB_INSTALL"
    local env = { LEOHUB_INSTALL = path }
    if release then
        command = command .. " -Id $env:LEOHUB_ID -Version $env:LEOHUB_VERSION -OptionsJson $env:LEOHUB_OPTIONS"
        env.LEOHUB_ID = release.winget
        env.LEOHUB_VERSION = release.winget_version or release.version
        env.LEOHUB_OPTIONS = require("json").encode(release.winget_options or {})
    elseif action == "Uninstall" then
        -- Scope physical removal to one WinGet ID, never all hooks in a prune.
        command = command .. " -RemoveAppId $env:LEOHUB_WINGET_REMOVE"
    end
    require("cmd").exec(command, {
        cwd = RUNTIME.pluginDirPath,
        shell = { "powershell.exe", "-NoProfile", "-NonInteractive", "-Command" },
        env = env,
    })
end

return M
