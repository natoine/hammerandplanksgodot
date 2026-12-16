class_name BodyInput
extends RefCounted
## Pilotage par le corps : webcam, pose, puis inclinaison. Traduit l'état en messages pour l'écran de jeu.

var tracker ## PoseTracker, ou un double dans les tests.
var steering: MotionSteering
var options: Dictionary
var camera: int


func _init(p_tracker, p_options := {}, p_camera := 0, source := BodyTilt.Source.SHOULDERS) -> void:
	tracker = p_tracker
	options = p_options
	camera = p_camera
	steering = MotionSteering.new(source)


func start() -> void:
	steering.recalibrate()
	tracker.configure(options)
	tracker.start(camera)


func stop() -> void:
	tracker.stop()


func read_axis() -> float:
	return steering.update(tracker.get_pose(), Time.get_ticks_usec() / 1e6)


## Clé du message à côté du mode ; vide si le retour caméra explique déjà le problème.
func status_key() -> String:
	match tracker.get_status():
		PoseTracker.LOADING:
			return "MOTION_LOADING"
		PoseTracker.RUNNING:
			if not steering.is_calibrated():
				return "MOTION_CALIBRATING"
			return "MOTION_LEAN_HEAD" if steering.source == BodyTilt.Source.HEAD else "MOTION_LEAN_BODY"
		PoseTracker.MODEL_ERROR:
			for model: String in ["network", "body"]:
				if not FileAccess.file_exists(options.get(model, "")):
					return "MOTION_NO_MODEL"
			return "MOTION_ERROR"
	return ""


## Clé du message affiché à la place de l'image.
func camera_key() -> String:
	match tracker.get_status():
		PoseTracker.NO_CAMERA:
			return "CAMERA_NONE"
		PoseTracker.CAMERA_DENIED:
			return "CAMERA_DENIED"
		PoseTracker.CAMERA_ERROR:
			return "CAMERA_ERROR"
	return "CAMERA_STARTING"


func camera_failed() -> bool:
	return camera_key() != "CAMERA_STARTING"
