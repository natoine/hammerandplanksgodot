extends GutTest
## Test d'interface de l'écran de contrôle, sans webcam.


func after_each() -> void:
	TranslationServer.set_locale("en")


func test_missing_camera_message_in_both_languages() -> void:
	for expected: Array in [["fr", "Aucune caméra trouvée"], ["en", "No camera found"]]:
		TranslationServer.set_locale(expected[0])
		var scene: Control = load("res://diagnostics/pose_diagnostics.tscn").instantiate()
		scene.set("_camera", 999)
		add_child(scene)
		var status: Label = scene.get_node("%Status")
		for i in 60:
			if status.text.begins_with(expected[1]):
				break
			await wait_seconds(0.05)
		assert_string_starts_with(status.text, expected[1])
		scene.queue_free()
		await wait_process_frames(2)
