local M = {}

function M.run(action, path, id, version)
    if RUNTIME.osType ~= "windows" then error("WinGet packages require Windows") end
    local command = "$ErrorActionPreference = 'Stop'; & ./scripts/winget-app.ps1 " .. action .. " -InstallPath $env:LEOHUB_INSTALL"
    if id then command = command .. " -Id $env:LEOHUB_ID -Version $env:LEOHUB_VERSION" end
    require("cmd").exec(command, {
        cwd = RUNTIME.pluginDirPath,
        shell = { "powershell.exe", "-NoProfile", "-NonInteractive", "-Command" },
        env = { LEOHUB_INSTALL = path, LEOHUB_ID = id or "", LEOHUB_VERSION = version or "" },
    })
end

return M
