# Hammer and Planks (Godot, PC)

Vertical shooter pirate piloté par le corps, filmé par webcam. Vision, décisions, feuille de route et licences : [README.md](README.md). Répondre en français.

## Dossiers (dans `/home/seilles/dev`)

| Dossier | Rôle |
|---|---|
| `hammerandplanksgodot` | Ce projet. **Seul dossier à modifier.** |
| `HammerAndPlanks` | Ancien jeu Unity 5.6.3 : contenu et graphismes. Lecture seule. |
| `hammerAndPlanks` | Version Kotlin 0.13.0 : pose, pilotage, rendu de la mer. Lecture seule. |

Les deux derniers ne diffèrent que par la casse : vérifier le chemin avant chaque commande.

## Règles de travail

- Une étape de la feuille de route à la fois. Demander l'accord avant de passer à la suivante.
- Ne jamais commiter ni pousser sans demande explicite.
- Tester ce qui est livré et dire clairement ce qui n'a pas pu l'être.
- Toute mesure de performance précise la machine, processeur ou GPU, et le modèle.
- Vérifier la licence avant d'ajouter un asset, un modèle ou une bibliothèque. Liste des éléments à ne pas publier : README.
- Les décisions « proposées » du README ne sont pas acquises : signaler un test qui les contredit.

## Architecture

- Extension C++ (GDExtension) pour la webcam et l'inférence, sur des threads séparés. Le rendu lit la dernière pose et n'attend jamais le modèle.
- Corps, manette et clavier produisent la même entrée. Le code du jeu ignore laquelle est utilisée.
- Logique en GDScript, séparée des nœuds et du rendu quand c'est possible, pour la tester sans webcam ni fenêtre.

## Conventions

- Aucun texte visible en dur : traductions fr et en, selon la langue du système, repli sur l'anglais.
- Tout code ajouté ou modifié a ses tests : cas nominal, limites, erreurs. Porter aussi ceux du code Kotlin repris.
- Tests d'interface : au moins un test automatisé par écran ou parcours. Outil Godot à choisir à l'étape 2.
- `CHANGELOG.md` (Keep a Changelog) : le mettre à jour à chaque demande. Y ajouter une ligne au journal des demandes : `date ISO | En tant que…, je veux… | fichiers modifiés`.
- Version SemVer, à placer dans `project.godot` : PATCH pour une correction, MINOR pour une fonctionnalité, MAJOR pour une rupture. À chaque livraison, l'incrémenter et renommer `[Unreleased]` en `[x.y.z] — AAAA-MM-JJ — Titre court`, avec un nouveau bloc `[Unreleased]` vide au-dessus.
- Changelog consultable depuis un écran du jeu, à prévoir avec les menus (étape 6).
- `README.md` : le mettre à jour quand les fonctionnalités, l'architecture ou les commandes changent.
- Sans objet ici : surfaces web et mobile, Playwright, `versionCode`, suivi de `setupserviceweb` en début de session.
- Versionner les `*.import`, les `*.uid` et `export_presets.cfg`. Ne jamais versionner les modèles `*.onnx`.

Commandes de build et de test : aucune pour l'instant, à ajouter ici dès qu'elles existent.

## Pièges

**Godot** : `CameraServer` est une coquille vide sous Windows (`modules/camera/camera_win.cpp`, 4.8-stable).

**InstantHMR**
- Livrer seulement `medium-commercial` (ou ses variantes fit). `nano`, `tiny`, `small` et `medium` sont non commerciaux.
- Le réseau ne donne pas les points 3D : ils viennent de `mhr-body.onnx`. Ne demander que la sortie `joints_3d`, pas le maillage.
- Ne pas reprendre le prétraitement Kotlin (224 px, ancien modèle). Lire `image_size` dans les métadonnées et suivre `instanthmr/inference.py` pour le découpage et `cliff_cond`.
- Les variantes fit ont d'autres entrées (`crop_box`, `cam`, image en `uint8`) et donnent `joints_2d` en pixels, au lieu de [-1, 1].
- Repère : environ 50 ms par image pour l'ancien `instanthmr.onnx`, sur le processeur de ce PC (4 threads).

**Blender 5.0.1**
- `bpy.ops.import_scene.fbx` plante. Dans notre copie de `render_boat.py`, utiliser `bpy.ops.wm.fbx_import`.
- Orientations et textures à ajuster selon les modèles : le brûlot sort de profil et très sombre. `Obstacle_003_02.fbx` sort vide, cause inconnue.

**Ancien jeu Unity**
- Ne pas chercher à le lancer : build cassé, sous-modules vides.
- `Speeches.cs` est en Windows-1252, pas en UTF-8.
- Ne pas reprendre les réglages par défaut de rééducation : joueur invincible et tir coupé.
- `shootFrequency` (0,8) est un nombre de tirs par seconde, pas un délai : un tir toutes les 1,25 s.

## Où trouver quoi

**`HammerAndPlanks/Assets`**
- Ennemis, bonus, récifs, animaux, armes : `GameplayObjects/`. Textures et interface : `Textures/`. Sons : `Sounds/`.
- Statistiques des ennemis (les `defaultValue`) : `GameplayObjects/Enemies/UpdateEnemySettings.cs`. Joueur et reste : `Scripts/Utils/Settings/Settings.cs`.
- Visée automatique : `GameplayObjects/Player/AutoAim.cs`. Défilement : `Scripts/Behaviours/Player/ScrollingManager.cs`. Jour/nuit et éclairs : `Scripts/Utils/Level/WeatherControler.cs`.
- Cartes : `Resources/Maps/`. `*_smooth.png` décrit les récifs ; les autres placent les objets (rouge = ennemi, vert = bonus, bleu = obstacle, type = valeur & `0x7F`). Lecture : `Scripts/Utils/Level/MapManager.cs`.
- Dialogues fr/en : `Scripts/Utils/Scenes/Levels/Speeches.cs`.
- Niveau 1 et Survie, supprimés mais dans git. Depuis `HammerAndPlanks` :
  `git show "f47bc842^:Assets/Scripts/Utils/Scenes/Levels/Level1.cs"` (et `Survival.cs`)

**`hammerAndPlanks`**
- À porter avec leurs tests : `BoatMotion` (mode élan), `BoatWake`, `FoamParticles`, `SeaWaves` (`game/`) ; `MotionSteering`, `BodyTilt`, `OneEuroFilter` (`gestures/`) ; `RoiTracker`, `PlayerHalo` (`pose/`).
- À réutiliser : `assets/` (sprites du bateau, mer, écume, pictos, polices, textes) et `assets/shaders/sea.frag`, à convertir en shader Godot.
- Réglages du rendu et du pilotage expliqués dans son `README.md`. Ses choix de plateforme (Android, « pas Steam ») ne valent pas ici.
