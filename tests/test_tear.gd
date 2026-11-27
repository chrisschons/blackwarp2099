extends GdUnitTestSuite
## plans/oil-and-tears.md TR1–TR2: the tear (TearDef's twins, the Tear piece).

const EPS: float = 0.0001


# TR1: the tear.

func test_dots_are_nothing_outside_grow_through_the_band_and_merge_inside() -> void:
	var thr: float = 1.0
	assert_float(TearDef.dot_radius(TearDef.inside_at(0.5, thr, 1.2))).is_equal(0.0)
	assert_float(TearDef.dot_radius(TearDef.inside_at(thr, thr, 1.2))).is_equal(0.0)
	var last: float = 0.0
	for i: int in range(1, 11):
		var r: float = TearDef.dot_radius(TearDef.inside_at(thr + 1.2 * thr * i / 10.0, thr, 1.2))
		assert_float(r).is_greater(last)
		last = r
	assert_float(TearDef.dot_radius(TearDef.inside_at(10.0, thr, 1.2))).is_greater(TearDef.SOLID)


func test_open_zero_shows_nothing_and_one_the_whole_shape() -> void:
	var d: TearDef = TearDef.new()
	assert_bool(is_inf(d.threshold_for(0.0))).is_true()
	for f: float in [0.1, 1.0, 100.0, 1e6]:
		assert_float(TearDef.inside_at(f, d.threshold_for(0.0), d.edge_softness)).is_equal(0.0)
	assert_float(d.threshold_for(1.0)).is_equal(d.threshold)
	assert_float(d.threshold_for(0.3)).is_greater(d.threshold_for(0.6))
	# A field that's well inside at 1 is still only a dot's start at a small opening.
	var f: float = d.threshold * (1.0 + d.edge_softness) * 1.5
	assert_float(TearDef.inside_at(f, d.threshold_for(1.0), d.edge_softness)).is_equal(1.0)
	assert_float(TearDef.inside_at(f, d.threshold_for(0.3), d.edge_softness)).is_equal(0.0)


func test_the_other_side_is_on_the_screen_not_the_tear() -> void:
	var a: Vector2 = TearDef.other_side(Vector2(0.5, 0.5), 16.0 / 9.0, Vector2.ZERO)
	assert_vector(a).is_equal_approx(Vector2(0.5 * 16.0 / 9.0, 0.5), Vector2(EPS, EPS))
	# The parallax follows the camera only; a tear moved anywhere gets the same offset.
	var t1: Tear = auto_free(Tear.new())
	var t2: Tear = auto_free(Tear.new())
	t2.position = Vector2(900, -400)
	assert_vector(Tear.parallax_for(Vector2(1000, 500), 540.0, t1.parallax)).is_equal(Tear.parallax_for(Vector2(1000, 500), 540.0, t2.parallax))
	assert_vector(Tear.parallax_for(Vector2.ZERO, 540.0, 0.04)).is_equal(Vector2.ZERO)
	var code: String = (load("res://fx/tear.gdshader") as Shader).code
	assert_str(code).contains("vec2 sp = vec2(SCREEN_UV.x")


func test_open_and_close() -> void:
	var t: Tear = Tear.new()
	t.open_time = 0.0
	add_child(t)
	assert_bool(t.is_in_group(AtmosphereDef.GLOW)).is_true()
	assert_float(t.open_amount).is_equal(1.0)
	t.close()
	assert_float(t.open_amount).is_equal(0.0)
	assert_float(float(t.tear_material().get_shader_parameter(&"open"))).is_equal(0.0)
	assert_bool(t.is_opening()).is_false()
	t.toggle()
	assert_float(t.open_amount).is_equal(1.0)
	t.queue_free()


func test_a_tear_can_wait_closed() -> void:
	var t: Tear = Tear.new()
	t.start_open = false
	add_child(t)
	assert_float(t.open_amount).is_equal(0.0)
	assert_bool(t.is_opening()).is_false()
	t.queue_free()


func test_the_def_reaches_the_material() -> void:
	var d: TearDef = TearDef.new()
	d.dot_size = 11.0
	d.blobs = 3
	var t: Tear = Tear.new()
	t.def = d
	add_child(t)
	assert_float(float(t.tear_material().get_shader_parameter(&"dot_size"))).is_equal(11.0)
	assert_int(int(t.tear_material().get_shader_parameter(&"blobs"))).is_equal(3)
	assert_vector(t.tear_material().get_shader_parameter(&"rect_size")).is_equal(t.size)
	t.queue_free()
