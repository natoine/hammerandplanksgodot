class_name FoamParticles
extends RefCounted
## Particules d'écume, portées de FoamParticles.kt : positions en pixels, sans dessin. Nombre borné ; quand tout est
## pris, la plus ancienne est recyclée. Tableaux plats et anneau, pour rester rapide avec un millier de particules.

var capacity: int
var opaque_until := 0.3 ## Part de la vie pleinement opaque, avant l'effacement.
var size_start := 1.0 ## Taille au début et à la fin de la vie, en fraction de la taille tirée.
var size_end := 1.0
var ease_out := false ## La taille change vite, puis ralentit.
var spin := 0.0 ## Degrés par seconde.

var positions := PackedVector2Array()
var velocities := PackedVector2Array()
var ages := PackedFloat32Array()
var lives := PackedFloat32Array() ## 0 : emplacement libre.
var sizes := PackedFloat32Array()
var rotations := PackedFloat32Array() ## Degrés, à la naissance.
var flips := PackedVector2Array() ## Plaque retournée au hasard : ±1 par axe.

var _random: RandomNumberGenerator
var _next := 0
var _debt := 0.0


func _init(p_capacity: int, random := RandomNumberGenerator.new()) -> void:
	assert(p_capacity > 0)
	capacity = p_capacity
	_random = random
	positions.resize(capacity)
	velocities.resize(capacity)
	ages.resize(capacity)
	lives.resize(capacity)
	sizes.resize(capacity)
	rotations.resize(capacity)
	flips.resize(capacity)


func alive_count() -> int:
	return capacity - lives.count(0.0)


## Émission continue : la fraction de particule est reportée. Clés de `shape` : voir burst().
func emit(delta: float, rate: float, origin: Vector2, life: float, size: float, shape := {}) -> void:
	_debt += maxf(rate * delta, 0.0)
	var count := int(_debt)
	_debt -= count
	burst(count, origin, life, size, shape)


## `shape` : line (demi-segment où naissent les particules), spread (rayon du disque), squash (écrasement vertical),
## radial_speed (vitesse qui écarte du centre), velocity, rotation.
func burst(count: int, origin: Vector2, life: float, size: float, shape := {}) -> void:
	assert(life > 0.0 and size > 0.0)
	var line: Vector2 = shape.get("line", Vector2.ZERO)
	var velocity: Vector2 = shape.get("velocity", Vector2.ZERO)
	var spread: float = shape.get("spread", 0.0)
	var radial_speed: float = shape.get("radial_speed", 0.0)
	var rotation: float = shape.get("rotation", 0.0)
	var flatten := Vector2(1.0, shape.get("squash", 1.0))
	for n in count:
		var i := _next
		_next = (_next + 1) % capacity
		var direction := Vector2.from_angle(_random.randf() * TAU) * flatten
		positions[i] = origin + direction * spread * sqrt(_random.randf()) + line * _random.randf_range(-1.0, 1.0)
		velocities[i] = velocity + direction * radial_speed
		ages[i] = 0.0
		lives[i] = life * _random.randf_range(0.8, 1.2)
		sizes[i] = size * _random.randf_range(0.8, 1.2)
		rotations[i] = rotation
		flips[i] = Vector2(signf(_random.randf() - 0.5), signf(_random.randf() - 0.5))


## `drift` s'ajoute aux vitesses (défilement de la mer).
func update(delta: float, drift := Vector2.ZERO) -> void:
	for i in capacity:
		if lives[i] == 0.0:
			continue
		ages[i] += delta
		if ages[i] >= lives[i]:
			lives[i] = 0.0
		else:
			positions[i] += (velocities[i] + drift) * delta


func alpha_at(t: float) -> float:
	return clampf((1.0 - t) / (1.0 - opaque_until), 0.0, 1.0)


func scale_at(t: float) -> float:
	return lerpf(size_start, size_end, 1.0 - pow(1.0 - t, 3.0) if ease_out else t)


func rotation_of(i: int) -> float:
	return rotations[i] + spin * ages[i]


func clear() -> void:
	lives.fill(0.0)
	_debt = 0.0


## Tampon d'un MultiMesh 2D avec couleurs : particules vivantes tassées au début. Renvoie leur nombre.
func fill_buffer(buffer: PackedFloat32Array, tint: Color, squash: float) -> int:
	var n := 0
	for i in capacity:
		var life := lives[i]
		if life == 0.0:
			continue
		var t := ages[i] / life
		var side := sizes[i] * scale_at(t)
		var flip := flips[i]
		var angle := deg_to_rad(rotations[i] + spin * ages[i])
		var c := cos(angle)
		var s := sin(angle)
		var at := positions[i]
		var k := n * 12
		buffer[k] = c * side * flip.x
		buffer[k + 1] = -s * side * squash * flip.y
		buffer[k + 3] = at.x
		buffer[k + 4] = s * side * flip.x
		buffer[k + 5] = c * side * squash * flip.y
		buffer[k + 7] = at.y
		buffer[k + 8] = tint.r
		buffer[k + 9] = tint.g
		buffer[k + 10] = tint.b
		buffer[k + 11] = tint.a * alpha_at(t)
		n += 1
	return n
