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

## À savoir

- **Planches** : leur texture d'origine, `Bonus_planks.psd`, n'est pas dans le dépôt de l'ancien jeu. Ce dernier affichait d'ailleurs une pièce pour ce bonus. Choix à faire à l'étape 5.
- **Poses fixes** : voiles, mouette et requin ne sont pas animés.
- **Non repris** : canons, projectiles, digues et pontons, à voir à l'étape 5 ; `Recifs.fbx` et `Obstacle_005.fbx`.

## À ne pas publier

Absents de ce dépôt, et à remplacer ou à vérifier avant tout usage : `portrait_00.jpg` (trop proche du Captain Igloo), les polices d'origine (certaines appartiennent à Microsoft), `lightning_00.mp3` et `Main_Theme1.mp3` (droits inconnus), les images contenant du texte.
