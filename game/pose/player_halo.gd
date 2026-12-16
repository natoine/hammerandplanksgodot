class_name PlayerHalo
## Silhouette approchée du joueur suivi, pour l'entourer d'un halo dans le retour caméra. Portée de PlayerHalo.kt :
## des capsules posées sur les articulations du haut du corps, dimensionnées sur la largeur des épaules.

const COUNT := 8
## Épaisseur du halo, en fraction de la largeur des épaules.
const WIDTH := 0.1
## Épaules plus proches, en pixels de l'image : pose inexploitable (joueur trop loin ou de profil).
const MIN_SHOULDERS := 8.0

const NOSE := 0
const LEFT_EAR := 3
const RIGHT_EAR := 4
const LEFT_SHOULDER := 5
const RIGHT_SHOULDER := 6
const LEFT_ELBOW := 7
const RIGHT_ELBOW := 8
const LEFT_HIP := 9
const RIGHT_HIP := 10
const RIGHT_WRIST := 41
const LEFT_WRIST := 62
const USED: Array[int] = [NOSE, LEFT_EAR, RIGHT_EAR, LEFT_SHOULDER, RIGHT_SHOULDER, LEFT_ELBOW, RIGHT_ELBOW,
		LEFT_HIP, RIGHT_HIP, RIGHT_WRIST, LEFT_WRIST]


## Clés : segments (Vector4 : x1, y1, x2, y2), radii et width, en pixels de l'image. Vide si la pose est inexploitable.
static func shape(joints: PackedVector2Array) -> Dictionary:
	if joints.size() <= LEFT_WRIST:
		return {}
	for i in USED:
		if not joints[i].is_finite():
			return {}
	var shoulders := joints[LEFT_SHOULDER].distance_to(joints[RIGHT_SHOULDER])
	if shoulders < MIN_SHOULDERS:
		return {}
	var neck := (joints[LEFT_SHOULDER] + joints[RIGHT_SHOULDER]) / 2.0
	var hips := (joints[LEFT_HIP] + joints[RIGHT_HIP]) / 2.0
	var head := (joints[LEFT_EAR] + joints[RIGHT_EAR] + joints[NOSE]) / 3.0
	var limb := shoulders * 0.14
	var segments := PackedVector4Array()
	var radii := PackedFloat32Array()
	for capsule: Array in [
		[head, head, maxf(joints[LEFT_EAR].distance_to(joints[RIGHT_EAR]) * 0.75, shoulders * 0.3)],
		[head, neck, shoulders * 0.18],
		[neck, hips, shoulders * 0.45],
		[joints[LEFT_SHOULDER], joints[RIGHT_SHOULDER], shoulders * 0.16],
		[joints[LEFT_SHOULDER], joints[LEFT_ELBOW], limb],
		[joints[LEFT_ELBOW], joints[LEFT_WRIST], limb * 0.85],
		[joints[RIGHT_SHOULDER], joints[RIGHT_ELBOW], limb],
		[joints[RIGHT_ELBOW], joints[RIGHT_WRIST], limb * 0.85],
	]:
		segments.append(Vector4(capsule[0].x, capsule[0].y, capsule[1].x, capsule[1].y))
		radii.append(capsule[2])
	return {"segments": segments, "radii": radii, "width": shoulders * WIDTH}
