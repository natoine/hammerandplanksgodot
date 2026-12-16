extends GutTest
## Extension native. Les tests avec le modèle sont ignorés si `scripts/fetch.py` n'a pas été lancé.


func _options() -> Dictionary:
	return PosePaths.tracker_options()


func test_initial_state() -> void:
	var tracker := PoseTracker.new()
	assert_eq(tracker.get_status(), PoseTracker.OFF)
	assert_true(tracker.get_pose().is_empty())
	assert_null(tracker.get_frame(0))
	tracker.stop() # sans effet


func test_missing_model_is_reported() -> void:
	var tracker := PoseTracker.new()
	var options := _options()
	options["network"] = "/nowhere/model.onnx"
	tracker.configure(options)
	assert_true(tracker.analyze(Image.create_empty(64, 48, false, Image.FORMAT_RGB8)).is_empty())
	assert_string_contains(tracker.get_error(), "model not found")


func test_missing_camera_is_reported() -> void:
	var tracker := PoseTracker.new()
	tracker.configure(_options())
	tracker.start(999)
	for i in 100:
		if tracker.get_status() != PoseTracker.LOADING:
			break
		await wait_seconds(0.05)
	assert_eq(tracker.get_status(), PoseTracker.NO_CAMERA)
	tracker.stop()
	assert_eq(tracker.get_status(), PoseTracker.OFF)


## Sans carte graphique utilisable, la pose est calculée sur le processeur.
func test_broken_gpu_falls_back_to_the_processor() -> void:
	if not FileAccess.file_exists(_options()["network"]):
		pending("modèle absent")
		return
	var options := _options()
	assert_true(options.prefer_gpu)
	options["webgpu_library"] = "/nowhere/webgpu.so"
	var tracker := PoseTracker.new()
	tracker.configure(options)
	var pose := tracker.analyze(Image.create_empty(64, 48, false, Image.FORMAT_RGB8))
	assert_eq(tracker.get_error(), "")
	assert_eq(pose.joints_3d.size(), 70)


func test_analyze_returns_finite_joints() -> void:
	if not FileAccess.file_exists(_options()["network"]):
		pending("modèle absent")
		return
	var tracker := PoseTracker.new()
	tracker.configure(_options())
	var image := Image.create_empty(640, 480, false, Image.FORMAT_RGBA8)
	image.fill(Color.GRAY)
	var pose := tracker.analyze(image)
	assert_eq(tracker.get_error(), "")
	assert_eq(pose.joints_3d.size(), 70)
	assert_eq(pose.image_size, Vector2i(640, 480))
	for joint: Vector3 in pose.joints_3d:
		assert_true(joint.is_finite())


## Valeurs calculées par scripts/pose_reference.py sur la même image : nez, épaule gauche, épaule droite.
## Sans personne dans l'image, le modèle amplifie les arrondis d'OpenCV : 1,3 pixel d'écart ici, 0,1 sur une photo.
func test_same_result_as_python_reference() -> void:
	if not FileAccess.file_exists(_options()["network"]):
		pending("modèle absent")
		return
	var expected_3d: Array[Vector3] = [Vector3(9.999999747378752e-05, -1.4921000003814697, -0.3693000078201294), Vector3(0.1639000028371811, -1.4057999849319458, -0.13130000233650208), Vector3(-0.17880000174045563, -1.3752000331878662, -0.15379999577999115)]
	var expected_2d: Array[Vector2] = [Vector2(300.36, 43.25), Vector2(368.78, 113.49), Vector2(233.27, 114.63)]
	var image := Image.create_empty(640, 480, false, Image.FORMAT_RGB8)
	for y in 480:
		for x in 640:
			@warning_ignore("integer_division")
			image.set_pixel(x, y, Color8(x * 255 / 639, y * 255 / 479, 128))
	var tracker := PoseTracker.new()
	tracker.configure(_options())
	var pose := tracker.analyze(image)
	var joints := [0, 5, 6]
	for i in 3:
		assert_almost_eq(pose.joints_3d[joints[i]], expected_3d[i], Vector3.ONE * 0.005)
		assert_almost_eq(pose.joints_2d[joints[i]], expected_2d[i], Vector2.ONE * 2.0)
