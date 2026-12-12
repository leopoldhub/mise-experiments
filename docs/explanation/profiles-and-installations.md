# Pourquoi une application reste installée après avoir quitté un profil

Un profil déclare les outils à installer. HeidiSQL, par exemple, peut déjà être présent sur le poste au moment de rejoindre `dev`. WinGet peut mettre à jour cette installation même si elle provient d’un autre projet. Quitter `dev` retire la demande du profil ; désinstaller HeidiSQL supprimerait aussi l’application utilisée par ce projet.

Les sélections personnelles restent dans `config.toml` et `config.local.toml`. Mise les lit après le fragment du profil dans `conf.d/`. Un changement de profil modifie ce fragment et laisse les fichiers personnels en place. Les versions fixées dans un projet restent propres au projet.

La version d’un paquet identifie son contenu. Pour `kill-port`, il s’agit d’une archive ZIP : une modification exige une nouvelle version, car mise peut réutiliser une copie déjà installée. Pour TortoiseSVN, il s’agit d’une recette WinGet : la recette `1.0.0` demande la version `1.14.9.29743` du logiciel.

[Décisions d’architecture](../adr/README.md)
