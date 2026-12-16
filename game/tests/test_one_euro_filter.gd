extends GutTest


func test_first_value_passes_through() -> void:
	assert_eq(OneEuroFilter.new().filter(7.0, 1.0), 7.0)


func test_noise_is_reduced() -> void:
	var filter := OneEuroFilter.new(1.0, 0.0)
	var worst := 0.0
	for i in 200:
		var value := filter.filter(1.0 if i % 2 == 0 else -1.0, i / 30.0)
		if i > 60:
			worst = maxf(worst, absf(value))
	assert_lt(worst, 0.25)


func test_higher_beta_follows_faster() -> void:
	var slow := OneEuroFilter.new(1.0, 0.0)
	var fast := OneEuroFilter.new(1.0, 0.5)
	var slow_value := 0.0
	var fast_value := 0.0
	for i in 10:
		slow_value = slow.filter(i * 5.0, i / 30.0)
		fast_value = fast.filter(i * 5.0, i / 30.0)
	assert_gt(fast_value, slow_value)


func test_same_or_past_time_keeps_last_value() -> void:
	var filter := OneEuroFilter.new()
	filter.filter(3.0, 1.0)
	assert_eq(filter.filter(100.0, 1.0), 3.0)
	assert_eq(filter.filter(100.0, 0.5), 3.0)


func test_reset_forgets_the_past() -> void:
	var filter := OneEuroFilter.new()
	filter.filter(3.0, 1.0)
	filter.reset()
	assert_eq(filter.filter(50.0, 0.0), 50.0)
