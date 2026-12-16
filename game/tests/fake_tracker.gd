extends RefCounted
## Double de PoseTracker : poses et images simulées, sans webcam.

var status := PoseTracker.OFF
var running_status := PoseTracker.RUNNING ## État atteint après start().
var starts := 0
var pose := {}
var image: Image


func configure(_options: Dictionary) -> void:
	pass


func start(_camera: int) -> void:
	starts += 1
	status = running_status


func stop() -> void:
	status = PoseTracker.OFF


func get_status() -> int:
	return status


func get_error() -> String:
	return ""


func get_pose() -> Dictionary:
	return pose


func get_frame_sequence() -> int:
	return 0 if image == null else 1


func get_frame(after_sequence: int) -> Image:
	return image if after_sequence < 1 else null


## Nouvelle pose d'un joueur qui penche vers sa droite de `tilt` degrés (`head` pour la tête).
func lean(tilt: float, head := 0.0, age := 0.0) -> void:
	pose = make_pose(pose.get("sequence", 0) + 1, tilt, head, age)


static func make_pose(sequence: int, tilt: float, head := 0.0, age := 0.0) -> Dictionary:
	var joints := PackedVector3Array()
	joints.resize(70)
	_put_line(joints, BodyTilt.LEFT_SHOULDER, BodyTilt.RIGHT_SHOULDER, 0.2, tilt)
	_put_line(joints, BodyTilt.LEFT_EAR, BodyTilt.RIGHT_EAR, 0.08, head)
	return {"sequence": sequence, "age": age, "joints_3d": joints, "joints_2d": player_joints(200.0),
			"image_size": Vector2i(640, 480)}


static func _put_line(joints: PackedVector3Array, left: int, right: int, half: float, tilt: float) -> void:
	var offset := Vector2.from_angle(deg_to_rad(-tilt)) * half
	joints[left] = Vector3(offset.x, offset.y, 0.0)
	joints[right] = -joints[left]


## Joueur face à la caméra, dans une image 640 × 480.
static func player_joints(shoulders: float) -> PackedVector2Array:
	var joints := PackedVector2Array()
	joints.resize(70)
	var h := shoulders / 2.0
	joints[PlayerHalo.RIGHT_SHOULDER] = Vector2(320 - h, 300)
	joints[PlayerHalo.LEFT_SHOULDER] = Vector2(320 + h, 300)
	joints[PlayerHalo.RIGHT_ELBOW] = Vector2(300 - h, 400)
	joints[PlayerHalo.LEFT_ELBOW] = Vector2(340 + h, 400)
	joints[PlayerHalo.RIGHT_WRIST] = Vector2(320 - h, 470)
	joints[PlayerHalo.LEFT_WRIST] = Vector2(320 + h, 470)
	joints[PlayerHalo.RIGHT_HIP] = Vector2(280, 520)
	joints[PlayerHalo.LEFT_HIP] = Vector2(360, 520)
	joints[PlayerHalo.NOSE] = Vector2(320, 180)
	joints[PlayerHalo.RIGHT_EAR] = Vector2(280, 170)
	joints[PlayerHalo.LEFT_EAR] = Vector2(360, 170)
	return joints
