# SYNC ELEVEN SOCCER — Preview 0.21.0, gardiens
Base validée par le joueur : Preview 0.20.0 (versionCode 22). Cible 0.21.0 (23). Identité com.sync30.syncelevensoccer.preview, même certificat d'origine.

## Changements ciblés
- Scripts de conduite individuels et physique du ballon conservés octet pour octet. Fonctions de guidage et dribble de match inchangées.
- Bibliothèque d'animations de gardien régénérée à partir des clips GLB existants : plongeon gauche/droite avec variantes haut/bas, réception basse/haute, captation poitrine, sortie aérienne, maintien à deux mains et relevé.
- Translation de racine recentrée sur le bassin ; déplacement du corps physique indépendant et borné. Assistance d'articulations des bras vers la balle, marge au sol pour les articulations, retour progressif en position d'attente. La lecture des clips des gardiens suit les ticks physiques.
- Ballon tenu aux gants ; relance à la main au moment du lancer, dégagement au pied après la préparation. Les interceptions utilisent la proximité réelle des gants, avec une courte tolérance pour le ramassage au sol. Pas d'interception automatique par le rayon de possession des joueurs de champ dans la surface.
- Ajustement de la vitesse de pas chassés, sans toucher à la vitesse de conduite. Réinitialisation de la gestuelle aux reprises de jeu.

## Validation Godot 4.8
- 62 assertions de gestuelle, deux gardiens de deux équipes : quatre variantes de plongée disponibles, sélection des gestes, déplacement borné, marge au sol (tolérance 2,5 cm), relevé, ballon centré, relance synchronisée.
- 6 tirs cadrés sur 6 interceptés dans le scénario de test dirigé (5 captations, 1 parade), tir excentré non capté. Ce n'est pas une statistique générale de match.
- Non-régression du dribble : 600/600 cycles, écart maximal 0,932928 m, arrêt, demi-tours, tir libre et turbo. Match automatisé 11v11 : 6/6 assertions.
- Validation visuelle complète et tactile sur téléphone encore à effectuer. Les tests de Godot sont en mode headless ; certains avertissements de ressources subsistent à la fermeture.

## Reprise
Appliquer le dossier de patch sur le projet privé 0.20.0. Pour reconstruire : python3 tools/make_pack_021.py OLD.apk . export021.zip puis python3 tools/build_preview_021.py build OLD.apk export021.zip NEW.apk CLE_CHIFFREE.pem FICHIER_PHRASE. Aucun nouveau certificat. Ne jamais déposer une clé ou un mot de passe dans le dépôt. Le script vérifie la signature précédente, le manifeste, l'index sparse et les CRC.
