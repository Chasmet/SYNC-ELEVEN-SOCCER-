# SYNC ELEVEN SOCCER — Preview 0.19.0 (30/12/2026)

Base APK 0.18.0 signée, versionCode 20. Cible 0.19.0, code 21, ARM64, package `com.sync30.syncelevensoccer.preview`. Même certificat, mêmes ressources et runtime Android. Modifications : `team/match_pad.gd`, `team/training.gd`, paramètres de version et tests. Ne jamais déposer la clé de signature dans le projet ou sur GitHub.

## Commandes existantes, aucun bouton ajouté
| Bouton | Simple | Double appui | Long |
|---|---|---|---|
| Sprint | Course tant que maintenu | Turbo 1,35 s (+23% vitesse de consigne hors ballon) | Sprint maintenu |
| Tir | Tir normal | Tir à ras de terre (lift 0,03) | Tir puissant, jauge progressive jusqu'à 0,78 s |
| Centre | Centre aérien | Centre à ras de terre (lift 0,08) | Centre second poteau |
| Passe | Passe normale | Une-deux : passe et appel du passeur 2,5 s | Passe appuyée |
| Profondeur | Passe en profondeur | Passe lobée | Passe appuyée en profondeur |

Fenêtre double appui attaque : 240 ms après relâchement. Appui long : 320 ms. Turbo : seconde pression en 300 ms, 1,35 s, récupération 2,8 s, annulation lors changement de joueur ou arrêt du match. Plafond de vitesse avec ballon à 7,8 m/s et dépense d'endurance. Le une-deux demande au passeur un appel, sans forcer une deuxième passe. La fenêtre de double appui induit un délai volontaire pour les appuis simples ; choix à valider sur téléphone. Réception : conservation de la variante dans le buffer. Annulation : touche annulée, changement de joueur, phase défensive, pause, replay, coup franc et fin de match. Le type canonique des frappes reste identique pour statistiques, gardien, son, aide au placement et collisions.

## Validation
- 25 tests des variantes et des annulations, 4 tests turbo. Vitesse réelle dans scénario isolé sans ballon 7,755 → 9,529 m/s ; avec ballon 6,709 → 7,775 m/s, possession 76/76 ticks. Tir normal 24,99 m/s, chargé 34,83 m/s avant plafond physique ; tir bas 28,26 m/s dans le scénario de test.
- Régression : conduite et appuis 36/36, match 11v11, duels et jouabilité tactile simulée. Rendu et réactivité sur téléphone non testés. Les anciens avertissements de ressources encore chargées à la fermeture de Godot subsistent.
