# Inscrire un poste Windows

**Prérequis :** PowerShell, WinGet, connexion Internet et accès en lecture au dépôt Git de LeoHub.

1. Installer mise depuis PowerShell :

   ```powershell
   winget install --id jdx.mise --exact
   ```

   Dans une nouvelle fenêtre PowerShell, vérifier la version avec `mise --version`. Minimum : `2026.12.6`.

2. Inscrire le poste sans profil :

   ```powershell
   Set-Location $HOME
   $configDir = (mise --no-config doctor --json | ConvertFrom-Json).dirs.config
   mise bootstrap --from https://github.com/leopoldhub/mise-experiments.git --from-dir (Join-Path $configDir 'leohub') --update --yes
   ```

   L’inscription installe Claude Desktop et la commande `leohub`, puis définit les [variables du compte Windows](../reference/catalog.md#variables-du-compte-windows).

3. Vérifier l’inscription :

   ```powershell
   mise config ls
   mise exec -- leohub list
   ```

   La liste des configurations contient `conf.d/00-leohub-defaults.toml`. La commande `leohub list` affiche `Current profile: (none)` et propose le profil `dev`.

4. Tester un outil du catalogue sans le sélectionner pour le compte :

   ```powershell
   mise search antenia:kill-port
   mise ls-remote antenia:kill-port
   mise exec antenia:kill-port@1.0.0 -- kill-port --version
   ```

   Résultat de la dernière commande : `1.0.0`. Aucun processus n’est arrêté.
