class_name BoatMotion
extends RefCounted
## Déplacement latéral du bateau, porté de BoatMotion.kt. Position de rail : -1 au bord gauche, 1 au bord droit.
## Cap en degrés, positif vers la droite (comme SpriteCatalog).

enum Mode {
	MOMENTUM, ## Élan, par défaut : la poussée grandit, relâcher laisse glisser puis ramène au centre.
	POSITION, ## L'axe désigne un point du rail, comme dans l'ancien jeu.
	VELOCITY, ## L'axe donne une vitesse.
	FORCE, ## L'axe donne une accélération, sans frottement.
}

const MODE_NAMES: Array[String] = ["momentum", "position", "velocity", "force"]
## Ancien jeu : 6 unités/s sur un demi-rail de 16.
const MAX_SPEED := 6.0 / 16.0
const SMOOTH_TIME := 0.6
const MAX_HEADING := 45.0
const HEADING_SMOOTHING := 0.3
const HEADING_SNAP := 0.05
## Un grand écart de temps (jeu en pause) est borné pour éviter un saut.
const MAX_STEP := 0.1

var control: Mode
var speed_factor: float ## Dans [0, 1] : accessibilité et difficulté.
var momentum := MomentumTuning.new()
var position := 0.0
var velocity := 0.0 ## Demi-rails par seconde.
var heading := 0.0
var hold_time := 0.0 ## Élan : durée de poussée continue dans la même direction.

var _hold_direction := 0.0
var _position_damp := SmoothDamp.new(SMOOTH_TIME)
var _velocity_damp := SmoothDamp.new(SMOOTH_TIME)


func _init(p_control := Mode.MOMENTUM, p_speed_factor := 1.0) -> void:
	assert(p_speed_factor >= 0.0 and p_speed_factor <= 1.0)
	control = p_control
	speed_factor = p_speed_factor


func top_speed() -> float:
	return (momentum.max_speed if control == Mode.MOMENTUM else MAX_SPEED) * speed_factor


## Direction du mouvement composé de la vitesse latérale et d'une avancée égale à la vitesse de pointe.
func target_heading() -> float:
	var forward := top_speed()
	if velocity == 0.0 or forward == 0.0:
		return 0.0
	return clampf(rad_to_deg(atan2(velocity, forward)), -MAX_HEADING, MAX_HEADING)


func update(axis: float, delta: float) -> void:
	var dt := clampf(delta, 0.0, MAX_STEP)
	if dt == 0.0:
		return
	axis = clampf(axis, -1.0, 1.0)
	match control:
		Mode.MOMENTUM:
			_push(axis, dt)
			position += velocity * dt
		Mode.POSITION:
			_position_damp.velocity = velocity
			position = _position_damp.step(position, axis, top_speed(), dt)
			velocity = _position_damp.velocity
		Mode.VELOCITY:
			velocity = _velocity_damp.step(velocity, axis * top_speed(), INF, dt)
			position += velocity * dt
		Mode.FORCE:
			velocity = clampf(velocity + axis * MAX_SPEED * dt, -top_speed(), top_speed())
			position += velocity * dt
	# Pousser contre le bord arrête le bateau ; en mode élan, il rebondit s'il y arrive sans pousser.
	if absf(position) > 1.0:
		var edge := signf(position)
		position = edge
		if velocity * edge > 0.0:
			var bounce := momentum.bounce if control == Mode.MOMENTUM else 0.0
			velocity = 0.0 if axis * edge > 0.0 else -velocity * bounce
	_turn(dt)


func reset() -> void:
	position = 0.0
	velocity = 0.0
	heading = 0.0
	hold_time = 0.0
	_hold_direction = 0.0
	_position_damp.velocity = 0.0
	_velocity_damp.velocity = 0.0


func _push(axis: float, dt: float) -> void:
	var m := momentum
	var direction := 0.0 if absf(axis) < m.input_threshold else signf(axis)
	if direction != 0.0 and direction == _hold_direction:
		hold_time += dt
	else:
		hold_time = 0.0
		_hold_direction = direction
	if direction == 0.0:
		velocity = (velocity - m.centering * position * dt) * exp(-m.drag * dt)
		if velocity * position < 0.0: # retour vers le centre, plus lent que l'aller
			var cap := top_speed() * m.return_speed_ratio
			velocity = clampf(velocity, -cap, cap)
		if absf(velocity) < m.stop_speed and absf(position) < m.center_snap:
			velocity = 0.0
			position = 0.0
		return
	var accel := axis * m.base_accel * lerpf(1.0, m.boost, minf(hold_time / m.ramp_time, 1.0))
	if velocity * direction < 0.0: # contre-braquage
		accel *= m.counter_brake
		velocity *= exp(-m.drag * dt)
	velocity = clampf(velocity + accel * dt * speed_factor, -top_speed(), top_speed())


func _turn(dt: float) -> void:
	var target := target_heading()
	heading += (target - heading) * (1.0 - exp(-dt / HEADING_SMOOTHING))
	if target == 0.0 and absf(heading) < HEADING_SNAP:
		heading = 0.0
