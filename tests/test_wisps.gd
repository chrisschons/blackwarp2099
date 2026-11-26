extends GdUnitTestSuite
## plans/wisps.md WS1: the host's traced outline (HostOutline), emitting from it, world-space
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
