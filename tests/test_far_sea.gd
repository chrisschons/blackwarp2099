extends GdUnitTestSuite
## FarSea (open water seen from far off) and its glitter path's body (SkyBody.glint).

const EPS: float = 0.0001


func test_rows_crowd_toward_the_horizon() -> void:
	assert_float(FarSea.row_at(0.0, 20.0)).is_equal(0.0)
	assert_float(FarSea.row_at(1.0, 20.0)).is_equal(20.0)
	# The top quarter of the band holds half the rows.
	assert_float(FarSea.row_at(0.25, 20.0)).is_equal_approx(10.0, EPS)


func test_glitter_widens_toward_the_viewer() -> void:
	assert_float(FarSea.glitter_width_at(0.0, 0.04, 4.0)).is_equal_approx(0.04, EPS)
	assert_float(FarSea.glitter_width_at(1.0, 0.04, 4.0)).is_equal_approx(0.16, EPS)


## The glint keeps full strength down to the horizon (no dimming as it sets), unlike the rim light.
## (The fade in and out with the body, fade_hours, is off here; test_sky checks it.)
func test_glint_does_not_fade_as_the_sun_sets() -> void:
	var sun: SkyBodyDef = (load("res://content/sky/sun.tres") as SkyBodyDef).duplicate()
	sun.fade_hours = 0.0
	var bodies: Array[SkyBodyDef] = [sun]
	var low: float = sun.set_hour - 0.1
	var g: Dictionary = SkyBody.glint(bodies, low, 0, 0.78)
	assert_bool(g.is_empty()).is_false()
	assert_float(float(g.strength)).is_equal_approx(sun.light, EPS)
	var b: Dictionary = SkyBody.brightest(bodies, low, 0, 0.78)
	assert_float(float(b.get("strength", 0.0))).is_less(float(g.strength))
	assert_bool(SkyBody.glint(bodies, sun.set_hour + 1.0, 0, 0.78).is_empty()).is_true()


func test_default_gradient_runs_horizon_to_near() -> void:
	var g: Gradient = FarSea.default_gradient()
	assert_that(g.sample(0.0)).is_equal(Color("#9ebdd1"))
	assert_that(g.sample(1.0)).is_equal(Color("#2b5473"))
