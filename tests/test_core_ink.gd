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


func test_the_start_drifts_slowly_and_the_anchor_moves_with_the_world() -> void:
	var def: InkTendrilDef = _def()
	var spawn: Vector2 = Vector2(3000, 1200)
	var a_rel: Vector2 = Vector2(600, -100)
	# with the camera on the spawn point the tendril is its shape (no delta)
	var o0: Vector2 = CoreInk.origin_at(spawn, spawn, SIZE, true, def)
	assert_vector(o0).is_equal_approx(spawn, Vector2(EPS, EPS))
	assert_vector(CoreInk.delta(spawn, spawn, o0, a_rel, SIZE, true)).is_equal_approx(Vector2.ZERO, Vector2(EPS, EPS))
	for cam: Vector2 in [Vector2(2400, 1300), Vector2(2900, 1000), Vector2(100, 3000)]:
		var o: Vector2 = CoreInk.origin_at(spawn, cam, SIZE, true, def)
		var sc: Vector2 = Area.nearest_copy(spawn, cam, SIZE)
		# the start moves origin_parallax of the way with the world
		assert_vector(o - cam).is_equal_approx((sc - cam) * def.origin_parallax, Vector2(EPS, EPS))
		var d: Vector2 = CoreInk.delta(spawn, cam, o, a_rel, SIZE, true)
		assert_vector(CoreInk.screen_at(Vector2.ZERO, 0.0, o, d, def)).is_equal_approx(o, Vector2(EPS, EPS))
		# the plane point sits on the anchor (the spawn copy + a_rel): pinned to the world
		var a: Vector2 = CoreInk.screen_at(a_rel, def.plane, o, d, def)
		assert_vector(a).is_equal_approx(sc + a_rel, Vector2(EPS, EPS))


func test_a_stretched_tendril_fades_out_before_the_seam() -> void:
	var def: InkTendrilDef = _def()
	assert_float(CoreInk.stretch_alpha(Vector2.ZERO, def)).is_equal(1.0)
	assert_float(CoreInk.stretch_alpha(Vector2(def.max_stretch.y, 0), def)).is_equal(0.0)
	# the anchor's copy flips half a loop away: the delta is that big there, so it's long gone
	var anchor: Vector2 = Vector2(100, 1600)
	var cam: Vector2 = anchor + Vector2(SIZE.x * 0.5 - 1.0, 0)
	var o: Vector2 = CoreInk.origin_at(anchor, cam, SIZE, true, def)
	var d: Vector2 = CoreInk.delta(anchor, cam, o, Vector2(500, 0), SIZE, true)
	assert_float(CoreInk.stretch_alpha(d, def)).is_equal(0.0)


func test_same_seed_same_tendrils_and_anchors_keep_their_gap() -> void:
	var def: InkTendrilDef = _def()
	var a: Array[Dictionary] = CoreInk.make(5, def, SIZE)
	var b: Array[Dictionary] = CoreInk.make(5, def, SIZE)
	assert_int(a.size()).is_greater(0)
	assert_int(a.size()).is_equal(b.size())
	for i: int in a.size():
		assert_vector(a[i].at).is_equal(b[i].at)
		for j: int in range(i + 1, a.size()):
			var gap: float = CoreInk.gap_between(a[i].at, a[i].reach, a[j].at, a[j].reach, SIZE)
			assert_float(gap).is_greater_equal(def.crossing_gap)


func test_anchors_are_their_spawn_points_plus_the_plane_point() -> void:
	var def: InkTendrilDef = _def()
	for t: Dictionary in CoreInk.make(9, def, SIZE):
		assert_vector(t.at).is_equal_approx(Area.wrap_point((t.spawn as Vector2) + (t.a_rel as Vector2), SIZE), Vector2(EPS, EPS))
		assert_vector((t.s.pos as PackedVector2Array)[0]).is_equal(Vector2.ZERO)


func test_the_solid_sits_on_the_anchor() -> void:
	var def: InkTendrilDef = _def()
	for t: Dictionary in CoreInk.make(3, def, SIZE):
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
	for t: Dictionary in CoreInk.make(4, def, SIZE):
		var pos: PackedVector2Array = t.s.pos
		var along: Vector2 = (pos[pos.size() - 1] - pos[0]).normalized()
		assert_float(absf((t.side as Vector2).dot(along))).is_less(EPS)
		assert_float((t.side as Vector2).length()).is_equal_approx(1.0, EPS)


func test_the_end_tear_sits_on_the_end_and_sways_with_it() -> void:
	var def: InkTendrilDef = _def()
	var t: Dictionary = CoreInk.make(5, def, Vector2(8000, 8000))[0]
	var pos: PackedVector2Array = t.s.pos
	var o: Vector2 = Vector2(100, 50)
	var d: Vector2 = Vector2(300, -200)
	var still: Vector2 = CoreInk.end_at(t, o, d, def, null, 0.0, -1.0e9)
	var u: float = (t.s.u as PackedFloat32Array)[pos.size() - 1]
	assert_vector(still).is_equal_approx(o + pos[pos.size() - 1] + d * CoreInk.parallax(u, def), Vector2.ONE * 0.01)
	var p: PulseDef = PulseDef.new()
	p.sway = 100.0
	var swayed: Vector2 = CoreInk.end_at(t, o, d, def, p, 3.0, -1.0e9)
	assert_vector(swayed - still).is_equal_approx(p.sway_at(CoreInk.sway_weight(u, def), 3.0, t.sway_ph), Vector2.ONE * 0.01)
	assert_float(CoreInk.end_radius(t)).is_greater(0.0)


func test_the_seep_sits_at_the_cutoff() -> void:
	var def: InkTendrilDef = _def()
	var t: Dictionary = CoreInk.make(5, def, Vector2(8000, 8000))[0]
	var us: PackedFloat32Array = t.s.u
	var i: int = CoreInk.cut_index(t, def)
	assert_float(us[i]).is_greater_equal(def.root_fade)
	assert_float(us[i - 1]).is_less(def.root_fade)
	var pos: PackedVector2Array = t.s.pos
	assert_vector(CoreInk.shape_at(t, i, Vector2.ZERO, Vector2.ZERO, def, null, 0.0, -1.0e9)).is_equal(pos[i])
