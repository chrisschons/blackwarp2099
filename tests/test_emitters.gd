extends GdUnitTestSuite
## plans/complete/particles.md P3: polygon and edge emitters (EmitShape), Aim.NORMAL, AmbientEffect sleeping
## off screen and living in its parent's space, drips hanging before they fall.

## An L: a 20 × 10 bar (area 200) with a 10 × 10 leg under its left half (area 100).
const L_SHAPE: PackedVector2Array = [Vector2(0, 0), Vector2(20, 0), Vector2(20, 10), Vector2(10, 10),
	Vector2(10, 20), Vector2(0, 20)]
## 30 wide, 10 tall: 60 of its 80 px of outline are top and bottom.
const BOX: PackedVector2Array = [Vector2(0, 0), Vector2(30, 0), Vector2(30, 10), Vector2(0, 10)]


func _rng() -> RandomNumberGenerator:
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = 1234
	return r


func test_inside_sampling_is_uniform_by_area() -> void:
	var s: Dictionary = EmitShape.build([L_SHAPE])
	var r: RandomNumberGenerator = _rng()
	var leg: int = 0
	var n: int = 6000
	for i: int in n:
		var p: Vector2 = EmitShape.sample(s, false, r.randf(), r.randf(), r.randf()).p
		assert_bool(Geometry2D.is_point_in_polygon(p, L_SHAPE) or p.x <= 20.001).is_true()
		if p.y > 10.0:
			leg += 1
	assert_float(float(leg) / n).is_between(0.30, 0.366)  # a third of the area


func test_edge_sampling_is_weighted_by_length() -> void:
	var s: Dictionary = EmitShape.build([BOX])
	var r: RandomNumberGenerator = _rng()
	var flat: int = 0
	var n: int = 4000
	for i: int in n:
		var at: Dictionary = EmitShape.sample(s, true, r.randf(), r.randf(), r.randf())
		if absf((at.t as Vector2).y) < 0.01:
			flat += 1
	assert_float(float(flat) / n).is_between(0.72, 0.78)


func test_facing_filter_keeps_edges_within_tolerance() -> void:
	var down: Dictionary = EmitShape.build([BOX], 90.0, 30.0)
	assert_int((down.edges as Array).size()).is_equal(1)
	var n: Vector2 = down.edges[0].n
	assert_float(n.y).is_equal_approx(1.0, 0.001)
	assert_int((EmitShape.build([BOX], -90.0, 30.0).edges as Array).size()).is_equal(1)
	assert_int((EmitShape.build([BOX], 0.0, 100.0).edges as Array).size()).is_equal(3)  # right, top, bottom
	assert_int((EmitShape.build([BOX]).edges as Array).size()).is_equal(4)


func test_normals_point_out_either_winding() -> void:
	var back: PackedVector2Array = BOX.duplicate()
	back.reverse()
	for poly: PackedVector2Array in [BOX, back]:
		for e: Dictionary in EmitShape.build([poly]).edges:
			var mid: Vector2 = ((e.a as Vector2) + (e.b as Vector2)) / 2.0
			assert_bool(Geometry2D.is_point_in_polygon(mid + (e.n as Vector2) * 0.5, poly)).is_false()


func test_aim_normal_points_out_of_the_polygon() -> void:
	var L: EffectLayer = EffectLayer.new()
	L.from = EffectLayer.From.POLYGON
	L.from_edge = true
	L.aim = EffectLayer.Aim.NORMAL
	L.arc = 0.0
	L.speed = 100.0
	var g: Dictionary = { "parts": [] }
	var inst: Dictionary = { "at": Vector2.ZERO, "dir": Vector2.RIGHT, "color": Color.WHITE, "power": 1.0, "set": {},
		"shapes": { L: EmitShape.build([L_SHAPE]) } }
	Fx.emit_into(g, inst, L, 50)
	assert_int((g.parts as Array).size()).is_equal(50)
	for q: Dictionary in g.parts:
		var ahead: Vector2 = (q.p as Vector2) + (q.v as Vector2).normalized() * 0.5
		assert_bool(Geometry2D.is_point_in_polygon(ahead, L_SHAPE)).is_false()


func test_in_rect_keeps_edges_in_view() -> void:
	var s: Dictionary = EmitShape.in_rect(EmitShape.build([BOX]), Rect2(-5, -5, 40, 10))  # the top edge only
	assert_int((s.edges as Array).size()).is_equal(1)


func test_awake_by_screen_rect() -> void:
	assert_bool(AmbientEffect.awake(Rect2(100, 100, 10, 10), Vector2(1280, 720), 200.0)).is_true()
	assert_bool(AmbientEffect.awake(Rect2(1400, 100, 10, 10), Vector2(1280, 720), 200.0)).is_true()  # in the margin
	assert_bool(AmbientEffect.awake(Rect2(5000, 5000, 10, 10), Vector2(1280, 720), 200.0)).is_false()


func _ambient(sleep: bool) -> AmbientEffect:
	var d: EffectDef = EffectDef.new()
	d.lit = true
	var L: EffectLayer = EffectLayer.new()
	L.burst = 5
	L.life = 1.0
	L.speed = 50.0
	d.layers = [L]
	var a: AmbientEffect = AmbientEffect.new()
	a.effect = d
	a.sleep_off_screen = sleep
	a.margin = 10.0
	return a


func test_off_screen_ambient_does_not_step() -> void:
	var a: AmbientEffect = auto_free(_ambient(true))
	a.position = Vector2(100000, 100000)
	add_child(a)
	assert_int(a.particles().size()).is_equal(5)
	a._physics_process(0.5)
	assert_bool(a.asleep()).is_true()
	assert_float(a.particles()[0].life).is_equal_approx(1.0, 0.0001)
	a.sleep_off_screen = false
	a._physics_process(0.5)
	assert_float(a.particles()[0].life).is_equal_approx(0.5, 0.0001)


func test_ambient_particles_live_in_parent_space() -> void:
	var parent: Node2D = auto_free(Node2D.new())
	add_child(parent)
	var a: AmbientEffect = _ambient(false)
	parent.add_child(a)
	var p: Vector2 = a.particles()[0].p
	var before: Vector2 = a.to_global(p)
	parent.position += Vector2(300, 40)
	assert_vector(a.particles()[0].p).is_equal(p)  # same in its own space
	assert_vector(a.to_global(p)).is_equal(before + Vector2(300, 40))  # moved with the parent


func test_hang_keeps_still_then_falls() -> void:
	var L: EffectLayer = EffectLayer.new()
	L.gravity = 1000.0
	var q: Dictionary = { "p": Vector2.ZERO, "v": Vector2.ZERO, "r": 1.0, "life": 2.0, "max": 2.0, "grow": 0.0,
		"L": L, "rot": 0.0, "spin": 0.0, "hits": 0, "rest": false, "hang": 0.5 }
	var landed: Array[Dictionary] = []
	for i: int in 10:  # 0.25 s
		Fx.step_particle(q, L, 0.025, 0.0, null, landed)
	assert_vector(q.p).is_equal(Vector2.ZERO)
	for i: int in 20:  # 0.5 s more: falling
		Fx.step_particle(q, L, 0.025, 0.0, null, landed)
	assert_float((q.p as Vector2).y).is_greater(10.0)
