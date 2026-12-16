extends GutTest
## Règles du combat, sans affichage.

const STEP := 1.0 / 60.0

var battle: Battle


func before_each() -> void:
	battle = _battle(7)


func _battle(game_seed: int) -> Battle:
	var random := RandomNumberGenerator.new()
	random.seed = game_seed
	return Battle.new(random)


## Combat sans vagues : seulement les ennemis posés par le test.
func _quiet() -> void:
	battle.waves._wait = INF


func _place(kind: String, at: Vector2) -> Enemy:
	var enemy := battle.spawn(kind)
	enemy.position = at
	return enemy


func _run(seconds: float, at := Vector2.ZERO) -> void:
	for i in roundi(seconds / STEP):
		battle.update(STEP, at, 0.0, 1.0)


func test_headings_and_sides() -> void:
	assert_almost_eq(Hull.heading_of(Vector2.RIGHT), 90.0, 1e-3)
	assert_almost_eq(Hull.forward(90.0), Vector2.RIGHT, Vector2.ONE * 1e-5)
	assert_eq(Hull.side_of(Vector2.ZERO, 0.0, Vector2(5, -1)), 1)
	assert_eq(Hull.side_of(Vector2.ZERO, 0.0, Vector2(-5, -5)), -1)
	assert_eq(Hull.side_of(Vector2.ZERO, 0.0, Vector2(0.5, -5)), 0, "angle mort devant")
	assert_eq(Hull.side_of(Vector2.ZERO, 0.0, Vector2(0, 5)), 0, "angle mort derrière")
	assert_eq(Hull.side_of(Vector2.ZERO, 45.0, Vector2(0, -5)), -1, "le cap compte")
	assert_eq(Hull.side_of(Vector2.ZERO, 0.0, Vector2.ZERO), 0)


func test_lead_meets_a_moving_target() -> void:
	var target := Vector2(5, -4)
	var velocity := Vector2(-1, 1.5)
	var direction := Hull.lead(Vector2.ZERO, target, velocity, 12.0)
	var closest := INF
	for i in 200:
		var t := i * 0.005
		closest = minf(closest, (direction * 12.0 * t).distance_to(target + velocity * t))
	assert_lt(closest, 0.05)
	assert_almost_eq(Hull.lead(Vector2.ZERO, Vector2(3, 0), Vector2(20, 0), 10.0), Vector2.RIGHT, Vector2.ONE * 1e-5,
			"cible trop rapide : tir direct")


func test_cannons_fire_at_enemies_abeam_at_the_old_rate() -> void:
	_quiet()
	battle.invincible = true
	var enemy := _place("skiff", Vector2(4, -2))
	enemy.life = 1000
	watch_signals(battle)
	for i in roundi(3.0 / STEP):
		enemy.position = Vector2(4, -2)
		battle.update(STEP, Vector2.ZERO, 0.0, 1.0)
	var mine := 0
	for i in get_signal_emit_count(battle, "fired"):
		mine += int(get_signal_parameters(battle, "fired", i)[0].from_player)
	assert_eq(mine, 3, "tirs à 0 ; 1,25 et 2,5 s, d'un seul bord")


func test_no_shot_at_targets_ahead_too_far_hidden_or_underwater() -> void:
	_quiet()
	for at: Vector2 in [Vector2(0, -5), Vector2(6, -8), Vector2(2, battle.top - 1.0)]:
		battle.enemies.clear()
		_place("skiff", at)
		assert_null(battle.target_on(1), str(at))
	battle.enemies.clear()
	_place("submarine", Vector2(3, -3)).depth = 0.5
	assert_null(battle.target_on(1))
	battle.enemies[0].depth = 0.0
	assert_eq(battle.target_on(1), battle.enemies[0])
	assert_null(battle.target_on(-1))


func test_a_hit_sinks_the_skiff_and_drops_planks() -> void:
	_quiet()
	_place("skiff", Vector2(5, -3))
	watch_signals(battle)
	_run(1.0)
	assert_signal_emit_count(battle, "enemy_sunk", 1)
	assert_eq(battle.score, 50)
	assert_eq(battle.pickups.size(), 2)
	assert_eq(battle.pickups[0].kind, Pickup.PLANKS)
	assert_true(battle.enemies.is_empty())


func test_planks_repair_without_exceeding_the_maximum() -> void:
	_quiet()
	battle.life = 50
	for kind: String in [Pickup.PLANKS, Pickup.BARREL]:
		battle.pickups.append(Pickup.new(kind, Vector2(1, -1), RandomNumberGenerator.new()))
	_run(1.0)
	assert_eq([battle.life, battle.score, battle.pickups.size()], [55, 20, 0])
	battle.life = 98
	battle.pickups.append(Pickup.new(Pickup.PLANKS, Vector2.ZERO, RandomNumberGenerator.new()))
	_run(STEP)
	assert_eq(battle.life, Battle.MAX_LIFE)


func test_distant_pickups_drift_away() -> void:
	_quiet()
	battle.pickups.append(Pickup.new(Pickup.BARREL, Vector2(5, 3), RandomNumberGenerator.new()))
	_run(1.0)
	assert_almost_eq(battle.pickups[0].position.y, 4.0, 0.01)
	_run(2.0)
	assert_true(battle.pickups.is_empty())
	assert_eq(battle.score, 0)


func test_ramming_damages_and_gives_nothing() -> void:
	for expected: Array in [["skiff", 80], ["kamikaze", 70], ["submarine", 90]]:
		battle = _battle(1)
		_quiet()
		var enemy := _place(expected[0], Vector2(0, -0.5))
		enemy._age = 5.0 # sous-marin en surface
		enemy.cooldown = 1.0
		watch_signals(battle)
		_run(STEP)
		assert_eq(battle.life, expected[1], expected[0])
		assert_signal_emitted(battle, "rammed")
		assert_eq([battle.score, battle.pickups.size()], [0, 0])


func test_enemy_shell_hits_and_can_be_dodged() -> void:
	_quiet()
	battle.shells.append(Shell.new(Weapon.enemy_cannon, Vector2(0, -5), Vector2.DOWN, false))
	_run(1.0)
	assert_eq(battle.life, 90)
	battle.shells.append(Shell.new(Weapon.enemy_cannon, Vector2(0, -5), Vector2.DOWN, false))
	watch_signals(battle)
	_run(1.5, Vector2(2, 0))
	assert_eq(battle.life, 90)
	assert_signal_emit_count(battle, "shell_missed", 1)
	assert_true(battle.shells.is_empty())


func test_fast_shells_do_not_jump_over_a_hull() -> void:
	_quiet()
	battle.shells.append(Shell.new(Weapon.enemy_cannon, Vector2(-2, 0), Vector2.RIGHT, false))
	battle.update(0.6, Vector2.ZERO, 0.0, 1.0)
	assert_eq(battle.life, 90)


func test_skiff_fires_from_ahead_only() -> void:
	_quiet()
	_place("skiff", Vector2(0.2, -4)).cooldown = 0.0
	_run(STEP)
	assert_eq(battle.shells.size(), 1)
	battle.shells.clear()
	battle.enemies.clear()
	_place("skiff", Vector2(0, 2)).cooldown = 0.0
	_run(STEP)
	assert_true(battle.shells.is_empty())


func test_submarine_dives_then_burns_at_close_range() -> void:
	for expected: Array in [[0.5, 0.5], [2.0, 1.0], [4.5, 0.5], [5.0, 0.0], [7.9, 0.0], [10.0, 1.0]]:
		assert_almost_eq(Enemy.depth_at(expected[0]), expected[1], 1e-5, str(expected[0]))
	_quiet()
	var submarine := _place("submarine", Vector2(0, -3.5))
	submarine._age = 2.0
	_run(0.5)
	assert_true(battle.shells.is_empty())
	submarine._age = 5.0
	submarine.position = Vector2(0, -3.5)
	_run(0.5)
	assert_true(battle.shells[0].weapon.flame)
	assert_between(battle.life, 90, 99, "brûle peu à peu")


func test_submerged_submarine_passes_under_the_boat() -> void:
	_quiet()
	_place("submarine", Vector2(0, -1))._age = 1.5
	_run(1.5)
	assert_eq(battle.life, Battle.MAX_LIFE)


func test_kamikaze_chases_the_player() -> void:
	_quiet()
	var kamikaze := _place("kamikaze", Vector2(-5, -8))
	_run(2.5, Vector2(4, 0))
	assert_gt(kamikaze.position.x, -3.0)
	assert_almost_eq(kamikaze.velocity.length(), 2.5, 0.2)


func test_defeat_happens_once_and_freezes_the_score() -> void:
	_quiet()
	watch_signals(battle)
	battle.hurt(99)
	assert_false(battle.over)
	battle.shells.append(Shell.new(Weapon.player_cannon, Vector2(3, -3), Vector2.UP, true))
	_place("skiff", Vector2(3, -6))
	battle.hurt(50)
	battle.hurt(50)
	_run(1.0)
	assert_eq(battle.life, 0)
	assert_signal_emit_count(battle, "defeated", 1)
	assert_signal_emit_count(battle, "enemy_sunk", 1)
	assert_eq([battle.score, battle.pickups.size()], [0, 0])


func test_invincible_boat_for_measures() -> void:
	battle.invincible = true
	battle.hurt(500)
	assert_eq([battle.life, battle.over], [Battle.MAX_LIFE, false])


func test_waves_follow_the_old_order_then_grow() -> void:
	assert_eq(Waves.content(0), {"skiff": 1})
	assert_eq(Waves.content(4), {"skiff": 3, "submarine": 1})
	var size := Waves.ORDER.size()
	assert_eq(Waves.content(size), {"skiff": 4, "submarine": 1}, "un skiff de plus au premier tour")
	assert_eq(Waves.content(size + 3), {"kamikaze": 2, "skiff": 1})
	assert_eq(Waves.ORDER[4], {"skiff": 3, "submarine": 1}, "l'ordre d'origine reste intact")


func test_waves_wait_for_the_previous_one() -> void:
	var waves := Waves.new()
	assert_eq(waves.update(Waves.CALM - 0.1, 0), "")
	assert_eq(waves.update(0.2, 0), "skiff")
	for i in 100:
		assert_eq(waves.update(0.1, 1), "", "un ennemi est encore là")
	assert_eq(waves.update(Waves.PAUSE / 2.0, 0), "")
	assert_eq(waves.update(Waves.PAUSE, 0), "skiff")
	assert_eq(waves.number, 2)
	assert_eq(waves.update(Waves.SPAWN_INTERVAL, 1), "skiff", "la vague 2 a deux skiffs")


func test_enemies_stay_in_the_corridor_and_leave_at_the_bottom() -> void:
	_quiet()
	for i in 12:
		battle.spawn("skiff")
	battle.invincible = true
	for i in 1200:
		battle.update(STEP, Vector2(0, 100), 0.0, 1.0)
		for enemy in battle.enemies:
			assert_between(enemy.position.x, -battle.half_width - 0.5, battle.half_width + 0.5)
	assert_true(battle.enemies.is_empty())
	assert_eq(battle.score, 0)


## Partie complète : immobile, on finit par couler ; en suivant les ennemis, on tient bien plus longtemps.
func test_simulated_games() -> void:
	var still := _play(battle, false)
	assert_between(still, 15.0, 119.0)
	assert_gt(battle.score, 0)
	assert_gt(_play(_battle(7), true), still + 30.0)


## Durée de la partie, limitée à 2 minutes.
func _play(game: Battle, moving: bool) -> float:
	game.spawn_barrels()
	var motion := BoatMotion.new()
	var time := 0.0
	while not game.over and time < 120.0:
		time += STEP
		motion.update(signf(sin(time * 1.5)) if moving else 0.0, STEP)
		game.update(STEP, Vector2(motion.position * game.half_width, 0.0), motion.heading, 1.0)
	return time


func test_elapsed_time_stops_at_defeat() -> void:
	_quiet()
	assert_eq(battle.elapsed, 0.0)
	_run(2.0)
	assert_almost_eq(battle.elapsed, 2.0, 1e-3)
	battle.hurt(Battle.MAX_LIFE)
	_run(1.0)
	assert_almost_eq(battle.elapsed, 2.0, 1e-3)
