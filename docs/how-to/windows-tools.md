# Work with the Windows tools

Run these commands in PowerShell on an enrolled workstation.

## Enable WSL for Docker Desktop

Select `mise use -g antenia:wsl@1.0.0` to enable the Windows platform. Approve elevation if requested. If Windows reports a pending restart, restart before continuing. Check `wsl --version`; an empty `wsl --list` is valid. LeoHub does not install or remove Linux distributions.

For Docker Desktop with the WSL 2 backend, enable hardware virtualization and check [Docker’s WSL requirements](https://docs.docker.com/desktop/features/wsl/). Use `wsl --update` if necessary, then `mise use -g antenia:docker-desktop`. Start Docker Desktop from Start and run `docker version` to check the client and server.

## Check local HTTPS in Tomcat

**Reserve `C:\SSL` for LeoHub. The first apply, or any apply without `C:\SSL\.generated`, clears that directory.** Ensure the enrolled account can write to the target Tomcat `conf/server.xml`. Join `dev` to install the prerequisites. To reapply and verify the saved Java options:

```powershell
mise exec -- leohub-https.cmd apply
[Environment]::GetEnvironmentVariable('JAVA_TOOL_OPTIONS', 'User')
```

Look for `C:\SSL\java-trust.jks`. Reopen the terminal or IDE. Start or restart one Tomcat instance and run `curl.exe -I https://localhost:8443/`. Only one server can bind 8080/8443 at a time. Tomcat 10.1 needs Java 11 or newer; select JDK 17 or 25 instead of the profile’s default Java 8. For example, check the selected JVM with `mise exec java@temurin-17 -- java -version`.

## Free a local TCP port

```powershell
mise use -g antenia:kill-port
mise exec -- kill-port --interactive
```

Press Enter at the port prompt to browse. Check the process name, PID and address before selecting a listener. Confirm to stop it. To target known ports, use `mise exec -- kill-port 3000 8080`; `--yes` skips confirmation only for explicit, noninteractive selections.

## Replace a database user’s saved HeidiSQL passwords

Close HeidiSQL so it cannot overwrite the change on exit. Substitute the database username for `someuser`:

```powershell
mise use -g antenia:replace-password-heidi
mise exec -- replace-password-heidi --user someuser --dry-run
mise exec -- replace-password-heidi --user someuser
```

Enter the new password at the hidden prompt. Review the matching sessions in the preview; confirm the second invocation to update their saved `Password` values. The command searches nested sessions under `HKCU:\Software\HeidiSQL\Servers` and matches `User` without regard to case. It does not change the account on the database server. Use `--target` for a different registry root or `--help` for automation options. Passing both `-user` and `-password` skips prompts and can expose the password in shell history or process listings.
