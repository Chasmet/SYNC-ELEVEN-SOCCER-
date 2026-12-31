# Reprise SYNC ELEVEN SOCCER (ancien CHK Football Lab)

Base historique : tag v0.5.0-test, Android indépendant com.sync30.footballlab.training, versionName 0.5.0, versionCode 6. Cet instantané public retire le modèle personnel et les références privées. Le bundle privé du propriétaire contient la base complète. Le premier APK 0.4.0 est distinct (com.sync30.footballlab, versionCode 5). Sa clé de signature d'origine n'a pas été retrouvée. Ne jamais prétendre mettre à jour ce paquet avec la clé de test.

## Secrets
Le certificat public du test 0.5.0 a SHA-256 f9aacdcdf637d9e4571beaafee1fcc4a11c4ccece65d151918950eef433a09e6. Le fichier privé n'est pas versionné. Récupérer la clé **et le même certificat original** depuis une sauvegarde privée chiffrée vérifiée par le propriétaire, dans un répertoire hors dépôt. La sauvegarde durable n’est pas encore confirmée : la sécuriser avant de changer de session ou de supprimer les fichiers de travail. Le nouveau script vérifie ces deux éléments et refuse de générer un autre signataire.

## Reprendre
1. Pour reproduire la version privée, restaurer le bundle complet du propriétaire et examiner main / tag v0.5.0-test. Pour le code public, cloner le dépôt. Modifier dans une branche ; ne pas effacer de ressources.
2. Choisir le prochain versionName et un versionCode strictement supérieur à toutes les versions installées/publiées du paquet test. Vérifier Godot 4.8, ARM64.
3. Le script tools/release_update.py prépare une copie séparée, synchronise les versions dans Godot et dans l'updater, exécute les tests, exporte et signe. Le script historique tools/build_test_apk.py reste figé au tag 0.5.0 ; ne pas l'utiliser directement pour une mise à jour.
4. Exemple de préparation seule : python3 tools/release_update.py --version-name 0.5.1 --version-code 7 --stage ../staging-0.5.1 --prepare-only
5. Pour construire, fournir en plus --runtime-apk (APK 0.4.0 original, SHA-256 e794287445760996f18f250819e4439667af80fcccc182bff8895edee55b4be6), --key-pem (clé de test récupérée temporairement, avec fichier .cert.der adjacent), --out (dossier hors dépôt). Les exemples 0.5.1/7 ne constituent pas une publication réelle. Le build exige Python cryptography et Godot 4.8. Tester l'installation sur un appareil réel avec contrôle du package, certificat, versionCode et conservation des sauvegardes. Vérifier via apksigner lorsque le SDK est disponible.
6. Si un canal de mise à jour stable HTTPS a été choisi, fournir --channel-url URL_JSON et --apk-url URL_APK. Le script prépare update.json, ne publie rien. Le canal historique non configuré et les constantes ancien package/version sont corrigés en staging. L'updater est dans le laboratoire individuel ; une intégration à l'accueil/collectif demeure à développer. Android demande la confirmation d'installation ; ne pas tenter de la contourner.
7. Créer une release seulement après validation réelle. Ne pas publier des APK ou des clés sur un dépôt public sans autorisation. Mettre à jour PDF de reprise, historique Git et manifeste après chaque version.

## Restauration GitHub
Dépôt désigné par le propriétaire : https://github.com/Chasmet/SYNC-ELEVEN-SOCCER- (branche main). Confirmer le contenu et l’état du dernier commit avant de modifier. Ne jamais écraser de force une branche existante. Le nom commercial est SYNC ELEVEN SOCCER ; conserver le package test pour assurer les futures mises à jour, et modifier le nom visible lors de la prochaine compilation. Le canal HTTPS et les clés Play Store restent indépendants.

## Tenues
Les GLB V1.1 utilisent les masques de vêtements et les UV de marquage. `CHKClubKits.apply(player, "CHK", "home", nom, numero)` (ou away, third, keeper) crée des matériaux propres à chaque instance. Les couleurs, nom, numéro et écusson sont appliqués par le shader sans modifier la peau, le squelette ni les animations. `team/training_player.gd` applique actuellement home/keeper à CHK, third à EXEMPLE. Un sélecteur domicile/extérieur/tiers dans les menus reste à implémenter. Contrôler que les couleurs des équipes sont distinctes.


## Correctif conduite de balle — 31 décembre 2026
- Cause : impulsions de dribble fixes trop espacées et non asservies à la position/vitesse du joueur, avec perte de possession sur les virages et les arrêts.
- `scripts/ball.gd` : guidage physique borné à proximité (1,35 m ; ballon bas), correction progressive à chaque tick, vitesse adaptée au déplacement, arrêt contrôlé, aucun repositionnement automatique pendant le dribble. Les contacts assistés sont des impulsions de guidage et non des contacts anatomiques exacts.
- `scripts/player.gd` : possession conservée tant que le ballon est à portée ; rotation et course adaptées ; assistance désactivable ; stabilisation pendant la préparation de la frappe.
- `team/training.gd` et `team/training_player.gd` : même moteur de conduite pour porteur sélectionné et IA, sprint en possession, changement de direction, récupération, interceptions et frappe libérant le ballon.
- Régression Godot 4.8 (`tests/test_dribble.gd`) : six virages dont demi-tour, sprint, arrêt, tir animé individuel, tir collectif, indépendance du ballon. Écart maximal mesuré ~0,76 m dans les deux modes, 0 échec. `tests/test_portrait_control.gd` et `tests/test_team.gd` : 0 échec. Pour les essais collectifs locaux, les modèles non téléchargés ont été remplacés uniquement dans le dossier temporaire de test par le GLB original Nohan ; aucun asset de production n'est remplacé dans GitHub. Les essais sur appareil et avec tous les modèles réels restent nécessaires.
- `tools/release_update.py` exécute la nouvelle régression avant export Android. Aucun APK signé, numéro de version, package ou canal de mise à jour n'a été changé. Reprendre la procédure de signature ci-dessus avant diffusion.
