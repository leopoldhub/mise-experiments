# Documentation de LeoHub

Si votre poste utilisait le catalogue avant sa réinitialisation, commencez par le [guide de migration vers la version 1.0.0](how-to/catalog-reset.md).

## Tutoriel

[Inscrire un premier poste Windows](tutorials/first-workstation.md) : depuis un compte neuf, accédez au catalogue et lancez un outil sans rejoindre le profil de développement.

## Guides pratiques

- [Changer de profil, installer un outil facultatif ou fixer sa version dans un projet](how-to/manage-tools.md)
- [Passer au catalogue 1.0.0 sur un poste existant](how-to/catalog-reset.md)
- [Synchroniser un poste à la demande ou toutes les heures](how-to/sync.md)
- [Tester une inscription séparée ou résoudre un conflit de dépôt](how-to/test-enrollment.md)
- [Activer WSL pour Docker, vérifier HTTPS dans Tomcat, libérer un port ou modifier les mots de passe enregistrés dans HeidiSQL](how-to/windows-tools.md)
- [Construire, vérifier et publier un paquet](how-to/publish.md)

## Référence

- [Catalogue, profils, commandes et paramètres Windows](reference/catalog.md)
- [Manifestes, règles de version et contenu des archives](reference/packages.md)

## Explications

- [Pourquoi une application reste installée après avoir quitté un profil](explanation/profiles-and-installations.md)
- [Décisions d’architecture](adr/README.md) : les choix qui déterminent l’inscription, la distribution des paquets, la synchronisation et l’intégration à WinGet.
