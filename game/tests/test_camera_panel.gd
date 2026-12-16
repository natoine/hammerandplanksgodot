extends GutTest
## Porté de PlayerHaloTest.kt et CameraThumbnailLayoutTest.kt.

const FakeTracker := preload("res://tests/fake_tracker.gd")


func test_halo_shape() -> void:
	var halo := PlayerHalo.shape(FakeTracker.player_joints(200.0))
	assert_eq([halo.segments.size(), halo.radii.size()], [PlayerHalo.COUNT, PlayerHalo.COUNT])
	var head: Vector4 = halo.segments[0]
	assert_eq(Vector2(head.x, head.y), Vector2(head.z, head.w), "la tête est un cercle")
	assert_almost_eq(head.x, 320.0, 1e-3)
	assert_gte(halo.radii[0], 60.0)
	assert_almost_eq(halo.segments[2], Vector4(320, 300, 320, 520), Vector4.ONE * 1e-3)


func test_halo_follows_shoulder_width() -> void:
	var small := PlayerHalo.shape(FakeTracker.player_joints(100.0))
	var big := PlayerHalo.shape(FakeTracker.player_joints(200.0))
	assert_almost_eq(big.width, 20.0, 1e-3)
	assert_almost_eq(big.width, small.width * 2.0, 1e-3)
	assert_almost_eq(big.radii[2], small.radii[2] * 2.0, 1e-3)


func test_unusable_pose_has_no_halo() -> void:
	assert_eq(PlayerHalo.shape(FakeTracker.player_joints(2.0)), {})
	assert_eq(PlayerHalo.shape(PackedVector2Array()), {})
	var broken := FakeTracker.player_joints(200.0)
	broken[PlayerHalo.LEFT_WRIST] = Vector2(NAN, 0)
	assert_eq(PlayerHalo.shape(broken), {})


func test_mirrored_crop() -> void:
	var tolerance := Vector4.ONE * 1e-4
	assert_almost_eq(CameraPanel.mirrored_crop(Vector2(640, 480), Vector2(320, 240)), Vector4(1, 0, 0, 1), tolerance)
	# Image 4:3 dans une zone 3:4 : toute la hauteur, côtés rognés.
	var sides := (1.0 - 9.0 / 16.0) / 2.0
	assert_almost_eq(CameraPanel.mirrored_crop(Vector2(640, 480), Vector2(300, 400)), Vector4(1.0 - sides, 0, sides, 1), tolerance)
	assert_almost_eq(CameraPanel.mirrored_crop(Vector2(480, 640), Vector2(400, 300)), Vector4(1, sides, 0, 1.0 - sides), tolerance)
	assert_almost_eq(CameraPanel.mirrored_crop(Vector2.ZERO, Vector2(1, 1)), Vector4(1, 0, 0, 1), tolerance)
