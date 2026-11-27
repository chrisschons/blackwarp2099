extends GdUnitTestSuite
## plans/complete/wisps.md WS1: the host's traced outline (HostOutline), emitting from it, world-space
## particles, rate by speed, the WISP particle.


## A 40 × 30 filled block in a 60 × 50 image (a 10 px transparent border).
func _block_image() -> Image:
	var img: Image = Image.create(60, 50, false, Image.FORMAT_RGBA8)
	img.fill_rect(Rect2i(10, 10, 40, 30), Color.WHITE)
	return img


func _wisp_def(rate: float, by_speed: bool) -> EffectDef:
	var d: EffectDef = EffectDef.new()
	d.loop = true
	var L: EffectLayer = EffectLayer.new()
	L.rate = rate
	L.rate_by_speed = by_speed
	L.rate_max = rate * 4.0
	L.rate_range = Vector2(0, 400)
	L.from = EffectLayer.From.OUTLINE
	L.from_edge = true
	L.aim = EffectLayer.Aim.NORMAL
	L.arc = 0.0
	L.speed = 50.0
	L.life = 5.0
	L.particle = EffectLayer.Particle.WISP
	d.layers = [L]
	return d


func test_traced_square_is_close_to_the_square() -> void:
	var polys: Array[PackedVector2Array] = HostOutline.trace(_block_image(), 0, 1.0)
	assert_int(polys.size()).is_equal(1)
	var r: Rect2 = Rect2(polys[0][0], Vector2.ZERO)
	for v: Vector2 in polys[0]:
		r = r.expand(v)
	assert_float(r.position.x).is_equal_approx(10.0, 1.5)
	assert_float(r.position.y).is_equal_approx(10.0, 1.5)
	assert_float(r.size.x).is_equal_approx(40.0, 2.0)
	assert_float(r.size.y).is_equal_approx(30.0, 2.0)
	var area: float = 0.0  # (shoelace)
	for i: int in polys[0].size():
		area += polys[0][i].cross(polys[0][(i + 1) % polys[0].size()])
	assert_float(absf(area) / 2.0).is_equal_approx(1200.0, 120.0)


func test_trace_grows_past_the_texture_edge() -> void:
	var img: Image = Image.create(20, 20, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	var polys: Array[PackedVector2Array] = HostOutline.trace(img, 2, 1.0)
	var r: Rect2 = Rect2(polys[0][0], Vector2.ZERO)
	for v: Vector2 in polys[0]:
		r = r.expand(v)
	assert_float(r.position.x).is_less(-1.0)
	assert_float(r.end.x).is_greater(21.0)


func test_edge_samples_face_outward() -> void:
	var polys: Array[PackedVector2Array] = HostOutline.trace(_block_image(), 2, 1.0)
	var s: Dictionary = EmitShape.build(polys)
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = 99
	var centre: Vector2 = Vector2(30, 25)
	for i: int in 300:
		var at: Dictionary = EmitShape.sample(s, true, r.randf(), r.randf(), r.randf())
		assert_float(((at.p as Vector2) - centre).dot(at.n)).is_greater(0.0)
		assert_bool(Geometry2D.is_point_in_polygon((at.p as Vector2) + (at.n as Vector2) * 0.5, polys[0])).is_false()


func test_sprite_outline_in_the_host_space() -> void:
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	host.position = Vector2(500, 300)
	var s: Sprite2D = Sprite2D.new()
	s.texture = ImageTexture.create_from_image(_block_image())  # centred: the block spans -20..20, -15..15
	host.add_child(s)
	var polys: Array[PackedVector2Array] = HostOutline.of(host)
	assert_int(polys.size()).is_equal(1)
	var r: Rect2 = Rect2(polys[0][0], Vector2.ZERO)
	for v: Vector2 in polys[0]:
		r = r.expand(v)
	assert_float(r.get_center().x).is_equal_approx(0.0, 1.5)
	assert_float(r.get_center().y).is_equal_approx(0.0, 1.5)
	assert_float(r.size.x).is_between(40.0, 46.0)


func test_overlapping_parts_merge_into_one() -> void:
	var a: PackedVector2Array = [Vector2(0, 0), Vector2(20, 0), Vector2(20, 20), Vector2(0, 20)]
	var b: PackedVector2Array = [Vector2(10, 10), Vector2(30, 10), Vector2(30, 30), Vector2(10, 30)]
	var far: PackedVector2Array = [Vector2(100, 0), Vector2(110, 0), Vector2(110, 10), Vector2(100, 10)]
	assert_int(HostOutline.merge([a, b, far]).size()).is_equal(2)


func test_enemy_without_sprites_uses_its_circle() -> void:
	var e: Enemy = auto_free(Enemy.new())
	var polys: Array[PackedVector2Array] = HostOutline.of(e)
	assert_int(polys.size()).is_equal(1)
	assert_float(polys[0][0].length()).is_equal_approx(10.0, 0.01)


func test_outline_emits_round_the_host_and_outward() -> void:
	var fx: Fx = auto_free(Fx.new())
	add_child(fx)
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	host.position = Vector2(200, 100)
	var s: Sprite2D = Sprite2D.new()
	s.texture = ImageTexture.create_from_image(_block_image())
	host.add_child(s)
	var d: EffectDef = _wisp_def(0.0, false)
	(d.layers[0] as EffectLayer).burst = 40
	fx.play(d, { "host": host })
	assert_int((fx._over.parts as Array).size()).is_equal(40)
	for q: Dictionary in fx._over.parts:
		var off: Vector2 = (q.p as Vector2) - host.position
		assert_float(absf(off.x)).is_less(25.0)
		assert_float(absf(off.y)).is_less(20.0)
		assert_float(off.dot(q.v)).is_greater(0.0)  # going out


func test_host_particles_stay_in_the_world() -> void:
	var fx: Fx = auto_free(Fx.new())
	add_child(fx)
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	var d: EffectDef = _wisp_def(0.0, false)
	var L: EffectLayer = d.layers[0]
	L.burst = 10
	L.speed = 0.0
	fx.play(d, { "host": host })
	var before: Array[Vector2] = []
	for q: Dictionary in fx._over.parts:
		before.append(q.p)
	host.position = Vector2(300, 0)
	fx._physics_process(0.016)
	for i: int in before.size():
		assert_vector((fx._over.parts[i] as Dictionary).p).is_equal_approx(before[i], Vector2(0.01, 0.01))


func test_rate_by_speed_emits_more_while_moving() -> void:
	var still: int = _emitted_over(0.0)
	var moving: int = _emitted_over(300.0)
	assert_int(moving).is_greater(still * 2)


func _emitted_over(speed: float) -> int:
	var fx: Fx = auto_free(Fx.new())
	add_child(fx)
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	fx.play(_wisp_def(20.0, true), { "host": host })
	for i: int in 60:
		host.position.x += speed / 60.0
		fx._physics_process(1.0 / 60.0)
	return (fx._over.parts as Array).size()


func test_wisp_draws_as_a_textured_quad() -> void:
	var L: EffectLayer = EffectLayer.new()
	L.particle = EffectLayer.Particle.WISP
	assert_object(Fx.particle_texture(L)).is_same(Fx.WISP)
	assert_object(Fx.WISP).is_not_null()
	L.particle = EffectLayer.Particle.SPLAT
	assert_object(Fx.particle_texture(L)).is_null()


func test_wisp_texture_is_soft_and_not_round() -> void:
	var img: Image = Fx.WISP.get_image()
	var w: int = img.get_width()
	var h: int = img.get_height()
	assert_int(w).is_greater(h)  # long, not a dot
	var soft: int = 0
	for y: int in h:  # across the head: alpha falls off over several pixels
		var a: float = img.get_pixel(int(w * 0.85), y).a
		if a > 0.05 and a < 0.95:
			soft += 1
	assert_int(soft).is_greater(4)


# ---------------- WS2: the Spirit ----------------

func _tongue_layer(outline: bool) -> EffectLayer:
	var L: EffectLayer = EffectLayer.new()
	L.kind = EffectLayer.Kind.RIBBON
	L.tongues = 4
	L.orbit_radius = 30.0
	L.orbit_outline = outline
	L.orbit_speed = 0.8
	L.orbit_noise = 0.7
	L.life = 0.4
	L.width = 10.0
	return L


func test_tongue_stays_within_its_orbit() -> void:
	var L: EffectLayer = _tongue_layer(false)
	var at: Vector2 = Vector2(100, 50)
	var reach: float = L.orbit_radius * (1.0 + L.orbit_noise / 2.0) + 0.001
	for k: int in 6:
		var tg: Dictionary = { "phase": k / 6.0, "seed": k * 13.7, "speed_k": 1.0 + 0.1 * k }
		for i: int in 200:
			var p: Vector2 = Fx.tongue_point(at, null, {}, L, tg, i * 0.05)
			assert_float(p.distance_to(at)).is_less_equal(reach)
			assert_float(p.distance_to(at)).is_greater_equal(L.orbit_radius * (1.0 - L.orbit_noise / 2.0) - 0.001)


func test_tongue_round_the_outline_stays_near_it() -> void:
	var L: EffectLayer = _tongue_layer(true)
	L.orbit_radius = 6.0
	var box: PackedVector2Array = [Vector2(-20, -10), Vector2(20, -10), Vector2(20, 10), Vector2(-20, 10)]
	var orbit: Dictionary = EmitShape.build([box])
	var xf: Transform2D = Transform2D(0.0, Vector2(300, 200))
	var tg: Dictionary = { "phase": 0.0, "seed": 3.0, "speed_k": 1.0 }
	for i: int in 100:
		var p: Vector2 = Fx.tongue_point(Vector2(300, 200), xf, orbit, L, tg, i * 0.07) - Vector2(300, 200)
		assert_bool(Geometry2D.is_point_in_polygon(p, box)).is_false()  # outside the outline
		assert_float(absf(p.x)).is_less_equal(20.0 + 6.0 * 1.35 + 0.01)
		assert_float(absf(p.y)).is_less_equal(10.0 + 6.0 * 1.35 + 0.01)


func test_tongue_trails_stay_in_the_world() -> void:
	var fx: Fx = auto_free(Fx.new())
	add_child(fx)
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	var d: EffectDef = EffectDef.new()
	d.loop = true
	d.layers = [_tongue_layer(false)]
	fx.play(d, { "host": host })
	for i: int in 10:
		fx._physics_process(1.0 / 60.0)
	assert_int((fx._over.ribbons as Array).size()).is_equal(4)
	var r: Dictionary = fx._over.ribbons[0]
	var before: PackedVector2Array = r.p
	assert_int(before.size()).is_greater(2)
	host.position = Vector2(400, 0)
	fx._physics_process(1.0 / 60.0)
	var pts: PackedVector2Array = r.p
	var shift: int = 0 if pts[0].is_equal_approx(before[0]) else 1  # (a new head may have gone in at the front)
	for i: int in mini(before.size(), pts.size() - shift):  # the old points are where they were
		assert_vector(pts[i + shift]).is_equal_approx(before[i], Vector2(0.01, 0.01))


func test_added_effects_draw_additive_and_others_do_not() -> void:
	var fx: Fx = auto_free(Fx.new())
	add_child(fx)
	var d: EffectDef = EffectDef.new()
	d.blend = EffectDef.Blend.ADD
	var L: EffectLayer = EffectLayer.new()
	L.burst = 5
	d.layers = [L]
	fx.play(d)
	assert_int((fx._add.parts as Array).size()).is_equal(5)
	assert_int((fx._over.parts as Array).size()).is_equal(0)
	assert_int((fx._add_node.material as CanvasItemMaterial).blend_mode).is_equal(CanvasItemMaterial.BLEND_MODE_ADD)
	assert_object(fx.material).is_null()
	assert_object(fx._under_node.material).is_null()
	d.blend = EffectDef.Blend.MIX
	fx.play(d)
	assert_int((fx._over.parts as Array).size()).is_equal(5)


func test_core_is_over_the_ribbon_and_narrower() -> void:
	var L: EffectLayer = _tongue_layer(false)
	L.core = 0.4
	var pts: PackedVector2Array = []
	var born: PackedFloat32Array = []
	for i: int in 6:
		pts.append(Vector2(i * 10.0, 0.0))
		born.append(1.0 - i * 0.05)
	var s: Dictionary = Fx.ribbon_strip({ "L": L, "p": pts, "born": born, "now": 1.0, "color": Color.RED })
	var halves: Array = s.half
	assert_int(halves.size()).is_equal(2)
	for i: int in 6:
		assert_float((halves[1] as PackedFloat32Array)[i]).is_less((halves[0] as PackedFloat32Array)[i] + 0.0001)
	assert_float((halves[1] as PackedFloat32Array)[0]).is_less((halves[0] as PackedFloat32Array)[0])
	var idx: PackedInt32Array = s.indices
	var tris: int = idx.size() / 3
	assert_int(tris).is_equal(2 * 2 * 5)
	assert_int(idx[idx.size() - 1]).is_greater_equal(12)  # the core's points come after the ribbon's (drawn over)
	assert_object((s.colors as PackedColorArray)[12]).is_equal(L.core_color)
