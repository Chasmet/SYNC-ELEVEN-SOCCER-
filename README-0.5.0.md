# CHK Football Lab — entraînement collectif 0.5.0
28 décembre 2026 | Godot 4.8 | Android ARM64 test

## Jouer
L'accueil propose le mode collectif 6v6 et l'ancien laboratoire individuel.
12 GLB animés d'Équipe 1 V1.1 sont chargés, sans doublon : 6 CHK (vert/bleu) et 6 adversaires (rouge). Un joueur de champ joue le rôle de gardien d'entraînement pour CHK Rouge.
Le terrain d'origine 105 × 68 m est conservé.

- Joystick : déplacement du joueur sélectionné.
- Passe : sélection assistée d'un coéquipier selon direction, distance et adversaires.
- Profondeur : passe en avance sur un partenaire.
- Tir : frappe physique vers le but adverse.
- Presser : course de récupération.
- Changer : sélectionner le partenaire proche du ballon.
- Sprint : activer/désactiver.
- Caméra : standard ou tactique élevée.
- IA active/calme : pressing adverse ou exercice de conservation.
- Rejouer : nouveau match d'entraînement de cinq minutes.
- Clavier : ZQSD/WASD/flèches ; E passe, C profondeur, Espace tir, R presser, Tab changer, Shift sprint.

## Architecture
- Main.tscn : accueil.
- Individual.tscn : laboratoire repris depuis source v0.3.0 (la source exacte de l'ancien APK 0.4.0 n'a pas été retrouvée).
- team/Training.tscn et training.gd : exercice, formation, IA, arbitrage de possession, passes, score, chronomètre.
- team/training_player.gd : mouvement, collision, animations des GLB.
- team/players : 11 GLB fictifs V1.1.
- team/roster.json : identités, rôles, caractéristiques.
- scripts/ball.gd : corps rigide 0,43 kg, impulsions, friction, rebond, effet Magnus, gravité.
- tests/test_team.gd : test Godot sans écran.

## Limites de cette version
Solo avec coéquipiers et adversaires IA, pas multijoueur réseau. Arbitrage simplifié :
les sorties de terrain déclenchent un nouveau départ au centre. Les duels, déplacements, gardiens
et contrôles sont encore assistés ; les frappes du collectif sont déclenchées après un court
délai d'animation, sans validation image par image du contact anatomique. Les tests Android
sur téléphone réel sont encore à effectuer.

## Reproduction du build
Importer le projet et lancer les tests dans Godot 4.8.
`godot --headless --path . --script res://tests/test_team.gd --fixed-fps 60`
`godot --headless --path . --export-pack Android ../team-export.zip`
L'APK de test a été assemblé avec le runtime Android Godot 4.8 existant de l'APK fourni
0.4.0 et le nouveau ZIP exporté. Le script tools/build_test_apk.py reconstruit les assets
et produit une signature APK v2 indépendante. Identifiant test: com.sync30.footballlab.training,
versionCode 6. La clé de production précédente n'a pas été retrouvée ; ce test ne remplace
pas l'installation originale et ne doit pas servir de mise à jour Play Store.
La clé privée de test n'est pas incluse dans cette archive.
