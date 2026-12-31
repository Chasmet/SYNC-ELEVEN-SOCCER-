# SYNC ELEVEN SOCCER — Preview 0.20.0, correctif conduite de balle

Base privée 0.19.0 (versionCode 21), cible 0.20.0 (22), même paquet com.sync30.syncelevensoccer.preview, même certificat SHA-256 25978d875fd104ace5c0af7a3846848f40b81a1c52bf02629de962211fda5399.

Le guidage physique borné à 1,60 m règle la vitesse autour du joueur sans téléportation ni liaison de parenté. L'accélération maximale est limitée à 64 m/s². Le ballon s'arrête avec le joueur et reste indépendant au tir. Les corrections continues sont une assistance de jouabilité, pas des contacts anatomiques exacts; les contacts sonores sont déclenchés uniquement près des pieds animés. La direction du joystick et les 5 boutons avancés restent inchangés. Le mode individuel utilise le même guidage.

Validation Godot 4.8 à partir des ressources réellement exportées de l'APK 0.19.0 : test conduite 600/600 cycles, écart maximal 0,933 m, arrêt, demi-tours, tir libre et turbo; anciens tests conduite 9/9, turbo 4/4, match 11v11 5/5. Les tests ne constituent pas une validation sur appareil Android. Des avertissements de ressources encore chargées à la fermeture du test de match subsistent.

## Reprise
Appliquer le dossier de patch sur le projet privé 0.19.0. Pour reconstruire sans réimporter les 300 modèles, `python3 tools/make_pack_020.py OLD.apk . export020.zip`, puis `python3 tools/build_preview_020.py build OLD.apk export020.zip NEW.apk CLE_CHIFFREE.pem FICHIER_PHRASE`. Le script vérifie l'ancienne signature et refuse une autre clé. Ne pas publier de secrets ni distribuer la version non signée. Aucun nouveau certificat ne doit être généré. La version Android reste à signer et tester.
