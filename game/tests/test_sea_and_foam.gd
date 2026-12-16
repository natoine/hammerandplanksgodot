extends GutTest
## Porté de SeaWavesTest, SeaShaderSourceTest, FoamParticlesTest, BoatWakeTest et LaunchAnimationTest.

const SIZE := 500.0 ## Côté de l'image du bateau : 1 unité de l'ancien jeu = 120 pixels.


func _random() -> RandomNumberGenerator:
	var random := RandomNumberGenerator.new()
	random.seed = 42
	return random


func _foam(capacity := 64) -> FoamParticles:
	return FoamParticles.new(capacity, _random())


func _alive(f: FoamParticles) -> Array[int]:
	var found: Array[int] = []
	for i in f.capacity:
		if f.lives[i] > 0.0:
			found.append(i)
	return found


func test_sea_keeps_the_old_material_and_colors() -> void:
	var w := SeaWaves.new()
	assert_eq([w.phase_speed, w.perlin_params, w.foam_band], [0.2, Vector2(2.0, 0.5), Vector3(1.0, 0.02, 0.02)])
	# Gris moyen de la texture (94, 171, 187) ramené vers la mer de la capture (81, 124, 150).
	var graded := (Vector3(94, 171, 187) / 255.0 * w.grade_scale + w.grade_offset) * 255.0
	assert_almost_eq(graded, Vector3(81, 124, 150), Vector3.ONE * 2.0)


func test_sea_phase_and_noise_stay_in_the_noise_period() -> void:
	var w := SeaWaves.new()
	assert_almost_eq(w.phase(10.0), 2.0, 1e-4)
	for t: float in [0.0, 1445.0, 1e6]:
		assert_between(w.phase(t), 0.0, 288.9999)
	assert_almost_eq(w.noise_offset(1000.0, 1000.0), w.noise_scale.y, 1e-4, "le bruit suit la texture")
	assert_between(w.noise_offset(1e7, 1000.0), 0.0, 288.9999)


func test_foam_only_on_wave_crests() -> void:
	var w := SeaWaves.new()
	assert_almost_eq(w.foam_weight(1.0), 1.0, 1e-4)
	assert_eq([w.foam_weight(0.9), w.foam_weight(0.0)], [0.0, 0.0])
	assert_between(w.foam_weight(0.97), 0.01, 0.99)


func test_sea_uniforms_match_the_shader() -> void:
	var values := SeaWaves.new().uniforms(Vector2(1280, 720), Vector2(768, 1080), 1.0, 5000.0)
	var expected: Array = values.keys() + ["sea_texture"]
	var declared := (load("res://sea/sea.gdshader") as Shader).get_shader_uniform_list().map(
			func(uniform: Dictionary) -> String: return uniform.name)
	expected.sort()
	declared.sort()
	assert_eq(declared, expected)
	assert_almost_eq(values.tile_height, 1800.0, 1e-3)
	assert_between(values.sea_offset, 0.0, 1799.999)
	assert_almost_eq(values.parallax_px, 21.6, 1e-3)


func test_emission_rate_carries_the_fraction() -> void:
	var f := _foam()
	for i in 10:
		f.emit(0.1, 25.0, Vector2.ZERO, 10.0, 5.0)
	assert_eq(f.alive_count(), 25)
	f.emit(0.02, 25.0, Vector2.ZERO, 10.0, 5.0)
	assert_eq(f.alive_count(), 25, "une demi-particule : rien encore")
	f.emit(5.0, 0.0, Vector2.ZERO, 1.0, 1.0)
	assert_eq(f.alive_count(), 25)


func test_particles_die_and_clear() -> void:
	var f := _foam()
	f.burst(10, Vector2.ZERO, 1.0, 5.0)
	f.update(0.5)
	assert_eq(f.alive_count(), 10)
	f.update(1.0)
	assert_eq(f.alive_count(), 0)
	f.burst(10, Vector2.ZERO, 1.0, 5.0)
	f.clear()
	assert_eq(f.alive_count(), 0)


func test_oldest_particles_are_recycled() -> void:
	var f := _foam(8)
	f.burst(8, Vector2.ZERO, 10.0, 5.0)
	f.update(1.0)
	f.burst(3, Vector2.ZERO, 10.0, 5.0)
	assert_eq(f.alive_count(), 8)
	assert_eq(Array(f.ages).count(0.0), 3)


func test_velocity_and_drift_move_particles() -> void:
	var f := _foam()
	f.burst(1, Vector2.ZERO, 10.0, 5.0, {"velocity": Vector2(10, 0)})
	f.update(1.0, Vector2(0, 20))
	assert_almost_eq(f.positions[0], Vector2(10, 20), Vector2.ONE * 1e-3)


func test_birth_shapes() -> void:
	var f := _foam()
	f.burst(50, Vector2(100, 100), 10.0, 5.0, {"spread": 4.0, "rotation": 20.0, "radial_speed": 5.0})
	var before: Array[float] = []
	for i in _alive(f):
		before.append(f.positions[i].distance_to(Vector2(100, 100)))
		assert_eq(f.rotation_of(i), 20.0)
	assert_lte(before.max(), 4.001)
	f.update(1.0)
	for i in _alive(f):
		assert_gt(f.positions[i].distance_to(Vector2(100, 100)), before[i])
	var g := _foam()
	g.burst(60, Vector2(100, 50), 10.0, 5.0, {"line": Vector2(30, 0)})
	var xs: Array[float] = []
	for i in _alive(g):
		assert_almost_eq(g.positions[i].y, 50.0, 1e-4)
		xs.append(g.positions[i].x)
	assert_between(xs.min(), 70.0, 90.0)
	assert_between(xs.max(), 110.0, 130.0)


func test_opacity_size_and_spin_over_life() -> void:
	var f := _foam()
	assert_eq([f.alpha_at(0.0), f.alpha_at(0.3), f.alpha_at(1.0)], [1.0, 1.0, 0.0])
	assert_almost_eq(f.alpha_at(0.65), 0.5, 1e-4)
	var wake := BoatWake.new(_random())
	assert_almost_eq(wake.trail.scale_at(0.0), 0.46, 1e-4)
	assert_almost_eq(wake.trail.scale_at(0.455), 0.91, 0.01) # ancienne courbe : 0,91 à 45 % de la vie
	assert_almost_eq(wake.trail.scale_at(1.0), 1.0, 1e-4)
	assert_almost_eq(wake.splash.scale_at(0.5), 0.5, 1e-4)
	wake.splash.burst(1, Vector2.ZERO, 10.0, 5.0)
	wake.splash.update(1.0)
	assert_almost_eq(wake.splash.rotation_of(0), -45.0, 1e-3)
	wake.free()


func test_plates_are_flipped_at_random() -> void:
	var f := _foam(200)
	f.burst(200, Vector2.ZERO, 10.0, 5.0)
	for axis in 2:
		var flipped := Array(f.flips).filter(func(flip: Vector2) -> bool: return flip[axis] < 0.0).size()
		assert_between(flipped, 60, 140)


func test_buffer_holds_alive_particles_first() -> void:
	var f := _foam(4)
	f.burst(2, Vector2(7, 9), 1.0, 10.0)
	f.lives[0] = 0.0
	var buffer := PackedFloat32Array()
	buffer.resize(48)
	assert_eq(f.fill_buffer(buffer, Color(0.5, 1, 1, 0.25), 0.5), 1)
	assert_eq([buffer[3], buffer[7], buffer[8], buffer[11]], [7.0, 9.0, 0.5, 0.25])
	assert_almost_eq(absf(buffer[5]), absf(buffer[0]) * 0.5, 1e-4)


func _advance(w: BoatWake, frames: int, lateral := 0.0, sea := 10.0) -> void:
	for i in frames:
		w.advance(1.0 / 60.0, Vector2.ZERO, SIZE, 0.0, lateral, sea)


func test_wake_rates_follow_the_old_game() -> void:
	assert_almost_eq(BoatWake.old_game_speed(Vector2(360, 480), SIZE), 5.0, 1e-4)
	var still: BoatWake = add_child_autofree(BoatWake.new(_random()))
	var fast: BoatWake = add_child_autofree(BoatWake.new(_random()))
	_advance(still, 60)
	_advance(fast, 60, 360.0)
	assert_between(still.trail.alive_count(), 180, 220)
	assert_gt(still.splash.alive_count(), 380)
	assert_gt(fast.trail.alive_count(), still.trail.alive_count() * 1.4)
	still.clear()
	assert_eq(still.trail.alive_count() + still.splash.alive_count(), 0)


func test_hull_points_follow_the_heading() -> void:
	var bow := BoatWake.hull_point(0.0, 100.0, 0.3)
	var stern := BoatWake.hull_point(0.0, 100.0, -0.26)
	assert_almost_eq(bow.x, 0.0, 1e-4)
	assert_lt(bow.y, stern.y, "proue en haut")
	assert_gt(BoatWake.hull_point(45.0, 100.0, 0.3).x, 0.0, "cap à droite")
	assert_lt(BoatWake.hull_point(45.0, 100.0, -0.26).x, 0.0)
	assert_almost_eq(BoatWake.direction(0.0), Vector2(0, -BoatWake.FORESHORTENING), Vector2.ONE * 1e-5)
	assert_almost_eq(BoatWake.beam(0.0), Vector2(1, 0), Vector2.ONE * 1e-5)
	assert_almost_eq(FoamView.BILLBOARD_SQUASH, cos(deg_to_rad(57.8)), 0.01)


func test_layout_keeps_the_hull_in_the_corridor() -> void:
	for view: Vector2 in [Vector2(1280, 720), Vector2(2560, 1080), Vector2(1280, 800), Vector2(600, 900)]:
		var boat := PlayLayout.boat_size(view)
		assert_almost_eq(boat * BoatWake.BOAT_LENGTH, PlayLayout.corridor_width(view) / 6.0, 1e-3)
		assert_between(PlayLayout.half_rail(view) + boat * PlayLayout.HULL_WIDTH / 2.0, 1.0, PlayLayout.corridor_width(view) / 2.0)
	assert_eq(PlayLayout.half_rail(Vector2.ZERO), 0.0)


func test_sea_speed_swell_and_fade() -> void:
	assert_almost_eq(PlayLayout.sea_speed(500.0), 0.4 * 0.6 * 500.0, 1e-3)
	assert_almost_eq(PlayLayout.bob(0.7, 400.0), PlayLayout.bob(0.7 + PlayLayout.BOB_PERIOD, 400.0), 0.01)
	assert_almost_eq(PlayLayout.bob(PlayLayout.BOB_PERIOD / 4.0, 400.0), 6.0, 1e-3)
	assert_eq([PlayLayout.fade_in(0.0), PlayLayout.fade_in(0.5, 1.0), PlayLayout.fade_in(100.0)], [0.0, 0.0, 1.0])
	assert_almost_eq(PlayLayout.fade_in(0.6), 0.5, 1e-3)
