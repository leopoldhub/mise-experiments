# Passer au catalogue 1.0.0 sur un poste existant

Cette migration concerne les postes et projets qui utilisaient le catalogue avant sa réinitialisation. Les 15 paquets Antenia ont désormais une seule version publiée, `1.0.0`. Pour **HTTPS, WSL et kill-port**, la nouvelle archive `1.0.0` diffère de l’ancienne archive portant le même nom. Mise peut donc afficher le bon numéro tout en exécutant l’ancien code.

1. Depuis votre dossier personnel, repérez les sélections avec `mise config ls` et `mise ls --current`. Dans vos configurations personnelles et celles de vos projets, remplacez les versions `antenia:` retirées par `1.0.0`. Si vous utilisez encore des identifiants `leohub:`, remplacez le préfixe par `antenia:`. Conservez les versions des SDK et des logiciels tiers. Laissez LeoHub mettre à jour le profil et le fragment qu’il génère.
2. Avant de déclencher les commandes `apply` de synchronisation, récupérez le nouveau catalogue. Pour une inscription à l’emplacement habituel :

   ```powershell
   Set-Location $HOME
   $configDir = (mise --no-config doctor --json | ConvertFrom-Json).dirs.config
   git -C (Join-Path $configDir 'leohub') pull --ff-only
   mise ls-remote antenia:kill-port
   ```

   Adaptez le chemin si votre copie du dépôt se trouve ailleurs. La seule version attendue est `1.0.0`. En cas de conflit Git, consultez le [guide de récupération](test-enrollment.md). Si votre poste ne connaît pas encore le préfixe `antenia:`, reprenez la [commande d’inscription](../tutorials/first-workstation.md) avec le profil voulu.
3. Parmi HTTPS, WSL et kill-port, réinstallez uniquement les paquets **que vous utilisez et dont l’ancienne version `1.0.0` est déjà installée**. Exemple pour kill-port :

   ```powershell
   mise install --force antenia:kill-port@1.0.0
   ```

   Remplacez l’identifiant selon le paquet. Réinstaller HTTPS ou WSL exécute `apply` ; vérifiez d’abord les [effets sur Windows](../reference/catalog.md). Vous n’avez pas besoin d’activer WSL pour migrer un autre outil.
4. Depuis votre dossier personnel, lancez `mise bootstrap --update --yes`. Dans chaque projet concerné, actualisez le fichier de verrouillage de mise si le projet en suit un, puis lancez `mise install`. Vérifiez les versions actives avec `mise ls --current`. Une ancienne version visible dans `mise ls --installed` peut simplement être une copie locale.

Pour TortoiseSVN, mise affiche la version de recette `1.0.0`. WinGet cible toujours la version `1.14.9.29743` de l’application et conserve une installation plus récente.
