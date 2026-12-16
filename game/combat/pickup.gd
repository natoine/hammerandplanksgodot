class_name Pickup
extends RefCounted
## Planches et tonneaux à ramasser, attirés par le bateau quand il passe près d'eux (AttractTowardsPlayer.cs).

const PLANKS := "planks"
const BARREL := "barrel"
const HEAL := 5
const SCORE := 10
const REACH := 5.0 * Weapon.ARENA_SCALE
const ATTRACTION := 10.0
const TAKEN_WITHIN := 0.6
const PLANK_VARIANTS := 9

var kind: String
var sprite: String
var position: Vector2


func _init(p_kind: String, at: Vector2, random: RandomNumberGenerator) -> void:
	kind = p_kind
	position = at
	sprite = "planks_%02d" % random.randi_range(1, PLANK_VARIANTS) if kind == PLANKS else kind


## Deux tiers de planches, un tiers de tonneaux (BonusSpawner.cs).
static func random_kind(random: RandomNumberGenerator) -> String:
	return PLANKS if random.randf() < 2.0 / 3.0 else BARREL


func update(delta: float, player: Vector2, attracted: bool, sea_speed: float) -> void:
	position.y += sea_speed * delta
	var distance := position.distance_to(player)
	if attracted and distance < REACH:
		position = position.move_toward(player, ATTRACTION * delta * REACH / maxf(distance, 0.1))


func taken_by(player: Vector2) -> bool:
	return position.distance_to(player) <= TAKEN_WITHIN
