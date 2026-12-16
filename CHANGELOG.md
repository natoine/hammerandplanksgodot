# Changelog

Les modifications notables de ce projet sont documentées dans ce fichier.

Le format suit [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/) et le projet respecte le [versionnage sémantique](https://semver.org/lang/fr/).

## [Unreleased]

## [0.2.0] — 2026-12-16 — Sprites de l'ancien jeu

### Added

- 62 sprites en vue 3/4, à la même échelle : bateau du joueur, 6 bateaux ennemis et boss, mine, plateformes, icebergs, bonus, 20 récifs, mouette et requin. Ce qui tourne a 32 orientations.
- `assets-src/` : rendu automatique des modèles Unity avec Blender, placés comme dans leurs prefabs d'origine.
- Galerie des sprites dans Godot, en français et en anglais, et `SpriteCatalog` pour les poser et les orienter.
- `ASSETS.md` : origine, droits et état de chaque asset, vérifiés par un test.
- Texture de la mer et planche d'écume, reprises de la version Kotlin.

### Fixed

- `Obstacle_003_02.fbx` sortait vide : le modèle, minuscule, était trop près de la caméra du script.

### Journal des demandes

- `2026-12-16 | En tant que joueur, je veux retrouver les ennemis, bonus, récifs et animaux de l'ancien jeu, à la bonne échelle, afin de reconnaître son univers | assets-src/, game/assets/, game/sprites/, game/gallery/, game/i18n/texts.csv, game/tests/, scripts/test.py, ASSETS.md, README.md, CLAUDE.md, CHANGELOG.md`
- `2026-12-16 | En tant que joueur, je veux voir tous les objets en vue 3/4, comme mon bateau, afin de percevoir leur volume | assets-src/catalog.json, assets-src/blender/render_sprites.py`

## [0.1.1] — 2026-12-16 — Correction de la DLL Windows

### Fixed

- Windows : l'erreur « Cannot find instance binding callbacks for class 'Image' » se répétait à chaque image de la webcam. L'édition de liens supprimait l'enregistrement des classes Godot. La compilation échoue désormais si une classe manque.

### Notes

- Premier essai sous Windows (0.1.0, Dell G15 5530) : 21 poses/s sur processeur, 29 sur GPU, jeu à 120 images/s. Mesures dans le README.
- Correction confirmée sous Windows sur le même PC, sur processeur et sur GPU : plus aucune erreur, 21 et 31 poses/s.

### Journal des demandes

- `2026-12-16 | En tant que développeur, je veux que la version Windows tourne sans erreur et que ses mesures soient notées afin de clore l'étape des risques | extension/SConstruct, scripts/build.py, scripts/tests/test_build.py, game/project.godot, README.md, CLAUDE.md, CHANGELOG.md`

## [0.1.0] — 2026-12-15 — Webcam et pose dans Godot

### Added

- Écran de contrôle : webcam en miroir, squelette, inclinaison du buste, cadences et délais, en français et en anglais. Option `--bench` pour des mesures automatiques.
- Extension C++ `PoseTracker` : webcam par SDL3 et InstantHMR par ONNX Runtime, sur deux threads séparés ; processeur ou GPU (WebGPU), avec repli sur le processeur.
- `BodyTilt` et `OneEuroFilter`, portés de la version Kotlin avec leurs tests.
- Scripts : téléchargement vérifié par SHA-256, compilation Linux et Windows, export avec modèles et licences, tests, comparaison des modèles.
- Modèle retenu : `medium-commercial`, sans variante fit, sur processeur par défaut (mesures dans le README).

### Notes

- La version Windows est compilée et exportée, mais n'a pas été essayée.
- La pose plafonne à 18 Hz sur le PC de développement, car la webcam ne livre que 18 images/s.

### Documents

- `README.md` : vision, état du projet, décisions, architecture prévue, feuille de route, assets et licences.
- `CLAUDE.md` : règles de travail, conventions, pièges connus, emplacement des sources à reprendre.
- `.gitignore` pour Godot, l'extension C++, les modèles de pose et les rendus Blender.

### Journal des demandes

- `2026-12-15 | En tant que développeur, je veux des documents de départ clairs afin de porter Hammer and Planks sur PC avec Godot, étape par étape | README.md, CLAUDE.md, .gitignore, CHANGELOG.md`
- `2026-12-15 | En tant que développeur, je veux que les règles globales utiles figurent dans le CLAUDE.md du projet afin qu'elles s'appliquent aussi hors de ma machine | CLAUDE.md, CHANGELOG.md`
- `2026-12-15 | En tant que développeur, je veux vérifier que la webcam et la pose fonctionnent dans Godot, assez vite et de façon stable, avant de construire le jeu | extension/, game/, scripts/, .gitignore, README.md, CLAUDE.md, CHANGELOG.md`
