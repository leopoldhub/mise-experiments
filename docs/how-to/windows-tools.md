# Utiliser les outils Windows

**Prérequis :** PowerShell sur un poste inscrit.

## Activer WSL pour Docker Desktop

1. Activer WSL avec `mise use -g antenia:wsl@1.0.0`. Accepter la demande de droits administrateur et redémarrer si Windows le demande.
2. Vérifier la version avec `wsl --version`. La liste `wsl --list` peut être vide : le paquet n’installe ni ne supprime de distribution.
3. Vérifier la virtualisation matérielle et les [prérequis WSL de Docker](https://docs.docker.com/desktop/features/wsl/). Mettre WSL à jour avec `wsl --update` si nécessaire.
4. Installer Docker avec `mise use -g antenia:docker-desktop`. Lancer Docker Desktop depuis le menu Démarrer, puis vérifier la connexion au serveur avec `docker version`.

## Vérifier HTTPS dans Tomcat

**Réserver `C:\SSL` à LeoHub : en l’absence de `C:\SSL\.generated`, la configuration HTTPS vide ce dossier.** Le profil `dev` fournit les prérequis. Le compte inscrit doit pouvoir modifier les fichiers `conf/server.xml` des instances Tomcat concernées.

Réappliquer la configuration et vérifier les options Java :

```powershell
mise exec -- leohub-https.cmd apply
[Environment]::GetEnvironmentVariable('JAVA_TOOL_OPTIONS', 'User')
```

La valeur attendue contient `C:\SSL\java-trust.jks`. Rouvrir le terminal ou l’environnement de développement, redémarrer une instance Tomcat et tester `curl.exe -I https://localhost:8443/`. Une seule instance peut écouter sur les ports 8080 et 8443 à la fois. Pour Tomcat 10.1 (Java 11 minimum), sélectionner le JDK 17 ou 25 plutôt que Java 8. Vérification du JDK 17 : `mise exec java@temurin-17 -- java -version`.

## Libérer un port TCP local

```powershell
mise use -g antenia:kill-port
mise exec -- kill-port --interactive
```

Appuyer sur Entrée pour afficher les processus en écoute. Vérifier le nom, le PID et l’adresse du processus avant de confirmer son arrêt. Pour des ports connus : `mise exec -- kill-port 3000 8080`. L’option `--yes` supprime la confirmation uniquement en mode non interactif avec des ports explicites.

## Modifier les mots de passe enregistrés dans HeidiSQL

Fermer HeidiSQL pour éviter qu’il écrase les modifications à sa fermeture. Remplacer `someuser` par le nom d’utilisateur de la base de données :

```powershell
mise use -g antenia:replace-password-heidi
mise exec -- replace-password-heidi --user someuser --dry-run
mise exec -- replace-password-heidi --user someuser
```

Saisir le nouveau mot de passe à l’invite masquée. Vérifier les sessions dans l’aperçu `--dry-run`, puis confirmer la mise à jour lors de la seconde exécution. La commande modifie la valeur `Password` des sessions sous `HKCU:\Software\HeidiSQL\Servers` dont le champ `User` correspond, sans distinction de casse. Le mot de passe sur le serveur de base de données reste inchangé.

`--target` désigne une autre clé de registre. Fournir `-user` et `-password` supprime les invites mais expose le mot de passe dans la ligne de commande. Options disponibles : `replace-password-heidi --help`.
