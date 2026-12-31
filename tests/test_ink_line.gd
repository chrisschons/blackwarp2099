extends GdUnitTestSuite
## The planet core's tendrils drawn as lines (areas/pieces/ink_line.gd, CoreField Drawing.LINES),
## and the solids' bucketed moving shapes (game/solids.gd set_live).

const EPS: float = 0.001


func _def() -> InkTendrilDef:
	var d: InkTendrilDef = InkTendrilDef.new()
	d.max_length = 1700.0
	return d


func _shape(def: InkTendrilDef) -> Dictionary:
	return InkTendril.make(42, def, Vector2.ZERO, Vector2(6000, 0))


func test_sections_join_and_cover_the_tendril() -> void:
	var def: InkTendrilDef = _def()
	var s: Dictionary = _shape(def)
	var us: PackedFloat32Array = s.u
	var half: int = CoreInk.half_index(us, def.plane)
	var a: Dictionary = InkLine.section(s, def, 0, half + 1)
	var b: Dictionary = InkLine.section(s, def, half)
	var pa: PackedVector2Array = a.points
	var pb: PackedVector2Array = b.points
	# (the back half ends on the plane shape, where the front half starts)
	assert_vector(pa[pa.size() - 1]).is_equal((s.pos as PackedVector2Array)[half])
	assert_vector(pb[0]).is_equal((s.pos as PackedVector2Array)[half])
	assert_float((a.u as PackedFloat32Array)[0]).is_equal_approx(us[0], EPS)
	assert_float((b.u as PackedFloat32Array)[(b.u as PackedFloat32Array).size() - 1]).is_equal_approx(us[us.size() - 1], EPS)


func test_section_points_are_spaced_and_u_rises() -> void:
	var def: InkTendrilDef = _def()
	var sec: Dictionary = InkLine.section(_shape(def), def, 0)
	var pts: PackedVector2Array = sec.points
	var uu: PackedFloat32Array = sec.u
	for i: int in range(1, pts.size() - 1):
		assert_float(pts[i].distance_to(pts[i - 1])).is_less_equal(def.line_step + EPS)
		assert_float(uu[i]).is_greater(uu[i - 1])


func test_the_line_is_as_wide_as_the_shapes() -> void:
	var def: InkTendrilDef = _def()
	var sec: Dictionary = InkLine.section(_shape(def), def, 0)
	var line: Line2D = InkLine.make_line(sec, def, null)
	var ws: PackedFloat32Array = sec.widths
	var most: float = 0.0
	for w: float in ws:
		most = maxf(most, w)
	assert_float(line.width).is_equal_approx(most * 2.0, EPS)
	assert_float(line.width_curve.sample(0.0) * line.width / 2.0).is_equal_approx(ws[0], 0.01)
	assert_float(line.width_curve.sample(1.0) * line.width / 2.0).is_equal_approx(ws[ws.size() - 1], 0.01)
	line.free()


func test_the_line_thins_away_where_the_end_breaks_up() -> void:
	var def: InkTendrilDef = _def()
	assert_float(InkLine.end_taper(def.scatter_from, def)).is_equal(1.0)
	assert_float(InkLine.end_taper(def.scatter_from + def.line_end_taper, def)).is_equal(0.0)
	def.scatter_from = 1.0  # (no broken-up end)
	assert_float(InkLine.end_taper(1.0, def)).is_equal(1.0)


func test_a_round_start_reaches_back_a_radius() -> void:
	var def: InkTendrilDef = _def()
	var s: Dictionary = _shape(def)
	var half: int = CoreInk.half_index(s.u, def.plane)
	var sec: Dictionary = InkLine.section(s, def, half, -1, true)
	var r: float = (s.r as PackedFloat32Array)[half]
	assert_float((sec.widths as PackedFloat32Array)[0]).is_equal_approx(0.0, 0.01)
	assert_float(((s.u as PackedFloat32Array)[half] - (sec.u as PackedFloat32Array)[0]) * 1700.0).is_equal_approx(r, r * 0.05)


func test_a_rounded_corner_bends_gently_and_keeps_its_ends() -> void:
	# (along, then a right-angle corner, then down)
	var path: PackedVector2Array = PackedVector2Array()
	for i: int in 81:
		path.append(Vector2(minf(i, 40) * 4.0, maxf(i - 40, 0) * 4.0))
	var out: PackedVector2Array = InkTendril.rounded(path, 11.0)
	assert_vector(out[0]).is_equal(path[0])
	assert_vector(out[80]).is_equal(path[80])
	var most: float = 0.0
	for i: int in range(1, 80):
		most = maxf(most, absf((out[i] - out[i - 1]).angle_to(out[i + 1] - out[i])))
	assert_float(most).is_less(0.1)  # (was PI / 2 in one step)
	assert_array(InkTendril.rounded(path, 0.0)).is_equal(path)


func test_billow_is_calmer_before_the_plane() -> void:
	var def: InkTendrilDef = _def()
	def.line_back_variation = 0.0
	assert_float(InkLine.billow(123.0, def.plane * 0.5, 2.0, 0.0, def)).is_equal_approx(1.0, EPS)


func test_normals_are_across_the_line() -> void:
	var pts: PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(10, 0), Vector2(20, 0)])
	# (Line2D puts UV.y 0 on the direction's orthogonal: (y, -x))
	assert_vector(InkLine.normal_at(pts, 1)).is_equal_approx(Vector2(0, -1), Vector2(EPS, EPS))
	assert_vector(InkLine.normal_at(pts, 0)).is_equal_approx(Vector2(0, -1), Vector2(EPS, EPS))


func test_no_variation_keeps_the_width() -> void:
	var def: InkTendrilDef = _def()
	def.line_variation = 0.0
	def.line_lobes = 0.0
	for s: float in [0.0, 300.0, 1200.0]:
		assert_float(InkLine.billow(s, 0.8, 3.7, 1.0, def)).is_equal_approx(1.0, EPS)


func test_billow_rolls_out_from_the_core() -> void:
	var def: InkTendrilDef = _def()
	# (a width seen at s now is seen line_speed × dt further out later)
	var dt: float = 0.5
	var now: float = InkLine.billow(400.0, 0.9, 1.0, 0.3, def)
	assert_float(InkLine.billow(400.0 + def.line_speed * dt, 0.9, 1.0 + dt, 0.3, def)).is_equal_approx(now, EPS)


func test_billow_eases_off_at_the_plane() -> void:
	var def: InkTendrilDef = _def()
	def.line_plane_hold = 1.0
	assert_float(InkLine.billow(123.0, def.plane, 2.0, 0.0, def)).is_equal_approx(1.0, EPS)


func test_live_shapes_are_found_through_their_cells() -> void:
	var s: Solids = Solids.new()
	var square: PackedVector2Array = PackedVector2Array([Vector2(240, 240), Vector2(300, 240), Vector2(300, 300), Vector2(240, 300)])
	var far: PackedVector2Array = PackedVector2Array([Vector2(2000, 50), Vector2(2100, 50), Vector2(2050, 140)])
	var shapes: Array[PackedVector2Array] = [square, far]
	s.set_live(shapes)
	assert_bool(s.has_point(Vector2(270, 270))).is_true()  # (across a cell edge at 256)
	assert_bool(s.has_point(Vector2(250, 250))).is_true()
	assert_bool(s.has_point(Vector2(2050, 100))).is_true()
	assert_bool(s.has_point(Vector2(230, 270))).is_false()
	assert_bool(s.has_point(Vector2(-500, -500))).is_false()
	s.set_live([] as Array[PackedVector2Array])
	assert_bool(s.has_point(Vector2(270, 270))).is_false()
