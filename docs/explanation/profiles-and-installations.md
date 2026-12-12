# Pourquoi une application reste installée après avoir quitté un profil

Un profil répond à une question : de quels outils a-t-on besoin pour travailler sur ce poste ? Pour y répondre, il n’est pas nécessaire de savoir qui a installé chaque logiciel. La distinction devient importante quand une personne change d’équipe.

Prenons HeidiSQL. Rejoindre `dev` sélectionne une recette Antenia. Si HeidiSQL est déjà installé dans une portée compatible, WinGet peut mettre à jour cette installation. Un autre projet peut aussi en avoir besoin. Si le profil était propriétaire de l’installation, quitter `dev` risquerait de supprimer un logiciel que l’utilisateur avait installé des années auparavant. LeoHub retire donc la sélection du profil et laisse l’application Windows en place.

Les choix personnels persistent pour une raison voisine. Lors de l’inscription, LeoHub écrit sous `conf.d/` un fragment qui inclut les outils communs et le profil sélectionné. Mise lit ensuite `config.toml` et `config.local.toml` de l’utilisateur. Changer de profil remplace les réglages gérés sans imposer de fusion Git à la configuration personnelle. Un projet peut fixer ses propres versions : deux collègues peuvent ainsi utiliser le même outil sans adopter le même profil.

La version LeoHub désigne ce que fournit le paquet. Pour kill-port, elle identifie un ZIP que mise vérifie et extrait. Pour TortoiseSVN, elle identifie les instructions données à WinGet : mise peut afficher `1.0.0` pendant que Windows affiche `1.14.9`. Cette séparation permet à Antenia de changer une règle d’installation sans attendre une nouvelle version du logiciel tiers.

Grâce à Git, deux postes au même commit disposent du même catalogue, du même module mise et des mêmes empreintes de fichiers. C’est le poste qui récupère les modifications lors d’une synchronisation ; le dépôt distant ne pousse rien sur un poste inactif. Une copie déjà installée peut donc rester en cache après une mise à jour du dépôt. Voilà pourquoi une modification du contenu exige normalement un nouveau numéro de version, et pourquoi la [réinitialisation du catalogue](../how-to/catalog-reset.md) demande une migration particulière.

Les [décisions d’architecture](../adr/README.md) détaillent les autres solutions envisagées et les compromis retenus.
