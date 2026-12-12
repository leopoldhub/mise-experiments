# Inscrire un poste Windows

**Prérequis :** PowerShell, WinGet, connexion Internet et accès en lecture au dépôt Git de LeoHub.

1. Installer mise depuis PowerShell :

   ```powershell
   winget install --id jdx.mise --exact
   ```

   Dans une nouvelle fenêtre PowerShell, vérifier la version avec `mise --version`. Minimum : `2026.12.6`.

2. Inscrire le poste sans profil :

   ```powershell
   mise -C $HOME bootstrap --from https://github.com/leopoldhub/mise-experiments.git --from-dir (Join-Path (mise --no-config doctor --json | ConvertFrom-Json).dirs.config 'leohub') --update --yes
   ```

   L’inscription installe Claude Desktop et la commande `leohub`, puis définit les [variables du compte Windows](../reference/catalog.md#variables-du-compte-windows).

3. Activer les shims dans PowerShell et vérifier la commande `leohub` :

   ```powershell
   mise activate pwsh --shims | Out-String | Invoke-Expression
   (Get-Command leohub).Source
   leohub list
   ```

   Le chemin affiché doit se trouver dans le répertoire indiqué par `(mise --no-config doctor --json | ConvertFrom-Json).dirs.shims`. Si le shim manque, lancer `mise reshim` et vérifier à nouveau. Sans profil sélectionné, `leohub list` affiche `Current profile: (none)`.

   Pour les prochaines sessions, ajouter la ligne `mise activate pwsh --shims | Out-String | Invoke-Expression` une fois au profil PowerShell (`$PROFILE`).

4. Tester un outil du catalogue sans le sélectionner pour le compte :

   ```powershell
   mise search antenia:kill-port
   mise ls-remote antenia:kill-port
   mise exec antenia:kill-port@1.0.0 -- kill-port --version
   ```

   Résultat de la dernière commande : `1.0.0`. Aucun processus n’est arrêté.
