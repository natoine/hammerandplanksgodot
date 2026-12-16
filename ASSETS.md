# Inventaire des assets

Origine, droits et état de chaque fichier de `game/assets`. Un test vérifie que cette liste est complète.

**Droits.** Les éléments de l'ancien jeu Unity appartiennent à NaturalPad, qui en a confirmé la réutilisation. Ceux de la version Kotlin en sont issus. Ce dépôt n'a pas encore de licence : sans autorisation de NaturalPad, ces fichiers ne sont pas réutilisables ailleurs.

## Sprites

Rendus en vue 3/4 (caméra inclinée de 35°) par `assets-src/build_sprites.py`, d'après les modèles 3D de `HammerAndPlanks/Assets/GameplayObjects`. Positions, échelles et textures viennent des prefabs Unity ; elles sont notées dans `assets-src/catalog.json`.

| Fichier | Contenu | Images | Source |
|---|---|---|---|
| `game/assets/sprites/player.png` | Bateau du joueur | 32 | Sprites de la version Kotlin 0.13.0, repris tels quels |
| `game/assets/sprites/skiff.png` | Skiff | 32 | `Enemies/Skiff` |
| `game/assets/sprites/kamikaze.png` | Radeau kamikaze | 32 | `Enemies/Kamikaze`, `Enemies/Addon_002.fbx` |
| `game/assets/sprites/fireship.png` | Brûlot | 32 | `Enemies/Fireship`, éclairci (× 1,7) car ses textures sont très sombres |
| `game/assets/sprites/merchant.png` | Navire marchand | 32 | `Enemies/Merchant` |
| `game/assets/sprites/submarine.png` | Sous-marin | 32 | `Enemies/Submarine` |
| `game/assets/sprites/boss.png` | Boss du niveau 1 | 32 | `Enemies/Boss` |
| `game/assets/sprites/mine.png` | Mine | 1 | `Enemies/Mine` |
| `game/assets/sprites/platform_*.png` | Plateformes, avec et sans feuillage | 1 chacune | `Enemies/Platform` |
| `game/assets/sprites/iceberg_*.png` | 6 icebergs en 3 tailles | 1 chacun | `Enemies/Iceberg` |
| `game/assets/sprites/barrel.png` | Tonneau | 1 | `Bonuses/Barrel_001.fbx` |
| `game/assets/sprites/treasure.png` | Trésor | 1 | `Bonuses/Treasure_001.fbx` |
| `game/assets/sprites/coin.png` | Pièce qui tourne | 32 | `Bonuses/Bonus_piece.fbx` |
| `game/assets/sprites/planks_*.png` | 9 tas de planches | 1 chacun | `Bonuses/Resources/PlanksModels`, en couleur unie |
| `game/assets/sprites/reef_*.png` | 20 récifs | 1 chacun | `Obstacles/Obstacle_003_*.fbx` |
| `game/assets/sprites/seagull.png` | Mouette | 32 | `Critters/Element_mouette.fbx` |
| `game/assets/sprites/shark.png` | Requin, vu à travers l'eau | 32 | `Critters/Element_shark.fbx` |
| `game/assets/sprites/sprites.json` | Taille, échelle et nombre d'images de chaque planche | – | Généré |

## Mer

| Fichier | Contenu | Source |
|---|---|---|
| `game/assets/sea/sea.jpg` | Texture de la mer | Version Kotlin, d'après l'ancien jeu |
| `game/assets/sea/foam.png` | Planche d'écume | Version Kotlin, d'après `FX_boat_splash_sheet_trim.png` |

## Bruitages

Créés par synthèse avec `assets-src/build_sounds.py` (bruit filtré et sinus), sans aucun enregistrement : pas de droits tiers. Ils remplacent ceux de l'ancien jeu, dont l'origine n'est indiquée nulle part, ni dans les fichiers ni dans l'historique git.

| Fichier | Contenu |
|---|---|
| `game/assets/sounds/cannon.wav` | Coup de canon |
| `game/assets/sounds/hit.wav` | Boulet sur une coque |
| `game/assets/sounds/miss.wav` | Boulet à l'eau |
| `game/assets/sounds/explosion.wav` | Explosion du kamikaze |
| `game/assets/sounds/crash.wav` | Abordage |
| `game/assets/sounds/sink.wav` | Bateau qui coule |
| `game/assets/sounds/flame.wav` | Lance-flammes |
| `game/assets/sounds/repair.wav` | Planches ramassées |
| `game/assets/sounds/pickup.wav` | Tonneau ramassé |

## Polices et pictos

Repris de la version Kotlin. Les licences accompagnent le jeu exporté.

| Fichier | Contenu | Licence |
|---|---|---|
| `game/assets/fonts/PirataOne-Regular.ttf` | Titre | SIL Open Font License, `game/assets/fonts/PirataOne-OFL.txt` |
| `game/assets/fonts/Nunito.ttf` | Textes | SIL Open Font License, `game/assets/fonts/Nunito-OFL.txt` |
| `game/assets/fonts/nunito.tres` | Nunito en graisse 600, plus lisible sur la mer | Réglage du projet |
| `game/assets/ui/input_*.png` | Pictos clavier, manette, manette absente et caméra, rendus depuis Material Icons (Google) | Apache 2.0, `game/assets/ui/MaterialIcons-LICENSE.txt` |
| `game/assets/ui/camera_off.png` | Picto caméra absente, même source | Apache 2.0 |

## À savoir

- **Planches** : leur texture d'origine, `Bonus_planks.psd`, n'est pas dans le dépôt de l'ancien jeu. Ce dernier affichait d'ailleurs une pièce pour ce bonus. Le jeu garde nos planches en couleur unie, plus parlantes.
- **Poses fixes** : voiles, mouette et requin ne sont pas animés.
- **Dessinés par le code** : boulets, flammes et explosions.
- **Non repris** : canons, invisibles à cette taille ; digues et pontons, à voir avec le parcours ; `Recifs.fbx` et `Obstacle_005.fbx`.

## À ne pas publier

Absents de ce dépôt, et à remplacer ou à vérifier avant tout usage : `portrait_00.jpg` (trop proche du Captain Igloo), les polices d'origine (certaines appartiennent à Microsoft), `lightning_00.mp3` et `Main_Theme1.mp3` (droits inconnus), les autres sons de l'ancien jeu (origine inconnue), les images contenant du texte.
