# Inscrire un poste Windows

**Prérequis :** PowerShell ou invite de commandes (`cmd.exe`), WinGet, connexion Internet et accès en lecture au dépôt Git de LeoHub.

1. Installer mise :

   ```powershell
   winget install --id jdx.mise --exact
   ```

   Dans un nouveau terminal, vérifier la version avec `mise --version`. Minimum : `2026.12.6`.

2. Inscrire le poste sans profil. **PowerShell :**

   ```powershell
   mise -C $HOME bootstrap --from https://github.com/leopoldhub/mise-experiments.git --from-dir (Join-Path (mise --no-config doctor --json | ConvertFrom-Json).dirs.config 'leohub') --update --yes
   ```

   **Invite de commandes (`cmd.exe`), avec le répertoire de configuration par défaut :**

   ```bat
   mise -C "%USERPROFILE%" bootstrap --from https://github.com/leopoldhub/mise-experiments.git --from-dir "%USERPROFILE%\.config\mise\leohub" --update --yes
   ```

   En cas de configuration personnalisée, remplacer `%USERPROFILE%\.config\mise` par le chemin `dirs.config` de `mise --no-config doctor --json`.

   L’inscription installe Claude Desktop et la commande `leohub`, puis définit les [variables du compte Windows](../reference/catalog.md#variables-du-compte-windows).

3. Activer les shims et vérifier la commande `leohub`. **PowerShell :**

   ```powershell
   mise activate pwsh --shims | Out-String | Invoke-Expression
   (Get-Command leohub).Source
   leohub list
   ```

   Le chemin affiché doit se trouver dans le répertoire indiqué par `(mise --no-config doctor --json | ConvertFrom-Json).dirs.shims`. Si le shim manque, lancer `mise reshim` et vérifier à nouveau. Sans profil sélectionné, `leohub list` affiche `Current profile: (none)`.

   Pour les prochaines sessions, ajouter la ligne `mise activate pwsh --shims | Out-String | Invoke-Expression` une fois au profil PowerShell (`$PROFILE`).

   **Invite de commandes (`cmd.exe`) :**

   ```bat
   set "PATH=%LOCALAPPDATA%\mise\shims;%PATH%"
   where leohub
   leohub list
   ```

   Le premier résultat de `where leohub` doit se trouver dans `dirs.shims` (`mise doctor --json`). Si ce chemin est personnalisé, l’utiliser à la place de `%LOCALAPPDATA%\mise\shims`. Si le shim manque, lancer `mise reshim`. Pour les prochains terminaux, ajouter le répertoire des shims à la variable utilisateur `Path` dans les paramètres Windows.

4. Tester un outil du catalogue sans le sélectionner pour le compte :

   ```powershell
   mise search antenia:kill-port
   mise ls-remote antenia:kill-port
   mise exec antenia:kill-port@1.0.0 -- kill-port --version
   ```

   Résultat de la dernière commande : `1.0.0`. Aucun processus n’est arrêté.
