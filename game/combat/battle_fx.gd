class_name BattleFx
extends Node2D
## Boulets, flammes, gerbes et explosions, au-dessus des bateaux. Repère de Battle, mis à l'échelle.

const BALL := Color(0.09, 0.08, 0.1)
const PLAYER_RIM := Color(1.0, 0.97, 0.85)
const ENEMY_RIM := Color(1.0, 0.35, 0.15) ## Les boulets à éviter se distinguent.
const FLAME := Color(1.0, 0.55, 0.12)
const TRAIL_RATE := 25.0

var water := FoamParticles.new(512)
var fire := FoamParticles.new(512)

var _shells: Array[Shell] = []
var _water_view: FoamView
var _fire_view: FoamView


func _ready() -> void:
	water.size_start = 0.5
	water.ease_out = true
	fire.size_start = 0.4
	fire.ease_out = true
	fire.spin = 90.0
	# Taches douces : une plaque d'écume isolée montrerait ses rayures.
	_water_view = FoamView.new(water, Color(BoatWake.TINT, 0.22), BoatWake.FORESHORTENING)
	_fire_view = FoamView.new(fire, Color(1.0, 0.45, 0.12, 0.6), 1.0)
	_water_view.texture = _soft_spot()
	_fire_view.texture = _water_view.texture
	_water_view.show_behind_parent = true
	_fire_view.show_behind_parent = true
	add_child(_water_view)
	add_child(_fire_view)


func refresh(battle: Battle, delta: float, sea_speed: float) -> void:
	for enemy in battle.enemies:
		if enemy.surfaced() and randf() < TRAIL_RATE * delta:
			water.burst(1, enemy.position - enemy.velocity.normalized() * 0.6, 1.2, 0.7, {"spread": 0.25})
	water.update(delta, Vector2(0.0, sea_speed))
	fire.update(delta, Vector2(0.0, sea_speed))
	_water_view.refresh()
	_fire_view.refresh()
	_shells = battle.shells
	queue_redraw()


func clear() -> void:
	water.clear()
	fire.clear()
	_shells = []


func muzzle(at: Vector2) -> void:
	fire.burst(4, at, 0.2, 0.45, {"spread": 0.1, "radial_speed": 0.8})


func hit(at: Vector2) -> void:
	fire.burst(10, at, 0.35, 0.6, {"spread": 0.15, "radial_speed": 1.2})


func splash(at: Vector2) -> void:
	water.burst(8, at, 0.5, 0.5, {"spread": 0.1, "radial_speed": 0.7, "squash": BoatWake.FORESHORTENING})


func explode(at: Vector2) -> void:
	fire.burst(50, at, 0.7, 1.3, {"spread": 0.4, "radial_speed": 1.8})
	water.burst(30, at, 1.0, 1.0, {"spread": 0.6, "radial_speed": 1.5, "squash": BoatWake.FORESHORTENING})


func sink(at: Vector2) -> void:
	hit(at)
	water.burst(30, at, 1.2, 0.9, {"spread": 0.6, "radial_speed": 0.5, "squash": BoatWake.FORESHORTENING})


static func _soft_spot() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var spot := GradientTexture2D.new()
	spot.gradient = gradient
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(0.5, 0.5)
	spot.fill_to = Vector2(1.0, 0.5)
	return spot


func _draw() -> void:
	for shell in _shells:
		if shell.weapon.flame:
			var burnt := 1.0 - shell.left / shell.weapon.reach
			draw_circle(shell.position, lerpf(0.08, 0.28, burnt), Color(FLAME, lerpf(0.9, 0.15, burnt)), true, -1.0, false)
			continue
		draw_circle(shell.position, Shell.RADIUS + 0.05, PLAYER_RIM if shell.from_player else ENEMY_RIM)
		draw_circle(shell.position, Shell.RADIUS, BALL)
