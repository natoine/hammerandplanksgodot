class_name Bench
extends Node
## Mesure l'écran en cours pendant quelques secondes, affiche un bilan JSON, puis quitte le jeu.

var _seconds: float
var _left: float
var _tracker ## PoseTracker, ou null pour mesurer le jeu sans webcam.
var _started := false
var _deltas := PackedFloat32Array()
var _ages := PackedFloat32Array()
var _gpu_ms := PackedFloat32Array()
var _pose_sequence := 0


func _init(seconds: float, tracker = null) -> void:
	_seconds = seconds
	_left = seconds
	_tracker = tracker


func _ready() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)


func _process(delta: float) -> void:
	if _tracker != null:
		var status: int = _tracker.get_status()
		if status > PoseTracker.RUNNING:
			printerr("état ", status, " : ", _tracker.get_error())
			get_tree().quit(1)
			return
		if status != PoseTracker.RUNNING:
			return # le chargement ne compte pas
		var pose: Dictionary = _tracker.get_pose()
		if _started and not pose.is_empty() and pose.sequence != _pose_sequence:
			_pose_sequence = pose.sequence
			_ages.append(pose.age * 1000.0)
	if not _started:
		_started = true
		return
	var viewport := get_viewport().get_viewport_rid()
	_deltas.append(delta)
	_gpu_ms.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
	_left -= delta
	if _left <= 0.0:
		print(JSON.stringify(report()))
		get_tree().quit()


func report() -> Dictionary:
	var result: Dictionary = {} if _tracker == null else _tracker.get_stats()
	result["game_fps"] = _deltas.size() / _seconds
	result["game_fps_low_1pct"] = low_fps(_deltas)
	result["render_gpu_ms_median"] = percentile(_gpu_ms, 0.5)
	if _tracker != null:
		result["poses"] = _ages.size()
		result["pose_age_ms_median"] = percentile(_ages, 0.5)
	result["os"] = OS.get_name()
	result["processor"] = OS.get_processor_name()
	result["display_adapter"] = RenderingServer.get_video_adapter_name()
	result["window"] = str(DisplayServer.window_get_size())
	return result


## Cadence correspondant au 99e centile des durées d'image.
static func low_fps(deltas: PackedFloat32Array) -> float:
	return 0.0 if deltas.is_empty() else 1.0 / maxf(percentile(deltas, 0.99), 1e-6)


static func percentile(values: PackedFloat32Array, rank: float) -> float:
	if values.is_empty():
		return 0.0
	var sorted := values.duplicate()
	sorted.sort()
	return sorted[int((sorted.size() - 1) * rank)]
