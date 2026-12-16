class_name Enemy
extends RefCounted
## Bateau ennemi : statistiques et déplacement. Statistiques d'UpdateEnemySettings.cs.

## Dégâts à l'abordage : `ram`. Le kamikaze explose (BombBlast.prefab : 30). Butin, quand il est coulé par le joueur :
## `planks`, plus `bonuses` tirés au hasard.
const KINDS := {
	"skiff": {"speed": 1.5, "life": 20, "ram": 20, "score": 50, "planks": 2, "bonuses": 0, "half_length": 0.8, "radius": 0.4},
	"kamikaze": {"speed": 2.5, "life": 10, "ram": 30, "score": 50, "planks": 1, "bonuses": 1, "half_length": 0.35, "radius": 0.4},
	"submarine": {"speed": 1.5, "life": 10, "ram": 10, "score": 50, "planks": 1, "bonuses": 3, "half_length": 0.7, "radius": 0.4},
}
const THINK_INTERVAL := 1.0
const ACCELERATION := 2.5
## Plongée du sous-marin (DivePeriodically.cs) : descendre, rester sous l'eau, remonter, rester en surface.
const DIVE_TIMES: Array[float] = [1.0, 3.0, 1.0, 3.0]

var kind: String
var stats: Dictionary
var weapon: Weapon ## Null : sans arme.
var position: Vector2
var velocity: Vector2
var life: int
var cooldown := 0.0
var depth := 0.0 ## 0 en surface, 1 sous l'eau.

var _age := 0.0
var _think := 0.0
var _direction := Vector2.DOWN


func _init(p_kind: String, at: Vector2) -> void:
	assert(p_kind in KINDS)
	kind = p_kind
	stats = KINDS[kind]
	position = at
	velocity = Vector2.DOWN * float(stats.speed)
	life = stats.life
	match kind:
		"skiff":
			weapon = Weapon.enemy_cannon
			cooldown = weapon.reload / 2.0
		"submarine":
			weapon = Weapon.flamethrower


func heading() -> float:
	return Hull.heading_of(velocity)


## Sous l'eau, il ne peut ni tirer, ni être touché, ni aborder.
func surfaced() -> bool:
	return depth == 0.0


func ends() -> PackedVector2Array:
	return Hull.ends(position, heading(), stats.half_length)


## `half_width` : demi-largeur du couloir où il reste.
func update(delta: float, player: Vector2, half_width: float, random: RandomNumberGenerator) -> void:
	_age += delta
	_think -= delta
	if _think <= 0.0:
		_think = THINK_INTERVAL * random.randf_range(0.9, 1.1)
		_direction = _choose_direction(player, half_width, random)
	velocity = velocity.move_toward(_direction * float(stats.speed), ACCELERATION * delta)
	position += velocity * delta
	if kind == "submarine":
		depth = depth_at(_age)


## Le kamikaze vise le joueur, sans faire demi-tour. Les autres descendent en déviant un peu.
func _choose_direction(player: Vector2, half_width: float, random: RandomNumberGenerator) -> Vector2:
	var goal := Vector2(clampf(position.x + random.randfn(), -half_width, half_width), position.y + 3.0)
	if kind == "kamikaze":
		if position.y > player.y - 1.0:
			return _direction
		goal = player
	return position.direction_to(goal)


static func depth_at(age: float) -> float:
	var t := fposmod(age, 8.0)
	if t < DIVE_TIMES[0]:
		return t / DIVE_TIMES[0]
	t -= DIVE_TIMES[0]
	if t < DIVE_TIMES[1]:
		return 1.0
	t -= DIVE_TIMES[1]
	return maxf(1.0 - t / DIVE_TIMES[2], 0.0)
