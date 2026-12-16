extends Control
## Scène de contrôle de l'étape 2 : webcam en miroir, squelette, inclinaison et mesures.
## Options après `--` : --gpu, --threads=N, --camera=N, --bench=SECONDES (affiche un bilan JSON puis quitte).

const BONES: Array[Vector2i] = [
	Vector2i(5, 6), Vector2i(5, 7), Vector2i(7, 62), Vector2i(6, 8), Vector2i(8, 41),
	Vector2i(5, 9), Vector2i(6, 10), Vector2i(9, 10), Vector2i(69, 0), Vector2i(3, 1), Vector2i(1, 0),
	Vector2i(0, 2), Vector2i(2, 4),
]
const STATUS_KEYS: Array[String] = [
	"DIAG_STATUS_OFF", "DIAG_STATUS_LOADING", "DIAG_STATUS_RUNNING", "DIAG_STATUS_NO_CAMERA",
	"DIAG_STATUS_CAMERA_DENIED", "DIAG_STATUS_CAMERA_ERROR", "DIAG_STATUS_MODEL_ERROR",
]
const STALE_AFTER := 0.5
const MAX_TILT := 45.0
const ACCENT := Color(1.0, 0.8, 0.3)

var _tracker := PoseTracker.new()
var _filter := OneEuroFilter.new(1.5, 0.02)
var _texture := ImageTexture.new()
var _frame_sequence := 0
var _pose_sequence := 0
var _pose := {}
var _raw_tilt := NAN
var _tilt := NAN
var _neutral := 0.0
var _gpu := false
var _threads := 4
var _camera := 0
var _deltas := PackedFloat32Array()
var _bench_seconds := 0.0
var _bench_left := 0.0
var _bench_ages := PackedFloat32Array()

@onready var _view: Control = %View
@onready var _status: Label = %Status
@onready var _stats: Label = %Stats
@onready var _tilt_label: Label = %Tilt


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument == "--gpu":
			_gpu = true
		elif argument.begins_with("--threads="):
			_threads = argument.get_slice("=", 1).to_int()
		elif argument.begins_with("--camera="):
			_camera = argument.get_slice("=", 1).to_int()
		elif argument.begins_with("--bench="):
			_bench_seconds = argument.get_slice("=", 1).to_float()
			_bench_left = _bench_seconds
	_view.draw.connect(_draw_view)
	_start()


func _exit_tree() -> void:
	_tracker.stop()


func _start() -> void:
	_tracker.stop()
	_tracker.configure(PosePaths.tracker_options(_gpu, _threads))
	_filter.reset()
	_frame_sequence = 0
	_pose_sequence = 0
	_pose = {}
	_tilt = NAN
	_tracker.start(_camera)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	match (event as InputEventKey).keycode:
		KEY_R:
			if not is_nan(_tilt):
				_neutral += _tilt
				_filter.reset()
		KEY_G:
			_gpu = not _gpu
			_start()
		KEY_ESCAPE:
			get_tree().quit()


func _process(delta: float) -> void:
	_read_tracker()
	_deltas.append(delta)
	if _bench_seconds <= 0.0 and _deltas.size() > 300:
		_deltas = _deltas.slice(-300)
	_update_labels()
	_view.queue_redraw()
	if _bench_seconds > 0.0:
		_update_bench(delta)


func _read_tracker() -> void:
	var sequence := _tracker.get_frame_sequence()
	var image := _tracker.get_frame(_frame_sequence)
	if image != null:
		_frame_sequence = sequence
		if _texture.get_size() == Vector2(image.get_size()):
			_texture.update(image)
		else:
			_texture.set_image(image)
	_pose = _tracker.get_pose()
	if _pose.is_empty() or _pose.age > STALE_AFTER:
		_tilt = NAN
		return
	if _pose.sequence == _pose_sequence:
		return
	_pose_sequence = _pose.sequence
	if _bench_seconds > 0.0:
		_bench_ages.append(_pose.age)
	_raw_tilt = BodyTilt.lateral_deg(_pose.joints_3d)
	_tilt = NAN if is_nan(_raw_tilt) \
			else _filter.filter(_raw_tilt - _neutral, Time.get_ticks_usec() / 1e6 - _pose.age)


func _update_labels() -> void:
	var status := _tracker.get_status()
	_status.text = tr(STATUS_KEYS[status])
	var error := _tracker.get_error()
	if error:
		_status.text += "\n" + error
	_tilt_label.text = tr("DIAG_NO_TILT") if is_nan(_tilt) else tr("DIAG_TILT").format({"deg": "%+.1f" % _tilt})
	var s := _tracker.get_stats()
	_stats.text = tr("DIAG_STATS").format({
		"fps": "%d" % Engine.get_frames_per_second(),
		"low": "%d" % _low_fps(),
		"camera_hz": "%.0f" % s.camera_hz,
		"camera_format": s.camera_format,
		"pose_hz": "%.0f" % s.pose_hz,
		"inference_ms": "%.0f" % s.inference_ms,
		"age": "-" if _pose.is_empty() else "%.0f" % (_pose.age * 1000.0),
		"provider": "-" if s.provider == "" else tr("DIAG_" + String(s.provider).to_upper()),
	})
	if s.gpu_fallback:
		_stats.text += "\n" + tr("DIAG_FALLBACK").format({"reason": s.gpu_fallback})


## Cadence correspondant au 99e centile des durées d'image.
func _low_fps() -> float:
	if _deltas.is_empty():
		return 0.0
	var sorted := _deltas.duplicate()
	sorted.sort()
	return 1.0 / maxf(sorted[int((sorted.size() - 1) * 0.99)], 1e-6)


func _draw_view() -> void:
	var area := Rect2(Vector2.ZERO, _view.size)
	_view.draw_rect(area, Color(0.05, 0.08, 0.12))
	if _texture.get_width() > 0:
		var image_size := Vector2(_texture.get_size())
		var zoom := minf(area.size.x / image_size.x, area.size.y / image_size.y)
		var origin := (area.size - image_size * zoom) / 2.0
		# Miroir : l'image et les points sont retournés ensemble.
		_view.draw_set_transform(origin + Vector2(image_size.x * zoom, 0), 0.0, Vector2(-zoom, zoom))
		_view.draw_texture(_texture, Vector2.ZERO)
		if not _pose.is_empty() and _pose.age < STALE_AFTER:
			var joints: PackedVector2Array = _pose.joints_2d
			for bone in BONES:
				_view.draw_line(joints[bone.x], joints[bone.y], ACCENT, 3.0, true)
		_view.draw_set_transform(Vector2.ZERO)
	if not is_nan(_tilt):
		var center := Vector2(area.size.x / 2.0, area.size.y - 24.0)
		var x := clampf(_tilt / MAX_TILT, -1.0, 1.0) * area.size.x * 0.45
		_view.draw_line(center - Vector2(area.size.x * 0.45, 0), center + Vector2(area.size.x * 0.45, 0), Color.WHITE, 2.0)
		_view.draw_circle(center + Vector2(x, 0), 12.0, ACCENT)


func _update_bench(delta: float) -> void:
	var status := _tracker.get_status()
	if status > PoseTracker.RUNNING:
		printerr(tr(STATUS_KEYS[status]), " : ", _tracker.get_error())
		get_tree().quit(1)
	elif status == PoseTracker.RUNNING:
		if _bench_left == _bench_seconds:
			_deltas.clear() # le démarrage ne compte pas
			_bench_ages.clear()
		_bench_left -= delta
		if _bench_left <= 0.0:
			_bench_ages.sort()
			var report := _tracker.get_stats()
			report["game_fps"] = _deltas.size() / _bench_seconds
			report["game_fps_low_1pct"] = _low_fps()
			report["poses"] = _bench_ages.size()
			report["pose_age_ms_median"] = _bench_ages[_bench_ages.size() / 2] * 1000.0
			report["os"] = OS.get_name()
			report["processor"] = OS.get_processor_name()
			report["display_adapter"] = RenderingServer.get_video_adapter_name()
			print(JSON.stringify(report))
			get_tree().quit()
