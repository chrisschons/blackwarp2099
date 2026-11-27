extends GdUnitTestSuite
## plans/rain.md RN1: RainLook's curves, the slant from the wind, and the shader's world maths
## (a drop stays put in the world when the camera moves).

const EPS: float = 0.0001


func _def() -> WeatherDef:
	return WeatherDef.new()


func test_dry_gives_no_rain() -> void:
	var d: WeatherDef = _def()
	assert_float(RainLook.density(d, 0.0)).is_equal(0.0)
	assert_float(RainLook.size(d, 0.0)).is_equal(0.0)
	assert_float(RainLook.splash_rate(d, 0.0)).is_equal(0.0)
	assert_float(RainLook.haze_add(d, 0.0)).is_equal(0.0)


func test_density_size_and_speed_grow_with_rain() -> void:
	var d: WeatherDef = _def()
	var last: Dictionary = RainLook.settings(d, 0.05, 0.0)
	for r: float in [0.15, 0.4, 0.7, 1.0]:
		var s: Dictionary = RainLook.settings(d, r, 0.0)
		assert_float(s.density).is_greater(last.density)
		assert_float(s.size).is_greater(last.size)
		assert_float(s.fall_speed).is_greater(last.fall_speed)
		assert_float(s.thickness).is_greater(last.thickness)
		assert_float(s.length).is_greater(last.length)
		last = s
	assert_float(RainLook.fall_speed(d, 1.0)).is_equal_approx(d.fall_speed_max, EPS)


func test_streak_length_is_speed_times_shutter() -> void:
	assert_float(RainLook.length(1200.0, 0.025)).is_equal_approx(30.0, EPS)
	var d: WeatherDef = _def()
	var s: Dictionary = RainLook.settings(d, 0.6, 0.0)
	assert_float(s.length).is_equal_approx(s.fall_speed * d.shutter, EPS)


func test_no_wind_no_slant() -> void:
	for r: float in [0.1, 0.5, 1.0]:
		assert_float(RainLook.settings(_def(), r, 0.0).slant).is_equal_approx(0.0, EPS)


func test_slant_leans_downwind() -> void:
	assert_float(RainLook.settings(_def(), 0.5, 80.0).slant).is_greater(0.0)
	assert_float(RainLook.settings(_def(), 0.5, -80.0).slant).is_less(0.0)


func test_drizzle_slants_more_than_a_downpour() -> void:
	var drizzle: float = RainLook.settings(_def(), 0.15, 120.0).slant
	var heavy: float = RainLook.settings(_def(), 0.9, 120.0).slant
	assert_float(drizzle).is_greater(heavy)


func test_band_point_at_the_play_layer_is_the_world_point() -> void:
	var p: Vector2 = Vector2(340, -120)
	for c: Vector2 in [Vector2.ZERO, Vector2(900, 400), Vector2(-2000, 50)]:
		assert_vector(Rain.band_point(p, c, 1.0)).is_equal_approx(p, Vector2(EPS, EPS))


func test_a_drop_stays_put_when_the_camera_moves() -> void:
	var p: Vector2 = Vector2(512, 300)
	var slant: float = tan(0.3)
	var c0: Vector2 = Vector2(400, 200)
	var shear: float = 17.0
	var u0: float = Rain.shear_u(Rain.band_point(p, c0, 1.0), slant, c0, shear)
	for c1: Vector2 in [Vector2(400, 900), Vector2(-300, -450), Vector2(1600, 210)]:
		var s1: float = Rain.follow_shear(shear, slant, c0, c1)
		var u1: float = Rain.shear_u(Rain.band_point(p, c1, 1.0), slant, c1, s1)
		assert_float(u1).is_equal_approx(u0, 0.001)


func test_fall_wraps_by_whole_pattern_periods() -> void:
	var h: float = 160.0
	var period: float = Rain.ROW_PERIOD * h
	assert_float(Rain.wrap_fall(100.0, h)).is_equal(100.0)
	assert_float(Rain.wrap_fall(period + 25.0, h)).is_equal_approx(25.0, 0.01)
	# Every column speed (twentieths, 0.85–1.15) moves a whole number of 64-row hashes in one period.
	for j: int in 7:
		var rows: float = period * (17.0 + j) / 20.0 / h
		assert_float(fmod(rows, 64.0)).is_equal_approx(0.0, 0.001)


# ---------------- RN2: bands, the wind row, sheets, the storm's wind ----------------

func _gusty() -> Dictionary:
	return { "direction": 20.0, "strength": 120.0, "gust": 0.8, "scale": 500.0, "speed": 240.0 }


func test_wind_row_matches_wind_at() -> void:
	var w: Dictionary = _gusty()
	var row: PackedVector3Array = Rain.wind_row(w, -400.0, 1600.0, 300.0, 12.5, 24)
	assert_int(row.size()).is_equal(24)
	for i: int in [0, 7, 23]:
		var x: float = lerpf(-400.0, 1600.0, i / 23.0)
		var v: Vector2 = Area.wind_at(Vector2(x, 300.0), 12.5, 20.0, 120.0, 0.8, 500.0, 240.0)
		assert_float(row[i].x).is_equal_approx(v.x, 0.001)
		assert_float(row[i].y).is_equal_approx(v.y, 0.001)
		assert_float(row[i].z).is_equal_approx(v.length() / 120.0, 0.001)


func test_wind_row_is_flat_without_gusts() -> void:
	var w: Dictionary = _gusty()
	w.gust = 0.0
	for v: Vector3 in Rain.wind_row(w, 0.0, 3000.0, 100.0, 40.0, 16):
		assert_float(v.z).is_equal_approx(1.0, EPS)
		assert_float(v.x).is_equal_approx(120.0 * cos(deg_to_rad(20.0)), 0.001)


func test_sheets_only_above_sheet_from() -> void:
	var d: WeatherDef = _def()
	assert_float(RainLook.sheet_strength(d, 0.0)).is_equal(0.0)
	assert_float(RainLook.sheet_strength(d, d.sheet_from)).is_equal(0.0)
	assert_float(RainLook.sheet_strength(d, d.sheet_from - 0.1)).is_equal(0.0)
	var a: float = RainLook.sheet_strength(d, d.sheet_from + 0.1)
	var b: float = RainLook.sheet_strength(d, 1.0)
	assert_float(a).is_greater(0.0)
	assert_float(b).is_greater(a)
	assert_float(b).is_equal_approx(d.sheet_max, EPS)


func test_storm_wind_is_nothing_when_dry() -> void:
	var w: Dictionary = _gusty()
	assert_dict(Area.wind_with_weather(w, _def(), 0.0)).is_equal(w)
	assert_dict(Area.wind_with_weather({}, _def(), 0.0)).is_empty()


func test_storm_wind_adds_up_with_rain() -> void:
	var d: WeatherDef = _def()
	var w: Dictionary = _gusty()
	w.gust = 0.2
	var half: Dictionary = Area.wind_with_weather(w, d, 0.5)
	var full: Dictionary = Area.wind_with_weather(w, d, 1.0)
	assert_float(half.strength).is_equal_approx(120.0 + d.wind_boost * 0.5, EPS)
	assert_float(full.strength).is_equal_approx(120.0 + d.wind_boost, EPS)
	assert_float(full.gust).is_equal_approx(minf(1.0, 0.2 + d.gust_boost), EPS)
	assert_float(half.direction).is_equal(20.0)  # the area's direction stays
	assert_float(w.strength).is_equal(120.0)  # the settings passed in aren't changed


func test_no_area_wind_takes_the_storms_direction() -> void:
	var d: WeatherDef = _def()
	d.wind_direction = 160.0
	var w: Dictionary = Area.wind_with_weather({}, d, 0.8)
	assert_float(w.direction).is_equal(160.0)
	assert_float(w.strength).is_equal_approx(d.wind_boost * 0.8, EPS)
	assert_float(w.scale).is_equal(d.gust_scale)


func test_near_band_opacity_stays_under_its_cap() -> void:
	var near: RainBand = RainBand.defaults()[2]
	near.opacity = 4.0
	for r: float in [0.1, 0.5, 1.0]:
		var s: Dictionary = RainLook.band(RainLook.settings(_def(), r, 50.0), near)
		assert_float(s.opacity).is_less_equal(near.opacity_max)


func test_bands_parallax_like_layers() -> void:
	assert_float(Rain.band_scale(0.0, 540.0, 1.0)).is_equal_approx(1.0, EPS)
	assert_float(Rain.band_scale(-800.0, 540.0, 1.0)).is_less(Rain.band_scale(-150.0, 540.0, 1.0))
	assert_float(Rain.band_scale(200.0, 540.0, 1.0)).is_greater(1.0)


func test_band_draws_in_front_of_the_deepest_layer_behind_it() -> void:
	var layers: Array = [[-1000.0, -200], [-300.0, -198], [-100.0, -197], [0.0, -60], [200.0, 200]]
	assert_int(Rain.z_for(-150.0, layers)).is_equal(-198)
	assert_int(Rain.z_for(-800.0, layers)).is_equal(-200)
	assert_int(Rain.z_for(250.0, layers)).is_equal(200)
	assert_int(Rain.z_for(-2000.0, layers)).is_equal(-201)
