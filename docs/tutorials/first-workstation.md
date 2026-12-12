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

3. Fermer le terminal, puis en ouvrir un nouveau depuis le menu Démarrer. Lister les profils :

   ```bat
   leohub list
   ```

   Exemple de sortie :

   ```text
   Current profile: (none)
   Available profiles: dev
   ```

4. Sélectionner un profil avec `leohub join` suivi du nom affiché dans `Available profiles`. Exemple avec `dev` :

   ```bat
   leohub join dev
   ```

   Résultat pour cet exemple : `Current profile: dev`.

5. Installer et utiliser un paquet du catalogue.

   `mise use -g` installe le paquet pour le compte Windows. Exemple avec `antenia:kill-port` :

   ```bat
   mise use -g antenia:kill-port
   kill-port
   ```

   Appuyer sur Entrée pour afficher les ports TCP en écoute. Sélectionner un processus avec Espace, valider avec Entrée, puis confirmer son arrêt.

6. Vérifier les paquets installés :

   ```bat
   mise ls
   ```

   La ligne `antenia:kill-port` indique la version `1.0.0`.
