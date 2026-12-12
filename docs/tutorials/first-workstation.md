# Inscrire un premier poste Windows

Vous allez inscrire un compte Windows neuf, vérifier son profil et lancer un outil du catalogue sans modifier votre sélection personnelle. Utilisez un poste ou une machine virtuelle que vous souhaitez inscrire, avec WinGet, une connexion Internet et un accès en lecture au dépôt Git de LeoHub. L’inscription installe Claude Desktop et la commande `leohub`, puis définit les [variables du compte Windows](../reference/catalog.md#variables-du-compte-windows).

1. Ouvrez PowerShell avec votre compte habituel et installez mise :

   ```powershell
   winget install --id jdx.mise --exact
   ```

   Ouvrez une nouvelle fenêtre PowerShell et lancez `mise --version`. La version doit être **2026.12.6 ou ultérieure**.

2. Placez-vous dans votre dossier personnel et inscrivez le poste avec les outils communs :

   ```powershell
   Set-Location $HOME
   $configDir = (mise --no-config doctor --json | ConvertFrom-Json).dirs.config
   mise bootstrap --from https://github.com/leopoldhub/mise-experiments.git --from-dir (Join-Path $configDir 'leohub') --update --yes
   ```

   À la fin de l’inscription, lancez `mise config ls`. Repérez `conf.d/00-leohub-defaults.toml` dans la liste : c’est le fichier par lequel mise charge les réglages de LeoHub.

3. Consultez le profil du poste :

   ```powershell
   mise exec -- leohub list
   ```

   Sur ce compte neuf, vous devriez lire `Current profile: (none)` et voir `dev` parmi les profils disponibles. Vous avez déjà accès au catalogue.

4. Cherchez un outil facultatif, consultez ses versions et demandez-lui d’afficher la sienne :

   ```powershell
   mise search antenia:kill-port
   mise ls-remote antenia:kill-port
   mise exec antenia:kill-port@1.0.0 -- kill-port --version
   ```

   La recherche affiche l’identifiant `antenia:kill-port`. La dernière commande affiche `1.0.0`, sans arrêter de processus ni enregistrer de sélection globale. Relancez `mise exec -- leohub list` : votre profil est toujours `(none)`.

Pour conserver un outil ou rejoindre `dev`, consultez le guide [Choisir un profil et des outils](../how-to/manage-tools.md).
