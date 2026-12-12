# Catalogue et paramètres des postes Windows

Le [catalogue](../../artifacts/catalog.json) indique la version de chaque paquet `antenia:`. Pour une recette WinGet, ce numéro peut différer de la version de l’application Windows.

| Identifiant | Sélection | Commande, identifiant fournisseur ou effet |
| --- | --- | --- |
| `antenia:claude-desktop` | Commune | Microsoft Store `9P6K58THS811`, pour l’utilisateur |
| `antenia:leohub` | Commune | `leohub list`, `leohub join PROFIL`, `leohub leave`, `leohub update` |
| `antenia:git` | dev | `Git.Git`, portée automatique |
| `antenia:heidisql` | dev | `HeidiSQL.HeidiSQL`, portée automatique |
| `antenia:https` | dev | `leohub-https.cmd apply` ; autorité de certification locale, magasins de certificats et connecteurs Tomcat |
| `antenia:jetbrains-toolbox` | dev | `JetBrains.Toolbox`, pour l’utilisateur |
| `antenia:notepad-plus-plus` | dev | `Notepad++.Notepad++`, pour la machine |
| `antenia:tortoisesvn` | dev | `TortoiseSVN.TortoiseSVN`, pour la machine, version fournisseur `1.14.9.29743` |
| `antenia:winscp` | dev | `WinSCP.WinSCP`, portée automatique |
| `antenia:bruno` | Facultative | `Bruno.Bruno`, portée automatique |
| `antenia:docker-desktop` | Facultative | `Docker.DockerDesktop`, pour la machine |
| `antenia:kill-port` | Facultative | `kill-port [ports...]`, `--interactive`, `--yes`, `--version` |
| `antenia:replace-password-heidi` | Facultative | `replace-password-heidi` ; options `--dry-run`, `--user`, `--target` et anciennes options à un tiret |
| `antenia:sharex` | Facultative | `ShareX.ShareX`, portée automatique |
| `antenia:wsl` | Facultative | `leohub-wsl.cmd apply` ; active WSL sans installer de distribution |

Les [outils communs](../../common.toml) s’appliquent à tout poste Windows inscrit. Le [profil dev](../../profiles/dev.toml) ajoute aussi les JDK Temurin 8, 17 et 25, Node 26, Maven 3.10, Tomcat 9 et 10.1, mkcert et Claude Code. `leohub list` lit les noms de profils dans la copie locale du dépôt. Un poste ne peut avoir qu’un profil actif ; si ce profil disparaît, le poste revient aux outils communs à la prochaine synchronisation.

À l’exception de TortoiseSVN, les recettes WinGet suivent la dernière version compatible du fournisseur. À l’installation et à la mise à niveau, TortoiseSVN demande toutes les fonctionnalités du MSI, dont `svn.exe`. Si une installation de même version ou plus récente ne contient pas la commande, utilisez l’option **Modifier** de l’installateur. Une installation pour toute la machine peut demander des droits administrateur. En portée automatique, LeoHub cherche d’abord dans le compte utilisateur, puis sur la machine. Pour une nouvelle installation, il demande la portée utilisateur et vérifie ensuite où WinGet a enregistré le logiciel.

## Variables du compte Windows

L’inscription et la synchronisation ajoutent le répertoire des shims de mise (`dirs.shims`) au `Path` utilisateur s’il en est absent. Le `Path` système reste inchangé. Pour charger la nouvelle valeur, relancer le terminal ou l’application depuis le menu Démarrer.

L’inscription et la synchronisation définissent `FOXNET_DIR`, `GED_DIR`, `NOVANET_DIR`, `OWLNET_DIR` et `PORTAIL_APP_FOLDER` à `C:\tools\applications` pour l’utilisateur inscrit. Les déclarations se trouvent dans [user-environment.json](../../user-environment.json). Une application déjà ouverte peut nécessiter un redémarrage pour en tenir compte.

## Configuration HTTPS

`antenia:https` utilise Python 3.14, Temurin 17 et mkcert. En l’absence du marqueur `.generated`, l’initialisation vide le répertoire dédié `C:\SSL`. Le paquet en réserve l’accès à l’utilisateur, à SYSTEM et aux administrateurs locaux. Les exécutions suivantes réutilisent l’autorité de certification locale. Le certificat de développement couvre `localhost`, `127.0.0.1` et `::1` ; le paquet le renouvelle s’il manque, s’il est invalide ou s’il expire dans les 30 jours. Si l’autorité manque ou est invalide dans un répertoire marqué, la commande échoue au lieu de la remplacer.

Seul le certificat racine public rejoint `CurrentUser\Root`. Le fichier `anteniacert.pass` contient le mot de passe des magasins de l’application. `java-trust.jks` réunit le contenu de `cacerts` de Temurin 17 et l’autorité de développement ; son mot de passe public est `changeit`. Le paquet ajoute ou remplace les trois propriétés JSSE du magasin de confiance dans `JAVA_TOOL_OPTIONS` pour l’utilisateur. Il configure les connecteurs HTTP et HTTPS sur les ports 8080 et 8443 des Tomcat gérés par mise et de ceux situés directement sous `C:\tools`. Il préserve les autres connecteurs, notamment AJP.
