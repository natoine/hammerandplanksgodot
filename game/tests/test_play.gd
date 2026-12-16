extends GutTest
## Tests d'interface de l'écran de jeu, sans webcam : touches et poses simulées.

const FakeTracker := preload("res://tests/fake_tracker.gd")
const Main := preload("res://main.gd")
const SAVE := "user://test_play.cfg"

var tracker: FakeTracker


func before_each() -> void:
	tracker = FakeTracker.new()


func after_each() -> void:
	for key: Key in [KEY_LEFT, KEY_RIGHT, KEY_TAB, KEY_R, KEY_SPACE]:
		_press(key, false)
	TranslationServer.set_locale("en")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


func _open(mode := InputMode.KEYBOARD) -> Control:
	var scene: Control = load("res://play/play.tscn").instantiate()
	scene.options = GameOptions.new()
	scene.options.mode = mode
	scene.options.save_path = SAVE
	scene.input = PlayerInput.new(BodyInput.new(tracker))
	add_child_autofree(scene)
	return scene


func _press(key: Key, pressed := true) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _text(scene: Control, label: String) -> String:
	return tr((scene.get_node(label) as Label).text)


func test_arrow_keys_move_the_boat_and_it_comes_back() -> void:
	var scene := _open()
	_press(KEY_RIGHT)
	await wait_seconds(0.5)
	assert_gt(scene.motion.position, 0.05)
	assert_gt(scene.get_node("player").position.x, scene.size.x / 2.0)
	assert_gt(scene.motion.heading, 0.0)
	_press(KEY_RIGHT, false)
	_press(KEY_LEFT)
	await wait_seconds(0.8)
	assert_lt(scene.motion.heading, 0.0)


func test_tab_switches_modes_and_saves_the_choice() -> void:
	var scene := _open()
	TranslationServer.set_locale("fr")
	await wait_process_frames(2)
	assert_eq(_text(scene, "%Mode"), "Clavier (flèches)")
	assert_false(scene.get_node("%CameraPanel").visible)
	assert_eq(tracker.starts, 0, "webcam éteinte au clavier")
	_press(KEY_TAB)
	await wait_process_frames(2)
	assert_string_starts_with(_text(scene, "%Mode"), "Manette")
	_press(KEY_TAB, false)
	_press(KEY_TAB)
	await wait_process_frames(2)
	assert_eq(_text(scene, "%Mode"), "Caméra")
	assert_true(scene.get_node("%CameraPanel").visible)
	assert_eq(tracker.starts, 1)
	assert_eq(GameOptions.read([], SAVE).mode, InputMode.MOTION)
	scene.switch_mode()
	assert_eq(tracker.status, PoseTracker.OFF, "webcam éteinte en quittant le mode")


func test_click_on_the_badge_switches_mode() -> void:
	var scene := _open()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	scene.get_node("%Badge")._gui_input(click)
	assert_eq(scene.input.mode, InputMode.GAMEPAD)


func test_body_calibrates_then_steers() -> void:
	tracker.image = Image.create(640, 480, false, Image.FORMAT_RGB8)
	var scene := _open(InputMode.MOTION)
	tracker.lean(0.0)
	await wait_process_frames(2)
	assert_eq(_text(scene, "%MotionStatus"), "Stand up straight...")
	for i in 12:
		tracker.lean(0.0)
		await wait_process_frames(1)
	assert_eq(_text(scene, "%MotionStatus"), "Lean your upper body to steer")
	for i in 40:
		tracker.lean(-18.0)
		await wait_seconds(0.02)
	assert_lt(scene.motion.position, -0.05)
	var image: TextureRect = scene.get_node("%Image")
	assert_true(image.visible)
	assert_almost_eq(image.material.get_shader_parameter("halo_width") as float, 20.0, 1e-3)
	_press(KEY_R)
	assert_false(scene.input.body.steering.is_calibrated())


func test_old_pose_hides_the_halo() -> void:
	tracker.image = Image.create(640, 480, false, Image.FORMAT_RGB8)
	var scene := _open(InputMode.MOTION)
	tracker.lean(0.0, 0.0, 0.8)
	await wait_process_frames(2)
	assert_eq(scene.get_node("%Image").material.get_shader_parameter("halo_width") as float, 0.0)


func test_camera_errors_are_explained_in_both_languages() -> void:
	tracker.running_status = PoseTracker.NO_CAMERA
	var scene := _open(InputMode.MOTION)
	await wait_process_frames(2)
	for expected: Array in [["fr", "Aucune caméra détectée"], ["en", "No camera found"]]:
		TranslationServer.set_locale(expected[0])
		assert_eq(_text(scene, "%MessageText"), expected[1])
	assert_true(scene.get_node("%Message").visible)
	assert_false(scene.get_node("%Image").visible)


func test_interface_stays_on_screen_and_apart() -> void:
	tracker.running_status = PoseTracker.MODEL_ERROR
	for locale: String in ["fr", "en"]:
		TranslationServer.set_locale(locale)
		var scene := _open(InputMode.MOTION)
		await wait_process_frames(3)
		var badge: Rect2 = scene.get_node("%Badge").get_global_rect()
		var camera: Rect2 = scene.get_node("%CameraPanel").get_global_rect()
		assert_true(scene.get_global_rect().encloses(badge), "badge %s" % badge)
		assert_true(scene.get_global_rect().encloses(camera), "caméra %s" % camera)
		assert_false(badge.intersects(camera))


func test_every_label_of_the_screen_is_translated() -> void:
	var scene := _open()
	for label: Label in scene.find_children("*", "Label", true, false):
		if label.text != "" and label.name not in [&"Version", &"Score", &"Clock"]: # textes composés par le code
			assert_ne(tr(label.text), label.text, label.name)
	assert_string_contains(scene.get_node("%Version").text, ProjectSettings.get_setting("application/config/version"))


func test_startup_scene() -> void:
	assert_eq(Main.scene_for([]), Main.PLAY)
	assert_eq(Main.scene_for(["--gpu", "--diagnostics"]), Main.TOOLS["--diagnostics"])
	for path: String in [Main.PLAY] + Main.TOOLS.values():
		assert_true(ResourceLoader.exists(path), path)


func test_bench_statistics() -> void:
	assert_eq(Bench.percentile([], 0.5), 0.0)
	assert_eq(Bench.percentile([3.0, 1.0, 2.0], 0.5), 2.0)
	assert_eq(Bench.low_fps([]), 0.0)
	assert_almost_eq(Bench.low_fps([0.02, 0.02]), 50.0, 1e-3)


## Écran dont le combat commence tout de suite, sans attendre le titre.
func _fight(mode := InputMode.KEYBOARD) -> Control:
	var scene := _open(mode)
	scene._time = scene.INTRO_TIME
	return scene


func test_title_gives_way_to_the_fight() -> void:
	var scene := _open()
	await wait_process_frames(2)
	assert_false(scene.started)
	assert_false(scene.get_node("%Hud").visible)
	scene._time = scene.INTRO_TIME
	await wait_seconds(1.2)
	assert_true(scene.get_node("%Hud").visible)
	assert_eq(scene.get_node("%Title").modulate.a, 0.0)
	assert_eq(scene.battle.pickups.size(), Waves.BARRELS)


func test_fight_waits_for_the_body_to_be_calibrated() -> void:
	var scene := _fight(InputMode.MOTION)
	await wait_process_frames(5)
	assert_false(scene.started)
	for i in 14:
		tracker.lean(0.0)
		await wait_process_frames(1)
	assert_true(scene.started)
	_press(KEY_R)
	var age: float = scene.battle.waves._wait
	await wait_process_frames(5)
	assert_eq(scene.battle.waves._wait, age, "combat en pause pendant une nouvelle mesure")


func test_enemies_are_shown_where_the_rules_put_them() -> void:
	var scene := _fight()
	await wait_process_frames(2)
	var skiff: Enemy = scene.battle.spawn("skiff")
	skiff.position = Vector2(3, -6)
	await wait_process_frames(2)
	var sprite := scene.get_node("%Fleet").find_child("skiff", true, false) as Sprite2D
	assert_not_null(sprite)
	var unit := BoatWake.unit(PlayLayout.boat_size(scene.size))
	var expected: Vector2 = Vector2(scene.size.x / 2.0, scene.size.y * PlayLayout.BOAT_Y) + skiff.position * unit
	assert_almost_eq(sprite.global_position, expected, Vector2.ONE)
	assert_almost_eq(sprite.global_scale.x, unit / 96.0, 1e-3)


func test_defeat_then_restart_with_the_keyboard() -> void:
	for expected: Array in [["en", "Your ship has sunk!", "Enter: play again"], ["fr", "Votre bateau a coulé !", "Entrée : rejouer"]]:
		TranslationServer.set_locale(expected[0])
		var scene := _fight()
		await wait_process_frames(2)
		scene.battle.score = 120
		scene.battle.elapsed = 75.0
		scene.battle.hurt(Battle.MAX_LIFE)
		await wait_process_frames(2)
		var panel: Control = scene.get_node("%Defeat")
		assert_true(panel.visible)
		assert_eq(tr((panel.find_child("DefeatTitle") as Label).text), expected[1])
		assert_eq(_text(scene, "%RestartHint"), expected[2])
		assert_string_contains(_text(scene, "%FinalScore"), "120")
		assert_string_contains(_text(scene, "%FinalTime"), "1:15")
		assert_true(scene.get_global_rect().encloses(panel.get_global_rect()))
		_press(KEY_ENTER)
		_press(KEY_ENTER, false)
		assert_true(scene.battle.over, "trop tôt : une touche encore enfoncée ne relance pas")
		await wait_seconds(DefeatPanel.GUARD + FleetView.SINK_TIME)
		_press(KEY_ENTER)
		_press(KEY_ENTER, false)
		await wait_process_frames(2)
		assert_false(panel.visible)
		assert_eq([scene.battle.life, scene.battle.score, scene.battle.over], [Battle.MAX_LIFE, 0, false])
		assert_lt(scene.battle.elapsed, 0.5, "le temps repart de zéro")
		assert_eq(scene.get_node("player").modulate.a, 1.0, "le bateau est de retour")
		scene.queue_free()
		await wait_process_frames(2)


func test_gamepad_button_restarts() -> void:
	var scene := _fight(InputMode.GAMEPAD)
	await wait_process_frames(2)
	scene.battle.hurt(Battle.MAX_LIFE)
	await wait_process_frames(2)
	assert_eq(_text(scene, "%RestartHint"), "A button: play again")
	scene.get_node("%Defeat").tick(DefeatPanel.GUARD, InputMode.GAMEPAD)
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_A
	button.pressed = true
	scene._unhandled_input(button)
	assert_false(scene.battle.over)


func test_game_restarts_alone_for_body_players() -> void:
	var scene := _fight(InputMode.MOTION)
	for i in 14:
		tracker.lean(0.0)
		await wait_process_frames(1)
	scene.battle.hurt(Battle.MAX_LIFE)
	await wait_process_frames(2)
	assert_string_starts_with(_text(scene, "%RestartHint"), "New game in 10")
	scene.get_node("%Defeat").tick(DefeatPanel.AUTO_RESTART, InputMode.MOTION)
	assert_false(scene.battle.over)
	assert_false(scene.get_node("%Defeat").visible)


func test_low_life_turns_red() -> void:
	var hud: Hud = _fight().get_node("%Hud")
	var bar: ProgressBar = hud.get_node("%Life")
	hud.display(31, 0, 0.0)
	assert_eq((bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color, Hud.GOOD)
	hud.display(30, 1500, 155.9)
	assert_eq((bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color, Hud.LOW)
	assert_eq(bar.value, 30.0)
	assert_eq((hud.get_node("%Score") as Label).text, "Score: 1500")
	assert_eq((hud.get_node("%Clock") as Label).text, "Time: 2:35")


func test_fight_events_play_sounds() -> void:
	var scene := _fight()
	await wait_process_frames(2)
	var sounds: SoundBank = scene.get_node("%Sounds")
	for id: String in SoundBank.SOUNDS:
		assert_not_null(sounds._players[id].stream, id)
	scene.battle.fired.emit(Shell.new(Weapon.player_cannon, Vector2.ZERO, Vector2.UP, true))
	assert_eq(sounds.last, "cannon")
	scene.battle.pickup_taken.emit(Pickup.new(Pickup.PLANKS, Vector2.ZERO, RandomNumberGenerator.new()))
	assert_eq(sounds.last, "repair")
	scene.battle.rammed.emit(Enemy.new("kamikaze", Vector2.ZERO))
	assert_eq(sounds.last, "crash")


func test_clock_format() -> void:
	for expected: Array in [[-1.0, "0:00"], [0.0, "0:00"], [59.99, "0:59"], [60.0, "1:00"], [3599.0, "59:59"], [3755.0, "1:02:35"]]:
		assert_eq(Hud.clock(expected[0]), expected[1])


func _tap(key: Key) -> void:
	_press(key)
	_press(key, false)


## Tout ce qui bouge à l'écran ou dans les règles.
func _snapshot(scene: Control) -> Array:
	var battle: Battle = scene.battle
	return [battle.elapsed, battle.life, battle.score, battle.waves._wait, scene.motion.position, scene.motion.heading,
			scene.get_node("player").position, scene.get_node("%Sea").scrolled, scene.get_node("%Sea")._time,
			battle.enemies.map(func(e: Enemy) -> Vector2: return e.position),
			battle.shells.map(func(s: Shell) -> Vector2: return s.position),
			battle.pickups.map(func(p: Pickup) -> Vector2: return p.position)]


func test_space_freezes_everything_then_resumes() -> void:
	for expected: Array in [["en", "Paused", "Space: resume"], ["fr", "Pause", "Espace : reprendre"]]:
		TranslationServer.set_locale(expected[0])
		var scene := _fight()
		await wait_process_frames(2)
		scene.battle.spawn("skiff").position = Vector2(3, -4)
		var sunk: Enemy = scene.battle.spawn("skiff")
		await wait_seconds(0.2)
		var sinking: Sprite2D = scene.get_node("%Fleet")._enemies[sunk]
		sunk.life = 0
		scene.battle.enemy_sunk.emit(sunk)
		scene.battle.shells.append(Shell.new(Weapon.enemy_cannon, Vector2(0, -3), Vector2.DOWN, false))
		await wait_process_frames(3)
		_tap(KEY_SPACE)
		assert_true(scene.paused)
		var before := _snapshot(scene)
		var fading := sinking.modulate
		_press(KEY_RIGHT)
		await wait_seconds(0.6)
		_press(KEY_RIGHT, false)
		assert_eq(_snapshot(scene), before)
		assert_eq(sinking.modulate, fading, "le bateau qui coule est figé aussi")
		var panel: Control = scene.get_node("%Pause")
		assert_true(panel.visible)
		assert_true(scene.get_global_rect().encloses(panel.get_global_rect()))
		assert_eq(tr((panel.find_child("PauseTitle") as Label).text), expected[1])
		assert_eq(_text(scene, "%ResumeHint"), expected[2])
		_tap(KEY_SPACE)
		await wait_process_frames(3)
		assert_false(scene.paused)
		assert_false(panel.visible)
		assert_gt(scene.battle.elapsed, before[0] as float)
		assert_ne(sinking.modulate, fading)
		scene.queue_free()
		await wait_process_frames(2)


func test_no_pause_before_the_fight() -> void:
	var scene := _open()
	await wait_process_frames(2)
	_tap(KEY_SPACE)
	assert_false(scene.paused)
	assert_false(scene.get_node("%Pause").visible)


func test_space_still_restarts_after_a_defeat() -> void:
	var scene := _fight()
	await wait_process_frames(2)
	scene.battle.hurt(Battle.MAX_LIFE)
	scene.get_node("%Defeat").tick(DefeatPanel.GUARD, InputMode.KEYBOARD)
	_tap(KEY_SPACE)
	assert_false(scene.battle.over)
	assert_false(scene.paused)


func test_gamepad_start_button_pauses() -> void:
	var scene := _fight(InputMode.GAMEPAD)
	await wait_process_frames(2)
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_START
	button.pressed = true
	scene._unhandled_input(button)
	await wait_process_frames(2)
	assert_true(scene.paused)
	assert_eq(_text(scene, "%ResumeHint"), "Start button: resume")
	scene._unhandled_input(button)
	assert_false(scene.paused)


func test_body_players_get_a_countdown() -> void:
	var scene := _fight(InputMode.MOTION)
	for i in 14:
		tracker.lean(0.0)
		await wait_process_frames(1)
	_tap(KEY_SPACE)
	assert_eq(tracker.status, PoseTracker.RUNNING, "la webcam reste allumée")
	_tap(KEY_SPACE)
	await wait_process_frames(2)
	assert_true(scene.paused)
	assert_eq(_text(scene, "%ResumeHint"), "Resuming in 3 s")
	_tap(KEY_SPACE)
	scene.get_node("%Pause").tick(PausePanel.COUNTDOWN, InputMode.MOTION)
	assert_true(scene.paused, "Espace annule le décompte")
	_tap(KEY_SPACE)
	scene.get_node("%Pause").tick(PausePanel.COUNTDOWN, InputMode.MOTION)
	assert_false(scene.paused)


func test_changing_mode_cancels_the_countdown() -> void:
	var scene := _fight(InputMode.MOTION)
	for i in 14:
		tracker.lean(0.0)
		await wait_process_frames(1)
	_tap(KEY_SPACE)
	_tap(KEY_SPACE)
	_tap(KEY_TAB)
	scene.get_node("%Pause").tick(PausePanel.COUNTDOWN, scene.input.mode)
	assert_true(scene.paused)
	_tap(KEY_SPACE)
	assert_false(scene.paused, "au clavier, reprise immédiate")
