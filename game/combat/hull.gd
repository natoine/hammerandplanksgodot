class_name Hull
## Géométrie des coques et de la visée, en fonctions pures. Une coque est un segment épais, orienté par son cap.
## Caps en degrés, positifs vers la droite ; y vers le bas.

## Les canons de bord ne tirent ni droit devant ni droit derrière (AutoAim.aimAngleThreshold).
const BLIND_ANGLE := 15.0


static func forward(heading: float) -> Vector2:
	return Vector2.UP.rotated(deg_to_rad(heading))


static func starboard(heading: float) -> Vector2:
	return Vector2.RIGHT.rotated(deg_to_rad(heading))


static func heading_of(direction: Vector2) -> float:
	return rad_to_deg(Vector2.UP.angle_to(direction))


## Extrémités du segment d'une coque.
static func ends(at: Vector2, heading: float, half_length: float) -> PackedVector2Array:
	var along := forward(heading) * half_length
	return [at - along, at + along]


## Distance entre deux segments donnés par leurs extrémités.
static func gap(a: PackedVector2Array, b: PackedVector2Array) -> float:
	var nearest := Geometry2D.get_closest_points_between_segments(a[0], a[1], b[0], b[1])
	return nearest[0].distance_to(nearest[1])


## Bord d'où tirer sur une cible : -1 à bâbord, 1 à tribord, 0 si elle est dans un angle mort.
static func side_of(from: Vector2, heading: float, target: Vector2) -> int:
	var direction := from.direction_to(target)
	if direction == Vector2.ZERO or absf(direction.dot(forward(heading))) > cos(deg_to_rad(BLIND_ANGLE)):
		return 0
	return 1 if direction.dot(starboard(heading)) > 0.0 else -1


## Direction de tir pour toucher une cible mobile. Vise sa position actuelle si elle va trop vite pour être rattrapée.
static func lead(from: Vector2, target: Vector2, velocity: Vector2, speed: float) -> Vector2:
	var offset := target - from
	var a := speed * speed - velocity.length_squared()
	var b := offset.dot(velocity)
	if a <= 0.0:
		return offset.normalized()
	var time := (b + sqrt(b * b + a * offset.length_squared())) / a
	return (offset + velocity * time).normalized()
