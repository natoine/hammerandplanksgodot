extends GutTest


func after_each() -> void:
	TranslationServer.set_locale("en")


func test_frame_is_the_closest_to_the_heading() -> void:
	# Planches tournées dans le sens inverse des aiguilles d'une montre : image 8 = proue à gauche.
	for expected: Array in [[0.0, 0, 0.0], [-90.0, 8, 0.0], [90.0, 24, 0.0], [180.0, 16, 0.0], [360.0, 0, 0.0],
			[5.0, 0, 5.0], [-14.0, 1, -2.75], [355.0, 0, -5.0]]:
		var pose := SpriteCatalog.frame_for(expected[0], 32)
		assert_eq(pose.frame, expected[1], "cap %s" % expected[0])
		assert_almost_eq(pose.rest, expected[2], 0.001, "cap %s" % expected[0])


func test_rest_never_exceeds_half_a_step() -> void:
	for heading in range(-720, 720, 7):
		assert_lte(absf(SpriteCatalog.frame_for(heading, 32).rest), 5.6251)


func test_single_image_never_turns() -> void:
	assert_eq(SpriteCatalog.frame_for(123.0, 1), {"frame": 0, "rest": 0.0})


func test_unknown_sprite_is_null() -> void:
	assert_null(SpriteCatalog.create("inconnu", 96.0))


func test_every_sprite_matches_its_sheet_and_is_not_empty() -> void:
	assert_gt(SpriteCatalog.entries().size(), 60)
	for id: String in SpriteCatalog.entries():
		var entry: Dictionary = SpriteCatalog.entries()[id]
		var sprite := SpriteCatalog.create(id, entry.px_per_unit)
		var sheet := sprite.texture.get_image()
		var side := int(entry.size)
		assert_eq(sheet.get_size(), Vector2i(sprite.hframes * side, sprite.vframes * side), id)
		assert_eq(sheet.get_pixel(0, 0).a, 0.0, "%s : coin opaque" % id)
		for i in int(entry.frames):
			var cell := Rect2i(i % sprite.hframes * side, i / sprite.hframes * side, side, side)
			assert_true(sheet.get_region(cell).get_used_rect().has_area(), "%s : image %d vide" % [id, i])
		sprite.free()


func test_same_scale_for_all() -> void:
	# Largeur à l'écran du bateau du joueur : environ une unité de l'ancien jeu, quelle que soit la densité du rendu.
	var sprite := SpriteCatalog.create("player", 100.0)
	var entry: Dictionary = SpriteCatalog.entries().player
	var used := sprite.texture.get_image().get_region(Rect2i(0, 0, int(entry.size), int(entry.size))).get_used_rect()
	assert_almost_eq(used.size.x * sprite.scale.x, 100.0, 8.0)
	sprite.free()


func test_labels_are_translated() -> void:
	assert_eq(SpriteCatalog.label_of("reef_03"), ["SPRITE_REEF", "3"] as Array[String])
	assert_eq(SpriteCatalog.label_of("iceberg_big_12"), ["SPRITE_ICEBERG_BIG", "12"] as Array[String])
	assert_eq(SpriteCatalog.label_of("skiff"), ["SPRITE_SKIFF", ""] as Array[String])
	for locale: String in ["en", "fr"]:
		TranslationServer.set_locale(locale)
		for id: String in SpriteCatalog.entries():
			var key := SpriteCatalog.label_of(id)[0]
			assert_ne(tr(key), key, locale)
