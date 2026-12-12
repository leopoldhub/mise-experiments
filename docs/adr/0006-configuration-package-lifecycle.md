---
status: accepted
date: 2026-12-12
---

# Appliquer les paquets de configuration à l’installation et à la synchronisation

## Problème

Pour configurer HTTPS ou activer WSL, copier les fichiers ne suffit pas. Le réglage doit pouvoir prendre effet à l’installation, être rétabli après une modification locale ou être réappliqué à la demande.

## Options envisagées

- Fournir une commande `apply` répétable et déclarer ses conditions d’exécution.
- Utiliser un script npm de cycle de vie ou demander une intervention manuelle.
- Définir une action après installation dans le seul profil qui sélectionne le paquet.

## Décision

Pour un simple fichier de configuration, utiliser les fichiers gérés par mise. Pour une configuration qui exige du code, le manifeste déclare une politique `apply` par version :

| Valeur | Déclenchement |
| --- | --- |
| Absente | Aucun lancement automatique. |
| `install` | Le [module d’installation](../../hooks/backend_install.lua) appelle `apply` via le lanceur de l’archive vérifiée et extraite, y compris après réinstallation ou mise à niveau. |
| `sync` | Même comportement, puis [nouvelle application](../../scripts/apply-selected.ps1) après les mises à niveau globales sous Windows si le paquet reste sélectionné. |

Le même lanceur sert aux réparations manuelles et aux installations hors profil. Un script npm `postinstall` ne s’exécuterait pas à l’extraction d’une archive préconstruite.

## Conséquences

Une première synchronisation peut appliquer deux fois la même version. La commande doit supporter les répétitions, pouvoir reprendre après une modification partielle et signaler un échec par un code de sortie non nul. La synchronisation applique une seule version sélectionnée par utilisateur. Un échec ou une désinstallation n’annule pas les effets externes. Le paquet s’exécute avec les droits de l’utilisateur ; sa déclaration ne confère pas de privilèges sur la machine.
