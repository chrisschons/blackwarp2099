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


# ---------------- RN3: weather over time ----------------

const STEADY: String = "res://content/weather/steady-rain.tres"
const STORM: String = "res://content/weather/storm.tres"


func _phased() -> WeatherDef:
	var d: WeatherDef = WeatherDef.new()
	d.pulse_amount = 0.0
	d.phases = [WeatherPhase.make("onset", 1.0, 0.3), WeatherPhase.make("peak", 2.0, 0.8),
		WeatherPhase.make("tail", 1.0, 0.0)] as Array[WeatherPhase]
	return d


func test_rain_is_zero_before_and_after() -> void:
	for d: WeatherDef in [_phased(), load(STEADY), load(STORM)]:
		assert_float(WeatherDef.rain_at(d, -1.0)).is_equal(0.0)
		assert_float(WeatherDef.rain_at(d, 0.0)).is_equal(0.0)
		assert_float(WeatherDef.rain_at(d, WeatherDef.length(d))).is_equal(0.0)
		assert_float(WeatherDef.rain_at(d, WeatherDef.length(d) + 100.0)).is_equal(0.0)


func test_each_phase_reaches_its_level_at_its_end() -> void:
	var d: WeatherDef = _phased()
	assert_float(WeatherDef.length(d)).is_equal_approx(240.0, EPS)
	assert_float(WeatherDef.rain_at(d, 60.0)).is_equal_approx(0.3, EPS)
	assert_float(WeatherDef.rain_at(d, 180.0)).is_equal_approx(0.8, EPS)
	assert_float(WeatherDef.rain_at(d, 239.999)).is_less(0.001)
	assert_float(WeatherDef.rain_at(d, 30.0)).is_between(0.0, 0.3)


func test_pulse_stays_inside_zero_and_one() -> void:
	for d: WeatherDef in [load(STEADY), load(STORM)]:
		var big: WeatherDef = (d as WeatherDef).duplicate()
		big.pulse_amount = 1.0
		var length: float = WeatherDef.length(big)
		for i: int in 400:
			var r: float = WeatherDef.rain_at(big, length * i / 400.0)
			assert_float(r).is_between(0.0, 1.0)


func test_steady_rain_never_sheets() -> void:
	var d: WeatherDef = load(STEADY)
	for i: int in 300:
		var r: float = WeatherDef.rain_at(d, WeatherDef.length(d) * i / 300.0)
		assert_float(RainLook.sheet_strength(d, r)).is_equal(0.0)


func test_storms_wind_leads_its_rain() -> void:
	var d: WeatherDef = load(STORM)
	var first_wind: float = -1.0
	var first_rain: float = -1.0
	for i: int in 2000:
		var t: float = i * 0.5
		if first_wind < 0.0 and WeatherDef.wind_level_at(d, t) > 0.2:
			first_wind = t
		if first_rain < 0.0 and WeatherDef.rain_at(d, t) > 0.01:
			first_rain = t
	assert_float(first_wind).is_greater_equal(0.0)
	assert_float(first_rain - first_wind).is_greater(10.0)
	# The storm's first drops are big ones.
	var big_t: float = 0.35 * 60.0 + 0.45 * 60.0
	assert_float(RainLook.size(d, WeatherDef.rain_at(d, big_t), WeatherDef.size_bias_at(d, big_t))) \
		.is_greater(RainLook.size(d, WeatherDef.rain_at(d, big_t)) + 0.3)


func test_exposure_zero_shows_no_rain() -> void:
	assert_float(Area.area_rain(Area.WeatherOverride.WORLD, 0.0, 0.9, 0.6)).is_equal(0.0)
	assert_float(Area.area_rain(Area.WeatherOverride.WORLD, 0.5, 0.8, 0.6)).is_equal_approx(0.4, EPS)
	assert_float(Area.area_rain(Area.WeatherOverride.WORLD, 1.0, 0.8, 0.6)).is_equal_approx(0.8, EPS)


func test_an_override_wins_over_the_world() -> void:
	assert_float(Area.area_rain(Area.WeatherOverride.DRY, 1.0, 0.9, 0.6)).is_equal(0.0)
	assert_float(Area.area_rain(Area.WeatherOverride.FIXED, 1.0, 0.0, 0.6)).is_equal_approx(0.6, EPS)
	assert_float(Area.area_rain(Area.WeatherOverride.FIXED, 1.0, 0.9, 0.6)).is_equal_approx(0.6, EPS)


func test_save_and_load_keep_the_weather() -> void:
	var p: Node = auto_free(load("res://game/progress.gd").new())
	var storm: WeatherDef = load(STORM)
	p.weather = { "id": storm.resource_path, "t": 200.5, "dry": 0.0 }
	var q: Node = auto_free(load("res://game/progress.gd").new())
	q.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	assert_str(q.weather.id).is_equal(p.weather.id)
	assert_float(q.weather.t).is_equal_approx(p.weather.t, EPS)
	assert_float(WorldWeather.rain_of(q.weather)).is_equal_approx(WorldWeather.rain_of(p.weather), EPS)
	assert_float(WorldWeather.rain_of(q.weather)).is_greater(0.5)  # 200 s in: the peak


func _schedule() -> WeatherSchedule:
	var s: WeatherSchedule = WeatherSchedule.new()
	s.dry_min = 1.0
	s.dry_max = 2.0
	s.weathers = [load(STEADY), load(STORM)] as Array[WeatherDef]
	s.weights = PackedFloat32Array([2.0, 1.0])
	return s


func test_schedule_never_starts_a_weather_during_a_weather() -> void:
	var s: WeatherSchedule = _schedule()
	var state: Dictionary = { "id": STORM, "t": 10.0, "dry": -50.0 }  # even with the dry spell long over
	var rolls: Array[float] = [0.0, 0.0]  # would pick steady rain
	for i: int in 100:
		state = WorldWeather.advance(state, 5.0, s, rolls)
		if state.id != "":
			assert_str(state.id).is_equal(STORM)
	var length: float = WeatherDef.length(load(STORM))
	state = WorldWeather.advance({ "id": STORM, "t": length - 1.0, "dry": 0.0 }, 2.0, s, rolls)
	assert_str(state.id).is_equal("")  # over: a dry spell
	assert_float(state.dry).is_equal_approx(60.0, EPS)


func test_schedule_dry_spell_then_a_weather_by_weight() -> void:
	var s: WeatherSchedule = _schedule()
	var state: Dictionary = WorldWeather.advance({}, 1.0, s, [1.0, 0.0] as Array[float])  # new game: 2 min dry
	assert_str(state.id).is_equal("")
	assert_float(state.dry).is_equal_approx(119.0, EPS)
	state = WorldWeather.advance(state, 120.0, s, [0.0, 0.9] as Array[float])
	assert_str(state.id).is_equal(STORM)
	assert_object(s.pick(0.1)).is_same(load(STEADY))
	assert_object(s.pick(0.6)).is_same(load(STEADY))
	assert_object(s.pick(0.7)).is_same(load(STORM))


func test_rain_haze_adds_to_the_background() -> void:
	var base: AtmosphereDef = AtmosphereDef.new()
	assert_object(RainLook.rained(base, 0.0)).is_same(base)
	var wet: AtmosphereDef = RainLook.rained(base, 0.2)
	assert_int(wet.background_strength).is_equal(mini(100, base.background_strength + 20))
	assert_float(wet.light_saturation).is_less(base.light_saturation)
	assert_int(base.background_strength).is_equal(60)  # the base isn't changed


func test_rain_darkens_the_day() -> void:
	var d: WeatherDef = WeatherDef.new()
	var day: AtmosphereDef = AtmosphereDef.new()
	day.sun_strength = 1.0
	assert_float(RainLook.darkness(d, 0.0)).is_equal(0.0)
	assert_float(RainLook.darkness(d, 1.0)).is_equal_approx(d.darkness_max, 0.0001)
	var wet: AtmosphereDef = RainLook.rained(day, 0.0, RainLook.darkness(d, 1.0), d)
	var want: float = lerpf(1.0, d.storm_light, d.darkness_max)
	assert_float(RainLook.daylight(wet)).is_equal_approx(want, 0.001)
	assert_float(wet.light_shadow).is_greater(day.light_shadow)
	assert_float(wet.sun_strength).is_less(day.sun_strength)
	assert_float(wet.sky_top.a).is_greater(0.0)
	# Harder rain is darker.
	var light_rain: AtmosphereDef = RainLook.rained(day, 0.0, RainLook.darkness(d, 0.3), d)
	assert_float(RainLook.daylight(light_rain)).is_greater(RainLook.daylight(wet))
	assert_float(day.light_brightness).is_equal(1.0)  # the base isn't changed


func test_rain_leaves_the_night_alone() -> void:
	var d: WeatherDef = WeatherDef.new()
	var night: AtmosphereDef = AtmosphereDef.new()
	night.light_tint = Color(0.4, 0.45, 0.7)
	var lum: float = RainLook.daylight(night)
	assert_float(lum).is_less(d.storm_light)
	var wet: AtmosphereDef = RainLook.rained(night, 0.0, 1.0, d)
	assert_float(RainLook.daylight(wet)).is_equal_approx(lum, 0.0001)
	assert_object(wet.light_tint).is_equal(night.light_tint)


func test_screen_band_fades_in_with_heavy_rain() -> void:
	var screen: RainBand = RainBand.defaults()[3]
	assert_bool(screen.over_all).is_true()
	assert_float(RainBand.fade(screen, 0.3)).is_equal(0.0)
	assert_float(RainBand.fade(screen, 0.7)).is_between(0.01, 0.99)
	assert_float(RainBand.fade(screen, 1.0)).is_equal(1.0)
	assert_float(RainBand.fade(RainBand.defaults()[1], 0.1)).is_equal(1.0)
	var s: Dictionary = RainLook.settings(null, 0.3, 0.0)
	assert_float(RainLook.band(s, screen).density).is_equal(0.0)


func test_rain_blur_grows_from_its_start() -> void:
	var d: WeatherDef = WeatherDef.new()
	assert_float(RainLook.blur(d, 0.0)).is_equal(0.0)
	assert_float(RainLook.blur(d, d.blur_from)).is_equal(0.0)
	assert_float(RainLook.blur(d, 1.0)).is_equal_approx(d.blur_max, 0.0001)
	assert_float(RainLook.blur(d, 0.6)).is_less(RainLook.blur(d, 0.9))


func test_rain_blur_draws_after_the_nearest_back_layer() -> void:
	assert_int(Rain.blur_z([[-1000.0, -200], [-100.0, -197], [0.0, -60], [200.0, 200]])).is_equal(-197)
	assert_that(Rain.blur_z([[0.0, -60], [200.0, 200]])).is_null()


# ---------------- RN4: splashes, water, drips, sound; the water cut ----------------

func test_splash_rate_grows_with_rain() -> void:
	var d: WeatherDef = _def()
	assert_float(RainLook.splash_rate(d, 0.0)).is_equal(0.0)
	var last: float = 0.0
	for r: float in [0.1, 0.4, 0.7, 1.0]:
		var s: float = RainLook.splash_rate(d, r)
		assert_float(s).is_greater(last)
		last = s
	assert_float(RainLook.mist(d, 0.5)).is_equal(0.0)  # mist: heavy rain only
	assert_float(RainLook.mist(d, 0.95)).is_greater(0.0)


func test_only_edges_facing_up_splash() -> void:
	var L: EffectLayer = (load("res://content/effects/rain-splash.tres") as EffectDef).layers[0]
	var box: PackedVector2Array = [Vector2(0, 0), Vector2(100, 0), Vector2(100, 50), Vector2(0, 50)]
	var shape: Dictionary = EmitShape.build([box], L.edge_facing, L.edge_tolerance)
	assert_int((shape.edges as Array).size()).is_equal(1)
	for e: Dictionary in shape.edges:
		assert_float((e.n as Vector2).y).is_less(-0.9)  # the top edge (y down)


func test_wet_rises_with_rain_and_dries_after() -> void:
	var w: float = 0.0
	for i: int in 60:
		w = WorldWeather.wet_step(w, 0.5, 1.0, 1.0, 4.0)
	assert_float(w).is_equal_approx(1.0, EPS)  # a minute of moderate rain soaks it
	var soaked: float = w
	w = WorldWeather.wet_step(w, 0.0, 60.0, 1.0, 4.0)  # a minute after it stops
	assert_float(w).is_less(soaked)
	assert_float(w).is_greater(0.5)  # still wet
	for i: int in 4:
		w = WorldWeather.wet_step(w, 0.0, 60.0, 1.0, 4.0)
	assert_float(w).is_equal(0.0)


func test_drips_follow_wet_not_rain() -> void:
	var d: WeatherDef = _def()
	assert_float(RainLook.drip_rate(d, 0.0)).is_equal(0.0)
	assert_float(RainLook.drip_rate(d, 0.7)).is_greater(0.0)  # the rain has stopped, things are still wet
	assert_float(RainLook.drip_rate(d, 1.0)).is_equal_approx(d.drip_max, EPS)


func test_the_cap_drops_splashes_first() -> void:
	assert_vector(RainLook.surface_rates(50.0, 10.0, 100.0)).is_equal(Vector2(50, 10))
	assert_vector(RainLook.surface_rates(200.0, 30.0, 100.0)).is_equal(Vector2(70, 30))
	assert_vector(RainLook.surface_rates(200.0, 150.0, 100.0)).is_equal(Vector2(0, 100))


func test_loops_keep_a_steady_loudness_across_the_crossfade() -> void:
	assert_vector(RainLook.loop_gains(0.0)).is_equal(Vector3.ZERO)
	for i: int in 101:
		var r: float = i / 100.0
		var g: Vector3 = RainLook.loop_gains(r)
		assert_float(g.length_squared()).is_equal_approx(pow(RainLook.loudness(r), 2.0), 0.0001)
	assert_float(RainLook.loop_gains(0.12).x).is_greater(RainLook.loop_gains(0.12).y)
	assert_float(RainLook.loop_gains(0.9).z).is_greater(RainLook.loop_gains(0.9).y)
	assert_float(RainLook.muffle_hz(1.0)).is_greater(RainLook.muffle_hz(0.5))


func test_water_pokes_stay_under_the_limit() -> void:
	var d: WeatherDef = _def()
	d.water_poke_max = 5.0  # even a weather asking for too much
	for r: float in [0.0, 0.3, 1.0, 2.0]:
		assert_float(RainLook.water_poke(d, r)).is_less_equal(RainLook.POKE_LIMIT)
	assert_float(RainLook.water_poke(_def(), 0.0)).is_equal(0.0)
	assert_float(RainLook.water_poke_rate(_def(), 0.0)).is_equal(0.0)


func test_rain_stops_at_the_water_surface() -> void:
	var w: Water = auto_free(Water.new())
	w.left = 100.0
	w.right = 600.0
	w.surface_y = 400.0
	w.idle_wave = 0.0
	add_child(w)
	var waters: Array[Water] = [w]
	assert_float(Rain.surface_under(waters, 300.0, 250.0)).is_equal_approx(150.0, 0.5)
	assert_float(Rain.surface_under(waters, 50.0, 250.0)).is_equal(Rain.NO_WATER)
	assert_float(Rain.surface_under([] as Array[Water], 300.0, 250.0)).is_equal(Rain.NO_WATER)


func test_save_and_load_keep_wet() -> void:
	var p: Node = auto_free(load("res://game/progress.gd").new())
	p.weather = { "id": "", "t": 0.0, "dry": 300.0, "wet": 0.6 }
	var q: Node = auto_free(load("res://game/progress.gd").new())
	q.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	assert_float(q.weather.wet).is_equal_approx(0.6, EPS)


func test_water_splashes_follow_the_rain() -> void:
	var d: WeatherDef = _def()
	assert_float(RainLook.water_splash_rate(d, 0.0)).is_equal(0.0)
	assert_float(RainLook.water_splash_rate(d, 0.8)).is_greater(RainLook.water_splash_rate(d, 0.2))
	assert_float(RainLook.water_splash_power(d, 0.9)).is_greater(RainLook.water_splash_power(d, 0.15))
	assert_float(RainLook.water_splash_power(d, 0.1, 0.7)).is_greater(RainLook.water_splash_power(d, 0.1))  # big drops


func test_dust_only_in_heavier_rain() -> void:
	assert_float(Rain.dust_fade(0.0, 0.45, 0.9)).is_equal(0.0)
	assert_float(Rain.dust_fade(0.45, 0.45, 0.9)).is_equal(0.0)
	assert_float(Rain.dust_fade(0.7, 0.45, 0.9)).is_between(0.01, 0.99)
	assert_float(Rain.dust_fade(0.95, 0.45, 0.9)).is_equal_approx(1.0, EPS)
