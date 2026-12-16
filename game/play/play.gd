extends Control
## Écran de jeu : le bateau se pilote sur la mer et combat, au clavier, à la manette ou avec le corps.
## Les règles sont dans Battle ; ici, entrées, affichage et sons.

const TEXT_DELAY := 0.2
## Durée du titre avant le combat.
const INTRO_TIME := 4.0

var options: GameOptions
var input: PlayerInput
var motion: BoatMotion
var battle: Battle
var started := false ## Le combat a commencé : le titre laisse la place au score.
var paused := false

var _time := 0.0
var _boat: Sprite2D
var _bench: Bench
var _px := 1.0 ## Pixels par unité de Battle.
var _flash := 0.0 ## Bateau rougi après un coup.
var _since_flame := INF

@onready var _sea: Sea = %Sea
@onready var _wake: BoatWake = %Wake
@onready var _fleet: FleetView = %Fleet
@onready var _fx: BattleFx = %BattleFx
@onready var _hud: Hud = %Hud
@onready var _defeat: DefeatPanel = %Defeat
@onready var _pause: PausePanel = %Pause
@onready var _sounds: SoundBank = %Sounds
@onready var _badge: ModeBadge = %Badge
@onready var _camera_panel: CameraPanel = %CameraPanel


func _ready() -> void:
	if options == null:
		options = GameOptions.read(OS.get_cmdline_user_args())
	motion = BoatMotion.new(options.control, options.speed_factor)
	if input == null:
		var tracker := PoseTracker.new()
		input = PlayerInput.new(BodyInput.new(
				tracker, PosePaths.tracker_options(options.gpu, options.threads), options.camera, options.tilt_source))
	_add_boat()
	%Version.text = tr("PLAY_VERSION").format({"version": ProjectSettings.get_setting("application/config/version")})
	_badge.pressed.connect(switch_mode)
	_defeat.restart.connect(restart)
	_pause.resumed.connect(_on_resumed)
	input.mode_changed.connect(_on_mode_changed)
	input.select(options.mode)
	if options.bench_seconds > 0.0:
		_bench = Bench.new(options.bench_seconds, input.body.tracker if input.mode == InputMode.MOTION else null)
		add_child(_bench)
	restart()
	_process(0.0)


func _exit_tree() -> void:
	input.body.stop()


## Nouvelle partie. Le titre ne revient pas.
func restart() -> void:
	battle = Battle.new()
	battle.invincible = _bench != null
	battle.fired.connect(_on_fired)
	battle.shell_hit.connect(_on_shell_hit)
	battle.shell_missed.connect(_on_shell_missed)
	battle.enemy_sunk.connect(_on_enemy_sunk)
	battle.rammed.connect(_on_rammed)
	battle.pickup_taken.connect(_on_pickup_taken)
	battle.defeated.connect(_on_defeated)
	_fit_battle()
	battle.spawn_barrels()
	motion = BoatMotion.new(options.control, options.speed_factor)
	_fleet.clear()
	_fx.clear()
	_defeat.hide()
	if _boat.is_queued_for_deletion() or _boat.modulate.a < 1.0:
		_add_boat()


func _add_boat() -> void:
	if _boat != null:
		remove_child(_boat)
		_boat.queue_free()
	_boat = SpriteCatalog.create("player", 1.0)
	add_child(_boat)
	move_child(_boat, _fleet.get_index() + 1)


func switch_mode() -> void:
	input.select(InputMode.next(input.mode))
	options.mode = input.mode
	if options.save_mode() != OK:
		push_warning("Mode non sauvegardé : %s" % options.save_path)


func _on_mode_changed(_mode: int) -> void:
	_camera_panel.reset()
	if paused: # un décompte commencé dans l'autre mode ne vaut plus
		_pause.open()


## Espace ou Start : pause, reprise, ou nouvelle partie après une défaite.
func toggle_pause() -> void:
	if battle.over:
		_defeat.confirm()
	elif paused:
		_pause.toggle(input.mode)
	elif started and _bench == null:
		paused = true
		_fleet.process_mode = Node.PROCESS_MODE_DISABLED # fige aussi les bateaux qui coulent
		_pause.open()


func _on_resumed() -> void:
	paused = false
	_fleet.process_mode = Node.PROCESS_MODE_INHERIT


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	match (event as InputEventKey).keycode:
		KEY_TAB:
			switch_mode()
		KEY_R:
			input.body.steering.recalibrate()
		KEY_ENTER, KEY_KP_ENTER:
			_defeat.confirm()
		KEY_SPACE:
			toggle_pause()
		KEY_ESCAPE:
			get_tree().quit()
		_:
			return
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventJoypadButton
	if button == null or not button.pressed:
		return
	match button.button_index:
		JOY_BUTTON_A:
			_defeat.confirm()
		JOY_BUTTON_START:
			toggle_pause()


## Avec le corps, le combat attend que la posture droite soit mesurée.
func can_fight() -> bool:
	return input.mode != InputMode.MOTION or input.body.steering.is_calibrated()


func _process(delta: float) -> void:
	var axis := input.read_axis() # lu même en pause : la posture reste suivie
	if paused:
		_pause.tick(delta, input.mode)
	var dt := 0.0 if paused else minf(delta, BoatMotion.MAX_STEP)
	if not paused:
		_time += delta
	if _bench and input.mode != InputMode.MOTION:
		axis = signf(sin(_time * 1.5)) # mesure sans joueur : va-et-vient
	if not paused:
		motion.update(0.0 if battle.over else axis, dt)

	var boat_size := PlayLayout.boat_size(size)
	var half_rail := PlayLayout.half_rail(size)
	var sea_speed := PlayLayout.sea_speed(boat_size)
	_boat.position = Vector2(size.x / 2.0 + motion.position * half_rail,
			size.y * PlayLayout.BOAT_Y + PlayLayout.bob(_time, boat_size))
	_boat.scale = Vector2.ONE * boat_size / (_boat.texture.get_width() / float(_boat.hframes))
	SpriteCatalog.set_heading(_boat, motion.heading)
	_sea.advance(dt, sea_speed)
	_wake.visible = not battle.over
	_wake.advance(dt, _boat.position, boat_size, motion.heading, motion.velocity * half_rail, sea_speed)
	_fight(dt, half_rail)
	_update_interface(dt)


func _fight(dt: float, half_rail: float) -> void:
	started = started or (_time >= INTRO_TIME and can_fight())
	_fit_battle()
	var sea_speed := 0.0
	if started and can_fight() and not paused:
		sea_speed = PlayLayout.SEA_SPEED
		_since_flame += dt
		battle.update(dt, Vector2(motion.position * half_rail / _px, 0.0), motion.heading, sea_speed)
		_fleet.refresh(battle, dt)
	_fx.refresh(battle, dt, sea_speed)
	if not battle.over:
		_flash = maxf(_flash - dt * 3.0, 0.0)
		_boat.modulate = Color.WHITE.lerp(Color(1.0, 0.35, 0.3), _flash)


## Accorde le terrain à la taille de la fenêtre.
func _fit_battle() -> void:
	_px = BoatWake.unit(PlayLayout.boat_size(size))
	if _px <= 0.0:
		return
	battle.top = -size.y * PlayLayout.BOAT_Y / _px
	battle.bottom = size.y * (1.0 - PlayLayout.BOAT_Y) / _px
	battle.half_width = PlayLayout.half_rail(size) / _px
	for view: Node2D in [_fleet, _fx]:
		view.position = Vector2(size.x / 2.0, size.y * PlayLayout.BOAT_Y)
		view.scale = Vector2.ONE * _px


func _on_fired(shell: Shell) -> void:
	if shell.weapon.flame:
		if _since_flame > 0.25:
			_since_flame = 0.0
			_sounds.play("flame")
		return
	_fx.muzzle(shell.position)
	_sounds.play("cannon", 0.0 if shell.from_player else -6.0)


func _on_shell_hit(shell: Shell) -> void:
	if not shell.from_player:
		_flash = 1.0
	if shell.weapon.flame:
		return
	_fx.hit(shell.position)
	_sounds.play("hit")


func _on_shell_missed(at: Vector2) -> void:
	_fx.splash(at)
	_sounds.play("miss")


func _on_enemy_sunk(enemy: Enemy) -> void:
	_fleet.sink(enemy)
	if enemy.kind == "kamikaze":
		_fx.explode(enemy.position)
		_sounds.play("explosion")
	else:
		_fx.sink(enemy.position)
		_sounds.play("sink")


func _on_rammed(enemy: Enemy) -> void:
	_flash = 1.0
	_on_enemy_sunk(enemy)
	_sounds.play("crash")


func _on_pickup_taken(pickup: Pickup) -> void:
	_sounds.play("repair" if pickup.kind == Pickup.PLANKS else "pickup")


func _on_defeated() -> void:
	_fx.sink(battle.player)
	_sounds.play("sink")
	FleetView.sink_sprite(_boat)
	_defeat.open(battle.score, battle.elapsed)


func _update_interface(dt: float) -> void:
	var body_mode := input.mode == InputMode.MOTION
	_badge.display(input.mode, PlayerInput.gamepad_connected(), input.body.status_key() if body_mode else "")
	_camera_panel.visible = body_mode
	if body_mode:
		_camera_panel.refresh(input.body)
	if started:
		%Title.modulate.a = move_toward(%Title.modulate.a, 0.0, dt)
		%Tagline.modulate.a = %Title.modulate.a
	else:
		%Title.modulate.a = PlayLayout.fade_in(_time, TEXT_DELAY)
		%Tagline.modulate.a = PlayLayout.fade_in(_time, TEXT_DELAY + 0.6)
	_hud.visible = started
	_hud.display(battle.life, battle.score, battle.elapsed)
	if battle.over:
		_defeat.tick(dt, input.mode)
	%Interface.modulate.a = PlayLayout.fade_in(_time, TEXT_DELAY)
