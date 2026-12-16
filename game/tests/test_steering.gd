extends GutTest
## Porté des tests Kotlin : clavier, manette, modes d'interaction et pilotage par le corps.

const FakeTracker := preload("res://tests/fake_tracker.gd")
const SAVE := "user://test_settings.cfg"


func after_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


func test_keyboard() -> void:
	assert_eq(Steering.keyboard(true, false), -1.0)
	assert_eq(Steering.keyboard(false, true), 1.0)
	assert_eq(Steering.keyboard(false, false), 0.0)
	assert_eq(Steering.keyboard(true, true), 0.0, "les deux flèches s'annulent")


func test_gamepad() -> void:
	assert_eq(Steering.gamepad(Vector2.ZERO), 0.0)
	assert_almost_eq(Steering.gamepad(Vector2(-1, 0)), -1.0, 1e-6)
	assert_almost_eq(Steering.gamepad(Vector2(1, 1)), 1.0 / sqrt(2.0), 1e-5, "diagonale bornée")
	assert_eq(Steering.gamepad(Vector2(0.1, -0.12)), 0.0, "dérive ignorée")
	assert_eq(Steering.gamepad(Vector2(NAN, 0)), 0.0)


func test_dead_zone_rescales_without_jump() -> void:
	assert_between(Steering.dead_zone(0.16), 0.001, 0.02)
	assert_almost_eq(Steering.dead_zone(0.575), 0.5, 1e-5)
	assert_almost_eq(Steering.dead_zone(-0.575), -0.5, 1e-5)
	assert_eq(Steering.dead_zone(3.0), 1.0)
	assert_almost_eq(Steering.dead_zone(0.05, 0.0), 0.05, 1e-6)


func test_modes_cycle() -> void:
	assert_eq(InputMode.next(InputMode.KEYBOARD), InputMode.GAMEPAD)
	assert_eq(InputMode.next(InputMode.GAMEPAD), InputMode.MOTION)
	assert_eq(InputMode.next(InputMode.MOTION), InputMode.KEYBOARD)


func test_mode_parsing() -> void:
	assert_eq(InputMode.parse(" GamePad "), InputMode.GAMEPAD)
	for unknown: String in ["", "touch"]:
		assert_eq(InputMode.parse(unknown), InputMode.KEYBOARD)


func test_options_defaults_and_values() -> void:
	var none := GameOptions.read([], SAVE)
	assert_eq([none.mode, none.control, none.speed_factor, none.gpu], [InputMode.KEYBOARD, BoatMotion.Mode.MOMENTUM, 1.0, true])
	var some := GameOptions.read(["--mode=motion", "--control=force", "--speed=0.5", "--tilt=head", "--camera=2",
			"--threads=6", "--gpu", "--bench=3"], SAVE)
	assert_eq([some.mode, some.control, some.speed_factor, some.tilt_source, some.camera, some.threads, some.gpu, some.bench_seconds],
			[InputMode.MOTION, BoatMotion.Mode.FORCE, 0.5, BodyTilt.Source.HEAD, 2, 6, true, 3.0])


func test_processor_can_be_forced() -> void:
	assert_false(GameOptions.read(["--cpu"], SAVE).gpu)
	assert_true(GameOptions.read(["--cpu", "--gpu"], SAVE).gpu, "la dernière option l'emporte")


func test_invalid_options_fall_back_to_defaults() -> void:
	var o := GameOptions.read(["--mode=x", "--control=x", "--speed=7", "--tilt=x", "--camera=-1", "--threads=0", "--bench", "--oups"], SAVE)
	assert_eq([o.mode, o.control, o.speed_factor, o.tilt_source, o.camera, o.threads, o.bench_seconds],
			[InputMode.KEYBOARD, BoatMotion.Mode.MOMENTUM, 1.0, BodyTilt.Source.SHOULDERS, 0, 4, 0.0])


func test_mode_is_saved_and_the_command_line_wins() -> void:
	for mode in InputMode.NAMES.size():
		var options := GameOptions.read([], SAVE)
		options.mode = mode
		assert_eq(options.save_mode(), OK)
		assert_eq(GameOptions.read([], SAVE).mode, mode)
	assert_eq(GameOptions.read(["--mode=gamepad"], SAVE).mode, InputMode.GAMEPAD)


func test_camera_runs_only_in_motion_mode() -> void:
	var tracker := FakeTracker.new()
	var input := PlayerInput.new(BodyInput.new(tracker))
	watch_signals(input)
	input.select(InputMode.KEYBOARD)
	input.select(InputMode.GAMEPAD)
	assert_eq(tracker.starts, 0)
	input.select(InputMode.MOTION)
	input.select(InputMode.MOTION)
	assert_eq(tracker.starts, 1, "choisir le mode courant ne relance rien")
	input.select(InputMode.KEYBOARD)
	assert_eq(tracker.status, PoseTracker.OFF)
	assert_signal_emit_count(input, "mode_changed", 4)


## Envoie `count` poses à 30 images/s à partir de `start` et renvoie le dernier axe.
func _feed(s: MotionSteering, tilt: float, count: int, start := 0.0, head := 0.0) -> float:
	var axis := 0.0
	for i in count:
		var now := start + i / 30.0
		axis = s.update(FakeTracker.make_pose(int(now * 30.0 + 0.5), tilt, head), now)
	return axis


func test_no_steering_during_calibration() -> void:
	var s := MotionSteering.new()
	assert_eq(_feed(s, 15.0, 9), 0.0)
	assert_false(s.is_calibrated())


func test_leaning_steers_the_same_way() -> void:
	var s := MotionSteering.new()
	_feed(s, 0.0, 10)
	assert_gt(_feed(s, 15.0, 60, 1.0), 0.5)
	assert_lt(_feed(s, -15.0, 60, 4.0), -0.5)
	assert_almost_eq(_feed(s, 35.0, 90, 8.0), 1.0, 1e-3)
	assert_eq(_feed(s, 2.0, 90, 12.0), 0.0, "zone morte")


func test_tilted_neutral_posture_is_compensated() -> void:
	var s := MotionSteering.new()
	_feed(s, 8.0, 10)
	assert_almost_eq(s.neutral_deg, 8.0, 1e-3)
	assert_eq(_feed(s, 8.0, 30, 1.0), 0.0)
	assert_gt(_feed(s, 23.0, 60, 3.0), 0.5)


func test_head_source() -> void:
	var s := MotionSteering.new(BodyTilt.Source.HEAD)
	_feed(s, 0.0, 10)
	assert_gt(_feed(s, 0.0, 60, 1.0, 15.0), 0.5)
	assert_almost_eq(BodyTilt.lateral_deg(FakeTracker.make_pose(1, 0.0, 12.0).joints_3d), 0.0, 1e-3)


func test_stale_or_missing_pose_stops_steering() -> void:
	var s := MotionSteering.new()
	_feed(s, 0.0, 10)
	assert_gt(_feed(s, 15.0, 60, 1.0), 0.5)
	assert_eq(s.update(FakeTracker.make_pose(500, 15.0, 0.0, 0.6), 4.0), 0.0)
	assert_eq(s.update({}, 4.0), 0.0)


func test_same_pose_counts_once() -> void:
	var s := MotionSteering.new()
	s.calibration_frames = 2
	for i in 3:
		s.update(FakeTracker.make_pose(7, 0.0), 1.0 + i * 0.01)
	assert_false(s.is_calibrated())


func test_unreliable_measure_keeps_the_last_axis() -> void:
	var s := MotionSteering.new()
	_feed(s, 0.0, 10)
	var before := _feed(s, 15.0, 60, 1.0)
	assert_eq(s.update(FakeTracker.make_pose(500, 75.0), 3.1), before, "plus de 60° : pas plausible")


func test_recalibrate_starts_over() -> void:
	var s := MotionSteering.new()
	_feed(s, 5.0, 10)
	s.recalibrate()
	assert_false(s.is_calibrated())
	assert_eq(_feed(s, 20.0, 1, 5.0), 0.0)


func test_axis_is_proportional_after_the_dead_zone() -> void:
	var s := MotionSteering.new()
	s.dead_zone_deg = 4.0
	s.max_deg = 24.0
	assert_almost_eq(s.axis_for(14.0), 0.5, 1e-5)
	assert_almost_eq(s.axis_for(-14.0), -0.5, 1e-5)
	assert_eq(s.axis_for(4.0), 0.0)


func test_body_input_messages() -> void:
	var tracker := FakeTracker.new()
	var body := BodyInput.new(tracker)
	assert_eq(body.status_key(), "")
	for expected: Array in [
		[PoseTracker.LOADING, "MOTION_LOADING", "CAMERA_STARTING"], [PoseTracker.RUNNING, "MOTION_CALIBRATING", "CAMERA_STARTING"],
		[PoseTracker.NO_CAMERA, "", "CAMERA_NONE"], [PoseTracker.CAMERA_DENIED, "", "CAMERA_DENIED"],
		[PoseTracker.CAMERA_ERROR, "", "CAMERA_ERROR"], [PoseTracker.MODEL_ERROR, "MOTION_NO_MODEL", "CAMERA_STARTING"],
	]:
		tracker.status = expected[0]
		assert_eq([body.status_key(), body.camera_key()], [expected[1], expected[2]])
	body.options = {"network": "res://main.tscn", "body": "res://main.tscn"}
	assert_eq(body.status_key(), "MOTION_ERROR", "modèles présents mais en erreur")


func test_coming_back_to_motion_mode_recalibrates() -> void:
	var tracker := FakeTracker.new()
	var body := BodyInput.new(tracker)
	body.start()
	for i in 10:
		tracker.lean(0.0)
		body.read_axis()
	assert_eq(body.status_key(), "MOTION_LEAN_BODY")
	body.stop()
	body.start()
	assert_eq(body.status_key(), "MOTION_CALIBRATING")
