extends GutTest
## Porté de BoatMotionTest.kt et SmoothDampTest.kt. Cap positif vers la droite (l'inverse de la version Kotlin).

const DT := 1.0 / 60.0
const M := BoatMotion.Mode


func _run(m: BoatMotion, axis: float, seconds: float) -> void:
	for i in int(seconds * 60.0 + 0.001):
		m.update(axis, DT)


func test_starts_still_in_momentum_mode() -> void:
	var m := BoatMotion.new()
	assert_eq(m.control, M.MOMENTUM)
	assert_almost_eq(BoatMotion.MAX_SPEED, 0.375, 1e-6)
	assert_eq([m.position, m.velocity, m.heading], [0.0, 0.0, 0.0])


func test_momentum_push_grows_while_held() -> void:
	var m := BoatMotion.new()
	var speeds: Array[float] = []
	for i in 36:
		m.update(1.0, DT)
		speeds.append(m.velocity)
	assert_gt(speeds[35] - speeds[25], (speeds[10] - speeds[0]) * 1.3)


func test_momentum_reaches_the_edge_in_two_to_three_seconds() -> void:
	var m := BoatMotion.new()
	assert_almost_eq(m.momentum.max_speed, BoatMotion.MAX_SPEED * 2.0, 1e-6)
	_run(m, 1.0, 1.0)
	assert_between(m.position, 0.3, 0.6)
	_run(m, 1.0, 1.5)
	assert_gt(m.position, 0.95)
	_run(m, 1.0, 1.5)
	assert_gt(m.position, 0.9, "en poussant on reste sur le côté")


func test_momentum_never_exceeds_top_speed() -> void:
	for factor: float in [1.0, 0.5]:
		var m := BoatMotion.new(M.MOMENTUM, factor)
		var fastest := 0.0
		for i in 300:
			m.update(1.0, DT)
			fastest = maxf(fastest, absf(m.velocity))
		assert_lte(fastest, 0.75 * factor + 1e-4)


func test_momentum_release_glides_then_returns_to_center() -> void:
	var m := BoatMotion.new()
	_run(m, -1.0, 1.0)
	var released := m.position
	_run(m, 0.0, 0.1)
	assert_lt(m.position, released, "glisse sur son élan")
	_run(m, 0.0, 4.0)
	assert_eq([m.position, m.velocity], [0.0, 0.0])


func test_momentum_return_is_slower_and_capped() -> void:
	var m := BoatMotion.new()
	var out := 0.0
	while m.position < 0.95 and out < 10.0:
		m.update(1.0, DT)
		out += DT
	_run(m, 1.0, 2.0)
	var back := 0.0
	var fastest := 0.0
	while m.position > 0.05 and back < 10.0:
		m.update(0.0, DT)
		back += DT
		fastest = maxf(fastest, -m.velocity)
	assert_between(back, out * 1.1, out * 1.6)
	assert_lte(fastest, 0.75 * 0.6 + 1e-5)


func test_momentum_return_cap_follows_speed_factor() -> void:
	var m := BoatMotion.new(M.MOMENTUM, 0.5)
	_run(m, 1.0, 8.0)
	var fastest := 0.0
	for i in 240:
		m.update(0.0, DT)
		fastest = maxf(fastest, -m.velocity)
	assert_between(fastest, 0.01, 0.75 * 0.6 * 0.5 + 1e-5)


func test_momentum_outward_glide_is_not_capped() -> void:
	var m := BoatMotion.new()
	_run(m, 1.0, 1.2)
	assert_gt(m.velocity, 0.45)
	m.update(0.0, DT)
	assert_gt(m.velocity, 0.45 * 0.9)


func test_momentum_return_does_not_overshoot() -> void:
	var m := BoatMotion.new()
	_run(m, 1.0, 1.5)
	var lowest := 1.0
	for i in 300:
		m.update(0.0, DT)
		lowest = minf(lowest, m.position)
	assert_gte(lowest, 0.0)


func test_momentum_without_centering_stays_where_it_stops() -> void:
	var m := BoatMotion.new()
	m.momentum.centering = 0.0
	_run(m, 1.0, 1.0)
	_run(m, 0.0, 3.0)
	assert_gt(m.position, 0.3)


func test_momentum_counter_push_brakes_harder_than_release() -> void:
	var glide := BoatMotion.new()
	var brake := BoatMotion.new()
	_run(glide, 1.0, 0.8)
	_run(brake, 1.0, 0.8)
	_run(glide, 0.0, 0.1)
	_run(brake, -1.0, 0.1)
	assert_lt(brake.velocity, glide.velocity * 0.85)


func test_momentum_changing_direction_resets_the_push() -> void:
	var m := BoatMotion.new()
	_run(m, 1.0, 1.0)
	assert_gt(m.hold_time, 0.9)
	m.update(-1.0, DT)
	assert_eq(m.hold_time, 0.0)
	m.update(0.0, DT)
	assert_eq(m.hold_time, 0.0)


func test_momentum_analog_axis_and_noise() -> void:
	var full := BoatMotion.new()
	var half := BoatMotion.new()
	var noise := BoatMotion.new()
	_run(full, 1.0, 0.3)
	_run(half, 0.5, 0.3)
	_run(noise, 0.03, 1.0)
	assert_almost_eq(half.velocity, full.velocity / 2.0, 0.05)
	assert_eq(noise.position, 0.0)


func test_momentum_bounces_off_the_edge_when_released() -> void:
	var m := BoatMotion.new()
	m.momentum.centering = 0.0
	m.momentum.drag = 0.0
	_run(m, 1.0, 0.8)
	var speed := m.velocity
	for i in 600:
		m.update(0.0, DT)
		if m.velocity < 0.0:
			break
	assert_almost_eq(m.velocity, -speed * m.momentum.bounce, 1e-3)


func test_bow_turns_towards_the_movement() -> void:
	var left := BoatMotion.new()
	var right := BoatMotion.new()
	_run(left, -1.0, 0.5)
	_run(right, 1.0, 0.5)
	assert_lt(left.heading, 0.0)
	assert_gt(right.heading, 0.0)


func test_bow_is_diagonal_at_top_speed_and_follows_the_arctangent() -> void:
	var m := BoatMotion.new()
	_run(m, 1.0, 0.2)
	assert_almost_eq(m.target_heading(), rad_to_deg(atan(m.velocity / 0.75)), 0.01)
	_run(m, 1.0, 1.0)
	assert_almost_eq(m.velocity, 0.75, 1e-4)
	assert_almost_eq(m.target_heading(), 45.0, 0.01)
	_run(m, 1.0, 0.3)
	assert_gt(m.heading, 40.0)


func test_bow_turns_gradually_and_straightens() -> void:
	var m := BoatMotion.new(M.POSITION)
	_run(m, 1.0, 0.5)
	assert_lt(absf(m.heading), absf(m.target_heading()))
	var n := BoatMotion.new()
	_run(n, 1.0, 1.0)
	_run(n, 0.0, 6.0)
	assert_eq(n.heading, 0.0)


func test_pushing_against_the_edge_stops_the_boat_bow_straight() -> void:
	var m := BoatMotion.new()
	_run(m, -1.0, 6.0)
	assert_eq([m.position, m.velocity, m.heading], [-1.0, 0.0, 0.0])


func test_every_mode_stays_on_the_rail_with_a_bounded_heading() -> void:
	for mode: BoatMotion.Mode in M.values():
		var m := BoatMotion.new(mode)
		var farthest := 0.0
		var steepest := 0.0
		for i in 1200:
			m.update(-1.0 if i % 600 < 300 else 1.0, DT)
			farthest = maxf(farthest, absf(m.position))
			steepest = maxf(steepest, absf(m.heading))
		assert_between(farthest, 0.8, 1.0, BoatMotion.MODE_NAMES[mode])
		assert_lte(steepest, 45.001)


func test_position_mode_goes_to_the_point_and_back() -> void:
	var m := BoatMotion.new(M.POSITION)
	_run(m, -1.0, 0.8)
	assert_lt(m.position, 0.0)
	assert_lt(m.heading, 0.0)
	_run(m, -1.0, 10.0)
	assert_almost_eq(m.position, -1.0, 0.01)
	_run(m, 0.0, 10.0)
	assert_almost_eq(m.position, 0.0, 0.01)


func test_velocity_mode_stops_in_place() -> void:
	var m := BoatMotion.new(M.VELOCITY)
	_run(m, 1.0, 1.0)
	var moved := m.position
	assert_gt(moved, 0.0)
	_run(m, 0.0, 5.0)
	assert_almost_eq(m.velocity, 0.0, 1e-3)
	assert_between(m.position, moved, 0.999)


func test_force_mode_keeps_its_momentum_then_turns_back() -> void:
	var m := BoatMotion.new(M.FORCE)
	_run(m, 1.0, 0.8)
	var speed := m.velocity
	_run(m, 0.0, 0.5)
	assert_gt(m.velocity, speed * 0.5)
	_run(m, -1.0, 4.0)
	assert_lt(m.position, 0.5)


func test_speed_factor() -> void:
	var fast := BoatMotion.new(M.VELOCITY)
	var slow := BoatMotion.new(M.VELOCITY, 0.5)
	var still := BoatMotion.new(M.POSITION, 0.0)
	for m: BoatMotion in [fast, slow, still]:
		_run(m, 1.0, 1.0)
	assert_lt(slow.position, fast.position)
	assert_almost_eq(still.position, 0.0, 1e-6)
	assert_eq(still.heading, 0.0)


func test_odd_time_steps_and_axes() -> void:
	var m := BoatMotion.new(M.VELOCITY)
	m.update(1.0, 0.0)
	assert_eq(m.position, 0.0)
	m.update(1.0, 10.0)
	assert_lte(m.position, BoatMotion.MAX_SPEED * BoatMotion.MAX_STEP + 1e-6, "longue pause sans saut")
	var wild := BoatMotion.new(M.VELOCITY)
	var normal := BoatMotion.new(M.VELOCITY)
	_run(wild, 5.0, 1.0)
	_run(normal, 1.0, 1.0)
	assert_almost_eq(wild.position, normal.position, 1e-5)


func test_change_mode_and_reset() -> void:
	var m := BoatMotion.new(M.VELOCITY)
	_run(m, 1.0, 1.0)
	m.control = M.POSITION
	_run(m, 0.0, 10.0)
	assert_almost_eq(m.position, 0.0, 0.01)
	_run(m, 1.0, 1.0)
	m.reset()
	assert_eq([m.position, m.velocity, m.heading], [0.0, 0.0, 0.0])


func _damp(max_speed: float, seconds: float, dt := DT, target := 1.0) -> float:
	var damp := SmoothDamp.new(0.6)
	var x := 0.0
	for i in roundi(seconds / dt):
		x = damp.step(x, target, max_speed, dt)
	return x


func test_smooth_damp_matches_unity() -> void:
	assert_almost_eq(_damp(100.0, 5.0), 1.0, 1e-3)
	assert_between(_damp(100.0, 0.6), 0.5, 0.7)
	assert_almost_eq(_damp(100.0, 1.0, 1.0 / 30.0), _damp(100.0, 1.0, 1.0 / 120.0), 0.02)
	assert_lte(_damp(0.5, 2.0, DT, 100.0), 1.0 + 1e-3, "vitesse plafonnée")
	assert_lte(_damp(100.0, 10.0), 1.0, "ne dépasse pas la cible")


func test_smooth_damp_ignores_null_step() -> void:
	var damp := SmoothDamp.new(0.6)
	assert_eq(damp.step(0.3, 1.0, 10.0, 0.0), 0.3)
	assert_eq(damp.velocity, 0.0)
