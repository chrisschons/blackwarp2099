extends GdUnitTestSuite
## PC7–PC9: the ink tendrils in the core (areas/pieces/core_ink.gd).

const EPS: float = 0.001
const SIZE: Vector2 = Vector2(8640, 3240)


func _def() -> InkTendrilDef:
	var d: InkTendrilDef = InkTendrilDef.new()
	d.max_length = 1700.0
	d.count = 12
	return d


func test_parallax_from_the_origin_to_the_plane_and_past() -> void:
	var def: InkTendrilDef = _def()
	assert_float(CoreInk.parallax(0.0, def)).is_equal(0.0)
	assert_float(CoreInk.parallax(def.plane, def)).is_equal_approx(1.0, EPS)
	assert_float(CoreInk.parallax(1.0, def)).is_equal_approx(def.front_parallax, EPS)


func test_no_delta_shows_the_shape_as_made() -> void:
	var def: InkTendrilDef = _def()
	var g: Vector2 = Vector2(500, 300)
	assert_vector(CoreInk.screen_at(Vector2(40, -20), 0.7, g, Vector2.ZERO, def)).is_equal(g + Vector2(40, -20))


func test_the_origin_stays_on_the_globe_and_the_anchor_moves_with_the_world() -> void:
	var def: InkTendrilDef = _def()
	var anchor: Vector2 = Vector2(3000, 1200)
	var a_rel: Vector2 = Vector2(600, -100)
	var origin: Vector2 = Vector2(30, 10)
	for cam: Vector2 in [Vector2(2400, 1300), Vector2(2900, 1000), Vector2(100, 3000)]:
		var g: Vector2 = cam  # (the globe sits in the middle of the view)
		var d: Vector2 = CoreInk.delta(anchor, cam, g, a_rel, SIZE, true)
		assert_vector(CoreInk.screen_at(origin, 0.0, g, d, def)).is_equal_approx(g + origin, Vector2(EPS, EPS))
		var a: Vector2 = CoreInk.screen_at(a_rel, def.plane, g, d, def)
		assert_vector(a).is_equal_approx(Area.nearest_copy(anchor, cam, SIZE), Vector2(EPS, EPS))


func test_a_stretched_tendril_fades_out_before_the_seam() -> void:
	var def: InkTendrilDef = _def()
	assert_float(CoreInk.stretch_alpha(Vector2.ZERO, def)).is_equal(1.0)
	assert_float(CoreInk.stretch_alpha(Vector2(def.max_stretch.y, 0), def)).is_equal(0.0)
	# the anchor's copy flips half a loop away: the delta is that big there, so it's long gone
	var anchor: Vector2 = Vector2(100, 1600)
	var cam: Vector2 = anchor + Vector2(SIZE.x * 0.5 - 1.0, 0)
	var d: Vector2 = CoreInk.delta(anchor, cam, cam, Vector2(500, 0), SIZE, true)
	assert_float(CoreInk.stretch_alpha(d, def)).is_equal(0.0)


func test_same_seed_same_tendrils_and_anchors_keep_their_gap() -> void:
	var def: InkTendrilDef = _def()
	var a: Array[Dictionary] = CoreInk.make(5, def, SIZE, 400.0)
	var b: Array[Dictionary] = CoreInk.make(5, def, SIZE, 400.0)
	assert_int(a.size()).is_greater(0)
	assert_int(a.size()).is_equal(b.size())
	for i: int in a.size():
		assert_vector(a[i].at).is_equal(b[i].at)
		for j: int in range(i + 1, a.size()):
			var gap: float = CoreInk.gap_between(a[i].at, a[i].reach, a[j].at, a[j].reach, SIZE)
			assert_float(gap).is_greater_equal(def.crossing_gap)


func test_origins_start_on_the_globe() -> void:
	var def: InkTendrilDef = _def()
	for t: Dictionary in CoreInk.make(9, def, SIZE, 400.0):
		var p0: Vector2 = (t.s.pos as PackedVector2Array)[0]
		assert_float(p0.length()).is_less_equal(400.0 * def.root_area + EPS)


func test_the_solid_sits_on_the_anchor() -> void:
	var def: InkTendrilDef = _def()
	for t: Dictionary in CoreInk.make(3, def, SIZE, 400.0):
		var solid: PackedVector2Array = t.solid
		assert_int(solid.size()).is_greater_equal(3)
		assert_bool(Geometry2D.is_point_in_polygon(Vector2.ZERO, solid)).is_true()


# ---------------- PC9: sway and pulse ----------------

func test_sway_none_at_the_origin_nor_round_the_plane_more_toward_the_end() -> void:
	var def: InkTendrilDef = _def()
	assert_float(CoreInk.sway_weight(0.0, def)).is_equal(0.0)
	assert_float(CoreInk.sway_weight(def.plane, def)).is_equal(0.0)
	assert_float(CoreInk.sway_weight(0.9, def)).is_greater(CoreInk.sway_weight(0.3, def))


func test_pulse_swell_is_capped_at_the_plane() -> void:
	var def: InkTendrilDef = _def()
	var p: PulseDef = PulseDef.new()
	var big: float = p.radius_scale(1.0 + p.big_strength)
	assert_float(minf(big, CoreInk.swell_cap(def.plane, def, p))).is_equal_approx(1.0 + p.max_crossing_swell, EPS)
	assert_float(CoreInk.swell_cap(0.9, def, p)).is_greater(big)


func test_kick_sides_are_across_the_tendril() -> void:
	var def: InkTendrilDef = _def()
	for t: Dictionary in CoreInk.make(4, def, SIZE, 400.0):
		var pos: PackedVector2Array = t.s.pos
		var along: Vector2 = (pos[pos.size() - 1] - pos[0]).normalized()
		assert_float(absf((t.side as Vector2).dot(along))).is_less(EPS)
		assert_float((t.side as Vector2).length()).is_equal_approx(1.0, EPS)
