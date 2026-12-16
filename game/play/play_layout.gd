class_name PlayLayout
## Dimensions et animations de l'écran de jeu, en fonctions pures. Portées de LaunchLayout.kt et LaunchAnimation.kt,
## avec un couloir central et un bateau plus petit, pour laisser la place aux ennemis.

## Le bateau mesure 1/6 de la hauteur de l'écran.
const BOAT_LENGTH := 1.0 / 6.0
## Hauteur du bateau à l'écran, depuis le haut.
const BOAT_Y := 0.74
## Largeur de la coque, en fraction du côté de son image.
const HULL_WIDTH := 0.3
const MARGIN := 0.05
## Unités de l'ancien jeu par seconde, comme la version Kotlin : 0,4 longueur de bateau par seconde.
const SEA_SPEED := 1.0
const BOB_PERIOD := 3.2
const BOB_AMPLITUDE := 0.015
const FADE_TIME := 1.2


## Largeur du couloir de jeu : la hauteur de l'écran, ou moins si la fenêtre est étroite.
static func corridor_width(view: Vector2) -> float:
	return minf(view.x, view.y)


## Côté de l'image du bateau, dont il occupe 60 %.
static func boat_size(view: Vector2) -> float:
	return corridor_width(view) * BOAT_LENGTH / BoatWake.BOAT_LENGTH


## Décalage maximal depuis le centre : la coque reste dans le couloir. Position de rail ±1 = ce décalage.
static func half_rail(view: Vector2) -> float:
	var width := corridor_width(view)
	return maxf(width * (0.5 - MARGIN) - boat_size(view) * HULL_WIDTH / 2.0, 0.0)


static func sea_speed(boat: float) -> float:
	return SEA_SPEED * BoatWake.unit(boat)


## Houle : décalage vertical du bateau.
static func bob(time: float, boat: float) -> float:
	return sin(TAU * time / BOB_PERIOD) * BOB_AMPLITUDE * boat


static func fade_in(time: float, delay := 0.0) -> float:
	return clampf((time - delay) / FADE_TIME, 0.0, 1.0)
