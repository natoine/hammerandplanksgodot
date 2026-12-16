class_name FleetView
extends Node2D
## Affiche les bateaux ennemis et les objets flottants, sous le bateau du joueur. Repère de Battle, mis à l'échelle.

const SINK_TIME := 1.0
const UNDERWATER_ALPHA := 0.25 ## Le sous-marin se devine sous l'eau.

var _enemies := {} ## Enemy → Sprite2D
var _pickups := {} ## Pickup → Sprite2D
var _time := 0.0


func refresh(battle: Battle, delta: float) -> void:
	_time += delta
	for pickup in battle.pickups:
		if pickup not in _pickups:
			_pickups[pickup] = _add(pickup.sprite)
		var sprite: Sprite2D = _pickups[pickup]
		sprite.position = pickup.position + Vector2(0.0, 0.05 * sin(_time * 2.5 + pickup.position.x))
	for enemy in battle.enemies:
		if enemy not in _enemies:
			_enemies[enemy] = _add(enemy.kind)
		var sprite: Sprite2D = _enemies[enemy]
		sprite.position = enemy.position
		sprite.modulate.a = lerpf(1.0, UNDERWATER_ALPHA, enemy.depth)
		SpriteCatalog.set_heading(sprite, enemy.heading())
	_forget(_pickups, battle.pickups)
	_forget(_enemies, battle.enemies)


## À appeler quand un ennemi coule : son image s'enfonce au lieu de disparaître d'un coup.
func sink(enemy: Enemy) -> void:
	if enemy not in _enemies:
		return
	var sprite: Sprite2D = _enemies[enemy]
	_enemies.erase(enemy)
	sink_sprite(sprite).tween_callback(sprite.queue_free)


## Animation d'un bateau qui coule, aussi utilisée pour celui du joueur.
static func sink_sprite(sprite: Sprite2D) -> Tween:
	var tween := sprite.create_tween()
	tween.tween_property(sprite, "modulate", Color(0.25, 0.5, 0.8, 0.0), SINK_TIME)
	return tween


func clear() -> void:
	for child in get_children():
		child.queue_free()
	_enemies.clear()
	_pickups.clear()


func _add(id: String) -> Sprite2D:
	var sprite := SpriteCatalog.create(id, 1.0)
	# Le nom sert à retrouver la planche : un parent par objet évite que Godot le renomme.
	var holder := Node2D.new()
	holder.add_child(sprite)
	add_child(holder)
	return sprite


func _forget(shown: Dictionary, alive: Array) -> void:
	for key: RefCounted in shown.keys():
		if key not in alive:
			(shown[key] as Sprite2D).get_parent().queue_free()
			shown.erase(key)
