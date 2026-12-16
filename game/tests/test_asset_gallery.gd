extends GutTest
## Test d'interface de la galerie des sprites.

const SCREEN := Vector2(1280, 720)


func after_each() -> void:
	TranslationServer.set_locale("en")


func _open() -> Control:
	var scene: Control = load("res://gallery/asset_gallery.tscn").instantiate()
	add_child_autofree(scene)
	scene.set_anchors_preset(Control.PRESET_TOP_LEFT)
	scene.size = SCREEN
	return scene


func _press(scene: Control, key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	scene._unhandled_key_input(event)


func test_pages_show_every_sprite_once_on_screen() -> void:
	var scene := _open()
	var seen := {}
	for i in scene.GROUPS.size():
		assert_eq(String(scene.sprites[0].name), "player", "le joueur sert d'échelle")
		for sprite: Sprite2D in scene.sprites.slice(1):
			assert_false(seen.has(sprite.name), sprite.name)
			seen[sprite.name] = true
			assert_true(Rect2(Vector2.ZERO, SCREEN).has_point(sprite.position), sprite.name)
		_press(scene, KEY_RIGHT)
	assert_eq(scene.page, 0, "retour à la première page")
	assert_eq(seen.size(), SpriteCatalog.entries().size() - 1)


func test_left_arrow_goes_to_last_page() -> void:
	var scene := _open()
	_press(scene, KEY_LEFT)
	assert_eq(scene.page, scene.GROUPS.size() - 1)


func test_title_in_both_languages() -> void:
	for expected: Array in [["fr", "Ennemis (1/5)"], ["en", "Enemies (1/5)"]]:
		TranslationServer.set_locale(expected[0])
		assert_eq(_open().get_node("%Title").text, expected[1])


func test_layout_is_empty_when_it_does_not_fit() -> void:
	var gallery: GDScript = load("res://gallery/asset_gallery.gd")
	assert_eq(gallery.layout(["boss"] as Array[String], 96.0, Vector2(200, 200)).size(), 0)
	assert_eq(gallery.layout(["boss"] as Array[String], 96.0, Vector2(1280, 1280)).size(), 1)
