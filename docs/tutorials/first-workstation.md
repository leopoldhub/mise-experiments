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

3. Fermer le terminal et en ouvrir un nouveau depuis le menu Démarrer. L’inscription ajoute le répertoire des shims au `Path` du compte Windows. Vérifier depuis CMD ou PowerShell :

   ```bat
   where.exe leohub
   leohub list
   ```

   Le premier chemin doit correspondre au répertoire `dirs.shims` de `mise doctor --json`. Si le shim manque dans ce répertoire, lancer `mise reshim`. Sans profil sélectionné, `leohub list` affiche `Current profile: (none)`.

4. Tester un outil du catalogue sans le sélectionner pour le compte :

   ```powershell
   mise search antenia:kill-port
   mise ls-remote antenia:kill-port
   mise exec antenia:kill-port@1.0.0 -- kill-port --version
   ```

   Résultat de la dernière commande : `1.0.0`. Aucun processus n’est arrêté.
