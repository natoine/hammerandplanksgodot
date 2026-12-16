class_name BodyTilt
extends RefCounted
## Inclinaison latérale du buste ou de la tête, mesurée en 3D. Portée de BodyTilt.kt.

enum Source { SHOULDERS, HEAD }

const LEFT_EAR := 3
const RIGHT_EAR := 4
const LEFT_SHOULDER := 5
const RIGHT_SHOULDER := 6
## Sous ce rapport, le joueur est de profil et l'angle n'est pas fiable.
const MIN_FRONTAL_RATIO := 0.5
## Au-delà, la mesure n'est pas plausible.
const MAX_DEG := 60.0


## Degrés, positifs quand le joueur penche vers sa droite ; NAN si la mesure n'est pas fiable.
## Axes caméra : x vers la droite de l'image, y vers le bas.
static func lateral_deg(joints_3d: PackedVector3Array, source := Source.SHOULDERS) -> float:
	if joints_3d.size() <= RIGHT_SHOULDER:
		return NAN
	var line := joints_3d[LEFT_EAR] - joints_3d[RIGHT_EAR] if source == Source.HEAD \
			else joints_3d[LEFT_SHOULDER] - joints_3d[RIGHT_SHOULDER]
	if not line.is_finite() or line.is_zero_approx() or line.x <= 0.0:
		return NAN
	var planar := Vector2(line.x, line.y)
	if planar.length() / line.length() < MIN_FRONTAL_RATIO:
		return NAN
	var tilt := -rad_to_deg(planar.angle())
	return tilt if absf(tilt) < MAX_DEG else NAN
