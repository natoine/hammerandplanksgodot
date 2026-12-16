class_name Shell
extends RefCounted
## Boulet ou flamme en vol.

const RADIUS := 0.12

var position: Vector2
var velocity: Vector2
var left: float ## Distance restante avant de tomber à l'eau.
var weapon: Weapon
var from_player: bool


func _init(p_weapon: Weapon, from: Vector2, direction: Vector2, p_from_player: bool) -> void:
	weapon = p_weapon
	position = from
	velocity = direction.normalized() * weapon.speed
	left = weapon.reach
	from_player = p_from_player


## Avance et renvoie la position précédente : le trajet entier sert à tester l'impact, même à basse cadence.
func advance(delta: float) -> Vector2:
	var before := position
	position += velocity * delta
	left -= weapon.speed * delta
	return before
