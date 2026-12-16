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
- Tests d'interface : au moins un test automatisé par écran ou parcours. Outil : GUT, dans `game/tests/`, scène chargée sans webcam.
- `CHANGELOG.md` (Keep a Changelog) : le mettre à jour à chaque demande. Y ajouter une ligne au journal des demandes : `date ISO | En tant que…, je veux… | fichiers modifiés`.
- Version SemVer, à placer dans `project.godot` : PATCH pour une correction, MINOR pour une fonctionnalité, MAJOR pour une rupture. À chaque livraison, l'incrémenter et renommer `[Unreleased]` en `[x.y.z] — AAAA-MM-JJ — Titre court`, avec un nouveau bloc `[Unreleased]` vide au-dessus.
- Changelog consultable depuis un écran du jeu, à prévoir avec les menus (étape 6).
- `README.md` : le mettre à jour quand les fonctionnalités, l'architecture ou les commandes changent.
- Sans objet ici : surfaces web et mobile, Playwright, `versionCode`, suivi de `setupserviceweb` en début de session.
- Versionner les `*.import`, les `*.uid` et `export_presets.cfg`. Ne jamais versionner les modèles `*.onnx`.

## Commandes

```bash
python3 scripts/fetch.py [dev models compare windows]   # dépendances épinglées dans scripts/dependencies.json
.venv/bin/python scripts/build.py [--platform windows] [--release]
.venv/bin/python scripts/test.py                        # tout : Python, sprites, C++, Godot
.venv/bin/python scripts/export.py windows|linux        # build/export/*.zip
.venv/bin/python assets-src/build_sprites.py [--only NOM]  # sprites, avec Blender
.venv/bin/python assets-src/build_sounds.py             # bruitages, par synthèse
third_party/godot/Godot_v4.8-stable_linux.x86_64 --path game -- [--mode=keyboard|gamepad|motion] [--bench=10] [--cpu] [--diagnostics] [--gallery]
```

`--mode=motion` et `--diagnostics` allument la webcam de l'utilisateur, comme un lancement sans option si ce mode est sauvegardé : le prévenir, et ne jamais enregistrer ni regarder ses images sans son accord.

## Pièges

**Godot**
- `CameraServer` est une coquille vide sous Windows (`modules/camera/camera_win.cpp`, 4.8-stable).
- Une fenêtre masquée ou un écran en veille bloque le rendu : pour une capture ou une mesure automatique, ajouter `--disable-vsync`.
- Ne pas nommer une énumération ou une classe comme une classe native (`Control`…) : l'erreur affichée désigne un autre fichier.

**Jeu**
- Caps en degrés, positifs vers la droite, et y vers le bas : c'est l'inverse de la version Kotlin.
- `Battle` (`game/combat/`) contient toutes les règles, en unités de l'ancien jeu, sans nœud ni affichage. `play.gd` écoute ses signaux pour les effets et les sons.
- Terrain deux fois plus petit que l'ancien : portées et boulets ennemis réduits (`Weapon.ARENA_SCALE`). Après un changement d'équilibrage, vérifier `test_simulated_games`.
- `PlayerInput.read_axis()` est la seule entrée du jeu. Tests sans webcam : `game/tests/fake_tracker.gd` remplace `PoseTracker`.

**InstantHMR**
- Livrer seulement `medium-commercial` (ou ses variantes fit). `nano`, `tiny`, `small` et `medium` sont non commerciaux.
- Le réseau ne donne pas les points 3D : ils viennent de `mhr-body.onnx`. Ne demander que la sortie `joints_3d`, pas le maillage.
- Ne pas reprendre le prétraitement Kotlin (224 px, ancien modèle). Lire `image_size` dans les métadonnées et suivre `instanthmr/inference.py` pour le découpage et `cliff_cond`.
- Modèle retenu : `medium-commercial` sans fit, sur GPU par défaut, processeur en secours (`--cpu`). Les variantes fit n'apportent pas de gain net et sont bruitées sur GPU. Mesures : README.
- `scripts/pose_reference.py` est la référence ; le C++ doit donner le même résultat (testé).

**Extension et bibliothèques**
- Sous Windows, garder `--no-gc-sections` : sinon llvm-mingw supprime l'enregistrement des classes Godot (« Cannot find instance binding callbacks »). `build.py` le vérifie.
- SDL3 n'active la caméra que si son sous-système vidéo est compilé (`build.py` le vérifie).
- ONNX Runtime se charge par chemin absolu : sous Windows, `System32` peut contenir un autre `onnxruntime.dll`.
- ONNX Runtime et le plugin WebGPU exigent le redistribuable Visual C++ sous Windows. À installer par Steam.
- Le plugin WebGPU n'accepte qu'un périphérique et choisit lui-même la carte.
- La webcam de ce PC livre 18 images/s au lieu de 30 (constaté le soir, aussi avec ffmpeg) : ce n'est pas un défaut du code.

**Blender 5.0.1**
- `bpy.ops.import_scene.fbx` plante : utiliser `bpy.ops.wm.fbx_import`.
- Placer les pièces d'après les prefabs Unity (`assets-src/catalog.json`), pas d'après le FBX seul : le brûlot et les voiles y sont décalés, tournés ou redimensionnés.
- Les modèles font parfois quelques millimètres : garder la caméra loin et `clip_start` petit, sinon l'image est vide.

**Sprites**
- Vue 3/4 pour tout, choix de l'utilisateur. Ne jamais faire pivoter une image 3/4 de plus d'un demi-pas : passer par `SpriteCatalog.set_heading`.
- Image 0 : proue vers le haut ; les suivantes tournent dans le sens inverse des aiguilles d'une montre. Le centre de l'image est la position dans le jeu (`origin` pour le joueur).
- Tout fichier ajouté dans `game/assets` doit figurer dans `ASSETS.md` (testé). Activer les mipmaps dans son `.import`.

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
- Tout ce qui servait est porté (étape 4) : mouvement, sillage, mer, pilotage par le corps, halo, textes, polices et pictos. À consulter en cas de doute sur un réglage.
- Réglages du rendu et du pilotage expliqués dans son `README.md`. Ses choix de plateforme (Android, « pas Steam ») ne valent pas ici.
