# SYNC ELEVEN SOCCER - Preview 0.18.0 (30 décembre 2026)

## Chaîne de reprise
- Moteur Godot 4.8, branche publique historique `main` (dépôt Chasmet/SYNC-ELEVEN-SOCCER-).
- Base privée : archive 0.16.0 + récupération des scripts modifiés du véritable APK 0.17.0, déjà présent sur le téléphone. Les commentaires d'origine de ces scripts ne sont pas inclus dans le binaire ; le code a été reconstruit à partir de la table des jetons et contrôlé dans Godot.
- La 0.18.0 remet à jour uniquement quatre scripts du jeu et project.binary dans le paquet 0.17.0 : les autres fichiers de jeu et le runtime Android restent ceux de 0.17.0. Les ressources d'identité, les 300 joueurs et leurs sons ne changent pas.
- Identité Android com.sync30.syncelevensoccer.preview, versionCode 20 (contre 19), ARM64. Certificat Preview SHA-256 25978d875fd104ace5c0af7a3846848f40b81a1c52bf02629de962211fda5399. La clé originale reste dans CHK, hors du code et du dépôt.

## Gameplay
- Conduite : impulsions discrètes à portée de la chaussure animée, détection des chaussures à partir des os pied et orteil, sélection du pied d'appui/fort, intervalle de conduite .21–.46 s et contrôle de réception à proximité du pied.
- Vitesse, longueur du toucher et assistance de déplacement dépendent de la course, de la technique et de l'espace. On ralentit pour revenir sur le ballon en virage. Au relâchement du joystick, le joueur rejoint et amortit le ballon avant de s'arrêter. Aucune fixation du ballon au personnage.
- Pose : IK analytique des jambes, verrouillage des appuis au sol, adaptation de longueur et hauteur de foulée, inclinaison du buste par les os (pas le modèle entier), maintien du mouvement individuel et des actions de tir/tacle/gardien. Le ralenti conserve les données de foulée.
- Garder les modèles GLB et le référentiel d'identités. Pas de nouveaux joueurs ou de modification d'effectif.

## Validation
Godot 4.8 headless : conduite 9/9, appuis 27/27 (3 modèles × 3 vitesses), physique naturelle 12/12, 3 624 contrôles d'identité et logique, match en direct 11v11, duels, jouabilité, caméras, réglages. Le scénario de conduite a gardé le ballon 330/330 ticks, distance maximale 0,794 m ; glissement horizontal de l'appui mesuré entre 7,4 % et 26,9 % du déplacement du corps selon allure et joueur dans le scénario isolé.
La vérification tactile, le rendu visuel et les FPS sur Android restent à réaliser. Plusieurs anciens tests affichent des avertissements de ressources encore chargées à leur fermeture.
