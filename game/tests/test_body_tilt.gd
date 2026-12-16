extends GutTest


func _joints(left: Vector3, right: Vector3) -> PackedVector3Array:
	var joints := PackedVector3Array()
	joints.resize(70)
	joints[BodyTilt.LEFT_SHOULDER] = left
	joints[BodyTilt.RIGHT_SHOULDER] = right
	return joints


func test_upright_is_zero() -> void:
	assert_almost_eq(BodyTilt.lateral_deg(_joints(Vector3(0.2, 0, 0), Vector3(-0.2, 0, 0))), 0.0, 0.001)


func test_lean_to_own_right_is_positive() -> void:
	# L'épaule droite descend : y augmente.
	assert_almost_eq(BodyTilt.lateral_deg(_joints(Vector3(0.2, -0.2, 0), Vector3(-0.2, 0.2, 0))), 45.0, 0.001)
	assert_almost_eq(BodyTilt.lateral_deg(_joints(Vector3(0.2, 0.2, 0), Vector3(-0.2, -0.2, 0))), -45.0, 0.001)


func test_unreliable_measures_are_nan() -> void:
	assert_true(is_nan(BodyTilt.lateral_deg(_joints(Vector3(0.05, 0, 0.4), Vector3(-0.05, 0, 0)))), "profil")
	assert_true(is_nan(BodyTilt.lateral_deg(_joints(Vector3(-0.2, 0, 0), Vector3(0.2, 0, 0)))), "de dos")
	assert_true(is_nan(BodyTilt.lateral_deg(_joints(Vector3.ZERO, Vector3.ZERO))), "points confondus")
	assert_true(is_nan(BodyTilt.lateral_deg(_joints(Vector3(NAN, 0, 0), Vector3.ZERO))), "non fini")
	assert_true(is_nan(BodyTilt.lateral_deg(PackedVector3Array())), "vide")
