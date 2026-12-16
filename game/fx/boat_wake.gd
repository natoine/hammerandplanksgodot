class_name BoatWake
extends Node2D
## Écume autour du bateau, portée de BoatWake.kt : sillage qui reste sur l'eau et gerbes à la proue, avec les débits
## de l'ancien jeu (TrailAnim). Caps en degrés, positifs vers la droite ; y vers le bas.

## Bateau de 2,5 unités de l'ancien jeu, qui occupe 60 % du côté de son image.
const OLD_BOAT_LENGTH := 2.5
const BOAT_LENGTH := 0.6
## Raccourci vertical de la vue 3/4 : cos 35°.
const FORESHORTENING := 0.82
## Ligne de flottaison, en fraction du côté de l'image : 0,146 sous son centre, moins les 35 pixels sur 512 déjà
## comptés dans l'origine du sprite du joueur.
const WATERLINE := 0.146 - 35.0 / 512.0
const TINT := Color(0.71, 1.0, 1.0)

const TRAIL_LIFE := 1.5
const TRAIL_SIZE := 0.8
const TRAIL_RADIUS := 0.45
const TRAIL_ALONG := 0.176 / OLD_BOAT_LENGTH * BOAT_LENGTH
const TRAIL_OPACITY := 0.25
const SPLASH_LIFE := 0.5
const SPLASH_SIZE := 0.5
const SPLASH_SPEED := 0.5
const SPLASH_RADIUS := 0.5
const SPLASH_ALONG := 0.712 / OLD_BOAT_LENGTH * BOAT_LENGTH
const SPLASH_OPACITY := 0.25
const BURST_COUNT := 50
## Vitesse d'avance qui règle les débits, quel que soit le défilement réel : le sillage reste continu.
const REFERENCE_SPEED := 2.0

var trail: FoamParticles
var splash: FoamParticles

var _since_burst := 0.0
var _trail_view: FoamView
var _splash_view: FoamView


func _init(random := RandomNumberGenerator.new()) -> void:
	trail = FoamParticles.new(512, random)
	trail.opaque_until = 0.29
	trail.size_start = 0.46
	trail.ease_out = true
	splash = FoamParticles.new(1024, random)
	splash.opaque_until = 0.34
	splash.size_end = 0.0
	splash.spin = -45.0


func _ready() -> void:
	_trail_view = FoamView.new(trail, Color(TINT, TRAIL_OPACITY))
	_splash_view = FoamView.new(splash, Color(TINT, SPLASH_OPACITY))
	add_child(_trail_view)
	add_child(_splash_view)


## Vitesse dans les unités de l'ancien jeu, pour un bateau dont l'image mesure `boat_size` pixels de côté.
static func old_game_speed(velocity: Vector2, boat_size: float) -> float:
	return velocity.length() / unit(boat_size)


## Pixels par unité de l'ancien jeu.
static func unit(boat_size: float) -> float:
	return BOAT_LENGTH * boat_size / OLD_BOAT_LENGTH


## Point de la flottaison à la distance `along` du centre, vers la proue, en fraction de `boat_size`.
static func hull_point(heading: float, boat_size: float, along: float) -> Vector2:
	return (direction(heading) * along + Vector2(0.0, WATERLINE)) * boat_size


static func direction(heading: float) -> Vector2:
	var angle := deg_to_rad(heading)
	return Vector2(sin(angle), -cos(angle) * FORESHORTENING)


## Vers tribord, à l'écran.
static func beam(heading: float) -> Vector2:
	var angle := deg_to_rad(heading)
	return Vector2(cos(angle), sin(angle) * FORESHORTENING)


## `boat` : position du bateau ; `lateral_speed` et `sea_speed` en pixels par seconde.
func advance(delta: float, boat: Vector2, boat_size: float, heading: float, lateral_speed: float, sea_speed: float) -> void:
	var px := unit(boat_size)
	var speed := old_game_speed(Vector2(lateral_speed, REFERENCE_SPEED * px), boat_size)

	trail.emit(delta, maxf(100.0 * speed, 10.0), boat + hull_point(heading, boat_size, TRAIL_ALONG), TRAIL_LIFE,
			TRAIL_SIZE * px, {"line": beam(heading) * TRAIL_RADIUS * px})
	trail.update(delta, Vector2(0.0, sea_speed))

	# Les gerbes suivent le bateau : positions relatives.
	var bow := hull_point(heading, boat_size, SPLASH_ALONG)
	var shape := {"spread": SPLASH_RADIUS * px, "radial_speed": SPLASH_SPEED * px, "squash": FORESHORTENING, "rotation": -20.0}
	splash.emit(delta, maxf(400.0 * speed, 20.0), bow, SPLASH_LIFE, SPLASH_SIZE * px, shape)
	_since_burst += delta
	if _since_burst > 1.0 / (1.0 + 5.0 * speed):
		_since_burst = 0.0
		splash.burst(BURST_COUNT, bow, SPLASH_LIFE, SPLASH_SIZE * px, shape)
	splash.update(delta)

	if is_node_ready():
		_splash_view.position = boat
		_trail_view.refresh()
		_splash_view.refresh()


func clear() -> void:
	trail.clear()
	splash.clear()
	_since_burst = 0.0
