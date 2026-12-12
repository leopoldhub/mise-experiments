# Utiliser les outils Windows

Exécutez ces commandes dans PowerShell sur un poste inscrit.

## Activer WSL pour Docker Desktop

Lancez `mise use -g antenia:wsl@1.0.0` pour activer WSL. Acceptez la demande de droits administrateur si Windows la présente. Si Windows demande un redémarrage, redémarrez avant de poursuivre. Vérifiez la version avec `wsl --version`. La liste `wsl --list` peut être vide : LeoHub n’installe ni ne supprime de distribution Linux.

Pour Docker Desktop avec WSL 2, activez la virtualisation matérielle et vérifiez les [prérequis WSL de Docker](https://docs.docker.com/desktop/features/wsl/). Si nécessaire, lancez `wsl --update`. Installez ensuite Docker avec `mise use -g antenia:docker-desktop`, ouvrez Docker Desktop depuis le menu Démarrer, puis lancez `docker version` pour vérifier que le client communique avec le serveur.

## Vérifier HTTPS dans Tomcat

**Réservez `C:\SSL` à LeoHub. Si `C:\SSL\.generated` est absent, l’application de la configuration vide ce répertoire.** Le compte inscrit doit pouvoir modifier les fichiers `conf/server.xml` des instances Tomcat concernées. Rejoignez `dev` pour installer les prérequis. Pour réappliquer la configuration et consulter les options Java enregistrées :

```powershell
mise exec -- leohub-https.cmd apply
[Environment]::GetEnvironmentVariable('JAVA_TOOL_OPTIONS', 'User')
```

Repérez `C:\SSL\java-trust.jks`. Rouvrez votre terminal ou votre environnement de développement. Démarrez ou redémarrez une instance Tomcat, puis lancez `curl.exe -I https://localhost:8443/`. Une seule instance à la fois peut écouter sur les ports 8080 et 8443. Tomcat 10.1 exige Java 11 ou ultérieur : utilisez le JDK 17 ou 25 plutôt que Java 8, version par défaut du profil. Par exemple, `mise exec java@temurin-17 -- java -version` permet de vérifier la JVM choisie.

## Libérer un port TCP local

```powershell
mise use -g antenia:kill-port
mise exec -- kill-port --interactive
```

À l’invite de saisie du port, appuyez sur Entrée pour parcourir les processus en écoute. Vérifiez le nom du processus, son PID et son adresse avant de le sélectionner. Confirmez pour l’arrêter. Si vous connaissez les ports, utilisez `mise exec -- kill-port 3000 8080`. L’option `--yes` supprime la confirmation uniquement en mode non interactif avec des ports explicites.

## Modifier les mots de passe enregistrés dans HeidiSQL

Fermez HeidiSQL pour éviter qu’il écrase vos modifications en quittant. Remplacez `someuser` par le nom d’utilisateur de la base de données :

```powershell
mise use -g antenia:replace-password-heidi
mise exec -- replace-password-heidi --user someuser --dry-run
mise exec -- replace-password-heidi --user someuser
```

Saisissez le nouveau mot de passe à l’invite masquée. Vérifiez les sessions dans l’aperçu, puis confirmez lors de la deuxième exécution pour modifier leurs valeurs `Password`. La commande parcourt aussi les sous-dossiers de `HKCU:\Software\HeidiSQL\Servers` et compare `User` sans distinguer majuscules et minuscules. Le mot de passe du compte sur le serveur de base de données ne change pas. Utilisez `--target` pour choisir une autre clé de registre et `--help` pour les options d’automatisation. Fournir à la fois `-user` et `-password` évite les invites, mais peut exposer le mot de passe dans l’historique ou la liste des processus.
