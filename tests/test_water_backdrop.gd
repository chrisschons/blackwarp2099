extends GdUnitTestSuite
## WaterBackdrop (deep water seen from below): the gradient's rows from the surface down.


func test_rows_run_from_surface_to_gradient_end_then_past_the_screen() -> void:
	var g: Gradient = WaterBackdrop.default_gradient()
	var r: Array = WaterBackdrop.rows(g, 100.0, 500.0, 720.0, 4)
	assert_float(float(r[0][0])).is_equal(100.0)
	assert_bool((r[0][1] as Color).is_equal_approx(g.sample(0.0))).is_true()
	assert_float(float(r[4][0])).is_equal(500.0)
	assert_float(float(r[-1][0])).is_equal(720.0)  # the last colour carries on to the screen's bottom
	assert_bool((r[-1][1] as Color).is_equal_approx(g.sample(1.0))).is_true()


func test_no_rows_with_the_surface_below_the_screen() -> void:
	assert_array(WaterBackdrop.rows(WaterBackdrop.default_gradient(), 800.0, 1200.0, 720.0)).is_empty()


func test_default_is_dark_light_darker() -> void:
	var g: Gradient = WaterBackdrop.default_gradient()
	var lum: Callable = func(c: Color) -> float: return c.get_luminance()
	assert_float(lum.call(g.sample(0.35))).is_greater(lum.call(g.sample(0.0)))
	assert_float(lum.call(g.sample(1.0))).is_less(lum.call(g.sample(0.0)))
