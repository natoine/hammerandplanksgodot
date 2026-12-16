# Changelog

Les modifications notables de ce projet sont documentées dans ce fichier.

Le format suit [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/) et le projet respecte le [versionnage sémantique](https://semver.org/lang/fr/).

## [Unreleased]

## [0.5.0] — 2026-12-16 — Temps de jeu et pause

### Added

- Temps de jeu sous le score et sur l'écran de défaite. Il ne compte que le combat.
- Pause avec Espace ou le bouton Start. Avec le corps, la reprise passe par un décompte de 3 secondes, que l'on peut annuler.

### Journal des demandes

- `2026-12-16 | En tant que joueur, je veux voir depuis combien de temps je joue et mettre en pause avec Espace, afin de mesurer mes progrès et de souffler | game/combat/battle.gd, game/play/, game/i18n/texts.csv, game/tests/, game/project.godot, README.md, CHANGELOG.md`

## [0.4.0] — 2026-12-16 — Le combat

### Added

- Tir automatique des deux bords, qui anticipe le mouvement des cibles, un coup toutes les 1,25 s par bord.
- Trois ennemis de l'ancien jeu : skiff et ses boulets, sous-marin qui plonge et crache des flammes, kamikaze qui explose.
- État de la coque, score, planches qui réparent et tonneaux, attirés par le bateau.
- Vagues dans l'ordre des premiers combats du niveau 1 d'origine, puis de plus en plus grosses.
- Écran de défaite et nouvelle partie, au clavier, à la manette ou toute seule avec le corps.
- Neuf bruitages créés par `assets-src/build_sounds.py`, sans droits tiers.

### Changed

- Le titre s'efface après quelques secondes, quand le combat commence. Avec le corps, le combat attend la mesure de la posture.
- Par rapport à l'ancien jeu, portées réduites, boulets ennemis deux fois plus lents et tir ennemi qui anticipe plus ou moins : le terrain est deux fois plus petit.
- `--bench` mesure le jeu pendant un combat, avec un bateau invincible.

### Journal des demandes

- `2026-12-16 | En tant que joueur, je veux couler des ennemis, esquiver leurs tirs et réparer mon bateau, afin de me battre avec mon corps | game/combat/, game/audio/, game/play/, game/fx/, game/assets/sounds/, game/i18n/texts.csv, game/tests/, game/project.godot, assets-src/build_sounds.py, assets-src/tests/test_sounds.py, ASSETS.md, README.md, CLAUDE.md, CHANGELOG.md`

## [0.3.1] — 2026-12-16 — Pose sur la carte graphique

### Changed

- La pose est calculée sur la carte graphique par défaut, dans le jeu et l'écran de contrôle, avec retour au processeur si elle ne démarre pas. Sur le Dell G15 5530 (i5-13450HX, RTX 3050 6 Go), `medium-commercial` passe de 24 à 31 poses/s et le délai de 63 à 30 ms.

### Added

- Option `--cpu`, pour forcer le processeur. `mesures.bat` l'utilise.

### Journal des demandes

- `2026-12-16 | En tant que joueur, je veux que le bateau suive mon corps sans retard, afin de piloter avec précision | game/input/game_options.gd, game/diagnostics/pose_diagnostics.gd, game/pose/pose_paths.gd, game/tests/, scripts/export.py, game/project.godot, README.md, CLAUDE.md, CHANGELOG.md`

## [0.3.0] — 2026-12-16 — Le bateau se pilote

### Added

- Écran de jeu : le bateau se dirige sur la mer animée, dans un couloir central, avec le rendu de la version Kotlin 0.13.0 (vagues, écume, sillage, houle).
- Trois modes de pilotage, clavier, manette et corps, qui donnent la même entrée au jeu. Tab ou un clic sur le badge en change, et le choix est sauvegardé.
- Pilotage par le corps : mesure de la posture droite au démarrage ou avec R, inclinaison du buste ou de la tête, retour caméra en miroir avec un halo autour du joueur. La webcam ne s'allume que dans ce mode.
- Mouvement avec élan, et modes position, vitesse et force de l'ancien jeu (`--control`).
- Messages en français et en anglais : chargement, calibration, caméra absente ou refusée, manette non détectée, modèle absent.
- Polices Pirata One et Nunito, pictos Material Icons, avec leurs licences dans le jeu exporté.

### Changed

- Le jeu s'ouvre sur l'écran de jeu. L'écran de contrôle et la galerie s'ouvrent avec `--diagnostics` et `--gallery`.
- `--bench` et `mesures.bat` mesurent le jeu, avec son rendu et le temps passé sur le GPU.

### Journal des demandes

- `2026-12-16 | En tant que joueur, je veux piloter mon bateau sur la mer au clavier, à la manette ou avec mon corps, afin de retrouver les sensations de la version Kotlin | game/main.*, game/play/, game/input/, game/boat/, game/pose/, game/sea/, game/fx/, game/diagnostics/, game/assets/fonts/, game/assets/ui/, game/i18n/texts.csv, game/tests/, game/project.godot, scripts/export.py, ASSETS.md, README.md, CLAUDE.md, CHANGELOG.md`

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
