extends GdUnitTestSuite
## PC6: the ink tendril's maths (areas/pieces/ink_tendril.gd).

const EPS: float = 0.001
const FROM: Vector2 = Vector2(180, 690)
const TO: Vector2 = Vector2(1750, 140)
const WALLS: Rect2 = Rect2(0, 0, 1440, 810)


func test_same_seed_same_tendril() -> void:
	var def: InkTendrilDef = InkTendrilDef.new()
	var a: Dictionary = InkTendril.make(12, def, FROM, TO, WALLS)
	var b: Dictionary = InkTendril.make(12, def, FROM, TO, WALLS)
	var c: Dictionary = InkTendril.make(13, def, FROM, TO, WALLS)
	assert_array(a.path).is_equal(b.path)
	assert_array(a.pos).is_equal(b.pos)
	assert_array(a.r).is_equal(b.r)
	assert_array(a.coef).is_equal(b.coef)
	assert_bool(a.path == c.path).is_false()


func test_spacing_tight_then_normal() -> void:
	var def: InkTendrilDef = InkTendrilDef.new()
	assert_float(InkTendril.spacing_at(0.0, def)).is_equal_approx(5.0, EPS)
	assert_float(InkTendril.spacing_at(0.2, def)).is_equal_approx(5.0, EPS)
	assert_float(InkTendril.spacing_at(0.4, def)).is_equal_approx(18.0, EPS)
	assert_float(InkTendril.spacing_at(0.9, def)).is_equal_approx(18.0, EPS)
	# and the placed shapes follow it along a straight line
	var line: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2(2000, 0)])
	var pl: Array = InkTendril.place(line, def)
	var pos: PackedVector2Array = pl[0]
	var us: PackedFloat32Array = pl[1]
	assert_float(pos[1].x - pos[0].x).is_equal_approx(5.0, EPS)
	for i: int in range(1, pos.size()):
		if us[i - 1] >= 0.4:
			assert_float(pos[i].x - pos[i - 1].x).is_equal_approx(18.0, EPS)


func test_size_11_at_the_start_120_at_the_end() -> void:
	var def: InkTendrilDef = InkTendrilDef.new()
	assert_float(InkTendril.radius_at(0.0, 0.0, def)).is_equal_approx(11.0, EPS)
	for wob: float in [-1.0, 0.0, 1.0]:
		assert_float(InkTendril.radius_at(1.0, wob, def)).is_equal_approx(120.0, EPS)


func test_no_deformation_before_three_quarters() -> void:
	var def: InkTendrilDef = InkTendrilDef.new()
	assert_float(InkTendril.deform_at(0.5, def)).is_equal(0.0)
	assert_float(InkTendril.deform_at(0.75, def)).is_equal(0.0)
	assert_float(InkTendril.deform_at(1.0, def)).is_equal_approx(1.0, EPS)
	var s: Dictionary = InkTendril.make(7, def, FROM, TO, WALLS)
	var us: PackedFloat32Array = s.u
	var coef: PackedFloat32Array = s.coef
	for i: int in us.size():
		if us[i] < def.deform_from:
			for k: int in InkTendril.HARMONICS * 2:
				assert_float(coef[i * InkTendril.HARMONICS * 2 + k]).is_equal(0.0)
	# a round shape's outline is a circle
	for q: Vector2 in InkTendril.outline(Vector2(10, 20), 30.0, coef, 0, 16, def.min_scale):
		assert_float(q.distance_to(Vector2(10, 20))).is_equal_approx(30.0, EPS)


func test_a_burst_only_turns_while_running() -> void:
	for kind: int in 3:
		var b: Dictionary = { "kind": kind, "n": 40, "i": 0, "side": 1.0, "rate": 0.1, "flip": 8 }
		assert_float(InkTendril.burst_turn(b)).is_equal(0.0)
		var turned: bool = false
		for i: int in range(1, 41):
			b.i = i
			if absf(InkTendril.burst_turn(b)) > 0.0:
				turned = true
		assert_bool(turned).is_true()
		b.i = 41
		assert_float(InkTendril.burst_turn(b)).is_equal(0.0)


func test_smoothing_keeps_the_ends() -> void:
	var pts: PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(10, 10), Vector2(20, 0), Vector2(30, 10)])
	var s: PackedVector2Array = InkTendril.smoothed(pts, 4)
	assert_vector(s[0]).is_equal(pts[0])
	assert_vector(s[3]).is_equal(pts[3])


func test_the_tear_is_the_last_shapes_full_only_at_the_end() -> void:
	var def: InkTendrilDef = InkTendrilDef.new()
	var t: PackedFloat32Array = InkTendril.tear_levels(20, def)
	assert_float(t[19]).is_equal(1.0)
	for i: int in 20:
		if i < 20 - 1 - def.tear_before:
			assert_float(t[i]).is_equal(0.0)
		elif i < 19:
			assert_float(t[i]).is_greater(0.0)
			assert_float(t[i]).is_less(1.0)
			assert_float(t[i]).is_less(t[i + 1])
	assert_int(InkTendril.tear_levels(1, def).size()).is_equal(1)


func test_no_deform_amount_keeps_the_outlines_round() -> void:
	var def: InkTendrilDef = InkTendrilDef.new()
	def.deform_amount = 0.0
	var s: Dictionary = InkTendril.make(12, def, FROM, TO, WALLS)
	for c: float in s.coef as PackedFloat32Array:
		assert_float(c).is_equal(0.0)
	var pos: PackedVector2Array = s.pos
	var rs: PackedFloat32Array = s.r
	var last: int = pos.size() - 1
	for q: Vector2 in InkTendril.outline(pos[last], rs[last], s.coef, last * InkTendril.HARMONICS * 2, 32, def.min_scale):
		assert_float(q.distance_to(pos[last])).is_equal_approx(rs[last], EPS)


func test_the_blob_wraps_the_plane_shape_and_follows_the_seed() -> void:
	var def: InkTendrilDef = InkTendrilDef.new()
	var a: Dictionary = InkTendril.make(12, def, FROM, TO, WALLS)
	var b: Dictionary = InkTendril.make(12, def, FROM, TO, WALLS)
	var c: Dictionary = InkTendril.make(13, def, FROM, TO, WALLS)
	assert_float((a.u as PackedFloat32Array)[a.blob_at]).is_greater_equal(def.plane)
	assert_array(a.blob_spec).is_equal(b.blob_spec)
	assert_bool(a.blob_spec == c.blob_spec).is_false()
	var mid: Vector2 = (a.pos as PackedVector2Array)[a.blob_at]
	var r: float = (a.r as PackedFloat32Array)[a.blob_at]
	var inside: bool = false
	for loop: PackedVector2Array in InkTendril.blob_contour(InkTendril.blob_balls(12, mid, r)):
		inside = inside or Geometry2D.is_point_in_polygon(mid, loop)
	assert_bool(inside).is_true()
	# (its quad holds every ball as it moves)
	var spec: Array[Vector4] = a.blob_spec
	var e: float = InkTendril.blob_extent(spec, def.blob_motion)
	for k: Vector4 in spec:
		assert_float(k.y * (1.0 + def.blob_motion) + k.z * 1.5).is_less_equal(e)


func test_radius_runs_start_to_plane_to_end() -> void:
	var def: InkTendrilDef = InkTendrilDef.new()
	def.grow = 0.0
	def.radius_start = 30.0
	def.radius_plane = 80.0
	def.radius_end = 2.0
	assert_float(InkTendril.radius_at(0.0, 0.0, def)).is_equal_approx(30.0, EPS)
	assert_float(InkTendril.radius_at(def.plane * 0.5, 0.0, def)).is_equal_approx(55.0, EPS)
	assert_float(InkTendril.radius_at(def.plane, 0.0, def)).is_equal_approx(80.0, EPS)
	assert_float(InkTendril.radius_at(1.0, 0.0, def)).is_equal_approx(2.0, EPS)


func test_scatter_only_breaks_up_the_last_stretch() -> void:
	var def: InkTendrilDef = InkTendrilDef.new()
	var a: Dictionary = InkTendril.make(12, def, FROM, TO, WALLS)
	var b: Dictionary = InkTendril.make(12, def, FROM, TO, WALLS)
	assert_array(a.pos).is_equal(b.pos)
	assert_array(a.skip).is_equal(b.skip)
	var us: PackedFloat32Array = a.u
	var skip: PackedByteArray = a.skip
	var squash: PackedFloat32Array = a.squash
	var m: int = us.size()
	var dropped: int = 0
	for i: int in m:
		if us[i] < def.scatter_from:
			assert_int(skip[i]).is_equal(0)
			assert_float(squash[i]).is_equal(0.0)
		dropped += skip[i]
	assert_int(skip[m - 1]).is_equal(0)
	assert_int(dropped).is_greater(0)
	def.scatter_from = 1.0
	var c: Dictionary = InkTendril.make(12, def, FROM, TO, WALLS)
	for k: int in (c.skip as PackedByteArray):
		assert_int(k).is_equal(0)
