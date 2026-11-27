extends GdUnitTestSuite
## plans/complete/occlusion.md OC1: covered(), the covering set, the ease, z, TerrainPiece's Occluder.


## A 40 × 30 opaque block in a 60 × 50 image (a 10 px transparent border).
func _block_image() -> Image:
	var img: Image = Image.create(60, 50, false, Image.FORMAT_RGBA8)
	img.fill_rect(Rect2i(10, 10, 40, 30), Color.WHITE)
	return img


func _bitmap() -> BitMap:
	var bm: BitMap = BitMap.new()
	bm.create_from_image_alpha(_block_image(), 0.5)
	return bm


## Screen → texture px for a 60 × 50 texture drawn centred at (100, 100), twice as big.
func _xf() -> Transform2D:
	return Transform2D(Vector2(0.5, 0), Vector2(0, 0.5), Vector2(30, 25)) * Transform2D(0.0, Vector2(-100, -100))


func test_covered_over_the_opaque_middle() -> void:
	assert_bool(Occlusion.covered(Rect2(90, 90, 20, 20), _xf(), _bitmap())).is_true()


func test_not_covered_over_the_transparent_border() -> void:
	# texture px 2–8 → screen 44–56 across, 54–66 down (inside the quad, outside the block)
	assert_bool(Occlusion.covered(Rect2(44, 54, 12, 12), _xf(), _bitmap())).is_false()


func test_not_covered_off_the_quad() -> void:
	assert_bool(Occlusion.covered(Rect2(500, 500, 30, 30), _xf(), _bitmap())).is_false()


func test_covered_through_a_rotated_offset_transform() -> void:
	var xf: Transform2D = _xf() * Transform2D(PI / 2.0, Vector2.ZERO).affine_inverse()
	# turned a quarter round the origin: the block's middle (screen 100, 100) is now at (-100, 100)
	assert_bool(Occlusion.covered(Rect2(-110, 90, 20, 20), xf, _bitmap())).is_true()
	assert_bool(Occlusion.covered(Rect2(90, 90, 20, 20), xf, _bitmap())).is_false()


func test_only_part_of_the_character_needs_to_be_behind() -> void:
	# a big rect reaching just into the block's right edge (screen x 160 = texture px 60, block ends at 50 → 140)
	assert_bool(Occlusion.covered(Rect2(130, 60, 200, 80), _xf(), _bitmap())).is_true()


func test_ease_reaches_one_in_about_its_time_and_back() -> void:
	var a: float = 0.0
	var steps: int = 0
	while a < 1.0 and steps < 100:
		a = Occlusion.ease_amount(a, true, 1.0 / 60.0, 0.15)
		steps += 1
	assert_int(steps).is_between(8, 10)
	for i: int in 10:
		a = Occlusion.ease_amount(a, false, 1.0 / 60.0, 0.15)
	assert_float(a).is_equal(0.0)


func _occluder_sprite(at: Vector2, z: int) -> Sprite2D:
	var s: Sprite2D = auto_free(Sprite2D.new())
	s.texture = ImageTexture.create_from_image(_block_image())
	s.position = at
	s.z_index = z
	var o: Occluder = Occluder.new()
	s.add_child(o)
	add_child(s)
	return s


func _character(at: Vector2) -> Occludable:
	var body: Node2D = auto_free(Node2D.new())
	body.position = at
	var look: Sprite2D = Sprite2D.new()
	var img: Image = Image.create(10, 10, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	look.texture = ImageTexture.create_from_image(img)
	body.add_child(look)
	var o: Occludable = Occludable.make(Occludable.Kind.PLAYER)
	body.add_child(o)
	add_child(body)
	return o


func _step(m: Occlusion, n: int = 1) -> void:
	for i: int in n:
		m.step(1.0 / 60.0, Rect2(-5000, -5000, 10000, 10000))


func test_leaving_one_occluder_while_behind_another_stays_covered() -> void:
	var m: Occlusion = auto_free(Occlusion.new())
	var a: Sprite2D = _occluder_sprite(Vector2(300, 300), 10)
	var b: Sprite2D = _occluder_sprite(Vector2(310, 300), 10)
	var c: Occludable = _character(Vector2(305, 300))
	_step(m, 12)
	assert_int(c.covering.size()).is_equal(2)
	assert_float(c.amount).is_equal(1.0)
	a.position = Vector2(2000, 2000)
	_step(m)
	assert_int(c.covering.size()).is_equal(1)
	assert_float(c.amount).is_equal(1.0)
	b.position = Vector2(2000, 2000)
	_step(m, 12)
	assert_float(c.amount).is_equal(0.0)


func test_an_occluder_under_the_character_never_counts() -> void:
	var m: Occlusion = auto_free(Occlusion.new())
	_occluder_sprite(Vector2(600, 300), -5)
	var c: Occludable = _character(Vector2(600, 300))
	_step(m, 5)
	assert_int(c.covering.size()).is_equal(0)
	assert_float(c.amount).is_equal(0.0)


func test_fade_follows_the_player() -> void:
	var m: Occlusion = auto_free(Occlusion.new())
	var s: Sprite2D = _occluder_sprite(Vector2(900, 300), 10)
	var o: Occluder = s.get_child(0)
	o.mode = Occluder.Mode.FADE
	var c: Occludable = _character(Vector2(900, 300))
	_step(m, 12)
	assert_float(s.modulate.a).is_equal_approx(Tune.occlude_fade_alpha, 0.001)
	c.get_parent().position = Vector2(3000, 3000)
	_step(m, 12)
	assert_float(s.modulate.a).is_equal_approx(1.0, 0.001)


func _piece(mode: Occluder.Mode) -> TerrainPiece:
	var p: TerrainPiece = (load("res://areas/terrain/terrain_piece_template.tscn") as PackedScene).instantiate()
	var tex: ImageTexture = ImageTexture.create_from_image(_block_image())
	(p.get_node(^"Front") as Sprite2D).texture = tex
	(p.get_node(^"Base") as Sprite2D).texture = tex
	p.occlude = mode
	return auto_free(p)


func test_none_pieces_add_no_occluder() -> void:
	var p: TerrainPiece = _piece(Occluder.Mode.NONE)
	add_child(p)
	assert_object(p._occluder).is_null()
	assert_bool(Occluder.all.any(func(o: Occluder) -> bool: return o.get_parent() == p)).is_false()


func test_base_over_changes_the_targets() -> void:
	var p: TerrainPiece = _piece(Occluder.Mode.OUTLINE)
	add_child(p)
	assert_object(p._occluder).is_not_null()
	assert_int(p._occluder.targets.size()).is_equal(1)
	assert_object(p._occluder.targets[0]).is_same(p.get_node(^"Front"))
	p.base_over = true
	assert_int(p._occluder.targets.size()).is_equal(2)
	p.base_over = false
	assert_int(p._occluder.targets.size()).is_equal(1)


# ---------------- OC2: the outline ----------------

func test_screen_point_maps_to_texture_uv_through_a_turned_scaled_sprite() -> void:
	var s: Sprite2D = auto_free(Sprite2D.new())
	s.texture = ImageTexture.create_from_image(_block_image())  # 60 × 50, centred
	s.position = Vector2(400, 300)
	s.rotation = 0.6
	s.scale = Vector2(2.0, 1.5)
	s.offset = Vector2(5, -3)
	add_child(s)
	var xf: Transform2D = Occlusion.sprite_screen_to_pixel(s)
	var canvas: Transform2D = s.get_global_transform_with_canvas()
	for local: Vector2 in [Vector2(-25, -28), Vector2(35, 22), Vector2(5, -3)]:  # top left, bottom right, middle
		var uv: Vector2 = Occlusion.screen_to_uv(canvas * local, xf, Vector2(60, 50))
		var want: Vector2 = (local - Vector2(-25, -28)) / Vector2(60, 50)
		assert_vector(uv).is_equal_approx(want, Vector2(0.001, 0.001))


func test_flipped_sprite_maps_mirrored() -> void:
	var s: Sprite2D = auto_free(Sprite2D.new())
	s.texture = ImageTexture.create_from_image(_block_image())
	s.flip_h = true
	add_child(s)
	var uv: Vector2 = Occlusion.screen_to_uv(s.get_global_transform_with_canvas() * Vector2(-30, -25),
		Occlusion.sprite_screen_to_pixel(s), Vector2(60, 50))
	assert_vector(uv).is_equal_approx(Vector2(1, 0), Vector2(0.001, 0.001))


func test_mask_takes_at_most_two_occluders() -> void:
	var c: Occludable = _character(Vector2(1500, 300))
	for i: int in 4:
		_occluder_sprite(Vector2(1500 + i * 4, 300), 10)
	var m: Occlusion = auto_free(Occlusion.new())
	_step(m)
	assert_int(c.covering.size()).is_equal(4)
	var slots: Array[Dictionary] = []
	Occlusion.mask_slots(c, slots)
	assert_int(slots.size()).is_equal(2)


func test_outline_copies_follow_their_sources_and_hide_at_zero() -> void:
	var m: Occlusion = auto_free(Occlusion.new())
	add_child(m)
	_occluder_sprite(Vector2(1800, 300), 10)
	var c: Occludable = _character(Vector2(1800, 300))
	_step(m, 3)
	assert_object(c.outline).is_not_null()
	assert_bool(c.outline.visible).is_true()
	var src: Sprite2D = c.sources()[0] as Sprite2D
	var copy: Sprite2D = c.outline.get_child(0) as Sprite2D
	assert_vector(copy.global_position).is_equal_approx(src.global_position, Vector2(0.01, 0.01))
	(c.get_parent() as Node2D).position += Vector2(3, 2)
	_step(m)
	assert_vector(copy.global_position).is_equal_approx(src.global_position, Vector2(0.01, 0.01))
	(c.get_parent() as Node2D).position = Vector2(4000, 4000)
	_step(m, 12)
	assert_bool(c.outline.visible).is_false()


func test_every_outline_shares_one_shader() -> void:
	var a: OcclusionOutline = auto_free(OcclusionOutline.new())
	var b: OcclusionOutline = auto_free(OcclusionOutline.new())
	assert_object(a.mat.shader).is_same(b.mat.shader)
	assert_object(a.mat).is_not_same(b.mat)


# ---------------- OC3: the halftone cut ----------------

func test_halftone_keeps_all_outside_none_at_the_centre_more_further_out() -> void:
	var c: Vector2 = Vector2(500, 400)
	for a: float in [0.0, 1.0, 2.0, 3.0, 4.0, 5.0]:
		assert_bool(Occlusion.halftone_keep(c + Vector2.from_angle(a) * 130.0, c, 120.0, 10.0, 0.7854)).is_true()
	assert_bool(Occlusion.halftone_keep(c, c, 120.0, 10.0, 0.7854)).is_false()
	var last: float = -1.0
	for ring: int in [20, 50, 80, 110]:
		var kept: int = 0
		for i: int in 400:
			var p: Vector2 = c + Vector2.from_angle(i * 0.0157 * 4.0) * (ring + (i % 7))
			if Occlusion.halftone_keep(p, c, 120.0, 10.0, 0.7854):
				kept += 1
		var share: float = kept / 400.0
		assert_float(share).is_greater_equal(last)
		last = share
	assert_float(last).is_greater(0.6)


func test_hole_radius_follows_the_stretch() -> void:
	var fin: Transform2D = Transform2D(0.0, Vector2(1.5, 1.5), 0.0, Vector2(10, 0))
	var h: Vector3 = Occlusion.to_framebuffer(Vector2(100, 200), 120.0, fin)
	assert_float(h.z).is_equal_approx(180.0, 0.001)
	assert_float(h.x).is_equal_approx(160.0, 0.001)
	assert_float(h.y).is_equal_approx(300.0, 0.001)


func test_halftone_target_gets_its_own_cut_material_and_none_does_not() -> void:
	var shared: ShaderMaterial = AtmosphereDef.material({ "color": Color(0.3, 0.4, 0.5), "amount": 0.4 })
	var cut: Sprite2D = auto_free(Sprite2D.new())
	cut.material = shared
	var o: Occluder = Occluder.new()
	o.mode = Occluder.Mode.HALFTONE
	cut.add_child(o)
	add_child(cut)
	var m: ShaderMaterial = cut.material
	assert_object(m).is_not_same(shared)
	assert_bool(m.get_shader_parameter(&"occ_on")).is_true()
	assert_bool(AtmosphereDef.is_masked(cut)).is_true()
	assert_float(m.get_shader_parameter(&"amount")).is_equal_approx(0.4, 0.001)  # (the layer's look kept)
	assert_bool(shared.get_shader_parameter(&"occ_on") == true).is_false()
	var plain: Sprite2D = auto_free(Sprite2D.new())
	var po: Occluder = Occluder.new()
	po.mode = Occluder.Mode.OUTLINE
	plain.add_child(po)
	add_child(plain)
	assert_object(plain.material).is_null()


# ---------------- OC4 ----------------

func test_surge_swaps_the_outline_colours() -> void:
	var paper: Color = Tune.occlude_player_color
	assert_object(Occlusion.surge_color(paper, 0.0)).is_equal(paper)
	var c: Color = Occlusion.surge_color(paper, 1.0)
	assert_float(c.get_luminance()).is_less(0.1)  # paper → ink
	var rim: Color = Occlusion.surge_color(Fx.INK, 1.0)
	assert_float(rim.get_luminance()).is_greater(0.8)  # ink → paper


func test_two_players_give_two_holes() -> void:
	var m: Occlusion = auto_free(Occlusion.new())
	var s: Sprite2D = _occluder_sprite(Vector2(2400, 300), 10)
	(s.get_child(0) as Occluder).mode = Occluder.Mode.HALFTONE
	(s.get_child(0) as Occluder)._prepare()
	_character(Vector2(2395, 300))
	_character(Vector2(2410, 300))
	_step(m, 12)
	var holes: PackedVector4Array = (s.material as ShaderMaterial).get_shader_parameter(&"occ_holes")
	assert_float(holes[0].w).is_greater(0.0)
	assert_float(holes[1].w).is_greater(0.0)
	assert_bool(holes[0].x == holes[1].x).is_false()


func test_paused_world_eases_everything_out() -> void:
	var m: Occlusion = auto_free(Occlusion.new())
	_occluder_sprite(Vector2(2700, 300), 10)
	var c: Occludable = _character(Vector2(2700, 300))
	_step(m, 12)
	assert_float(c.outline_amount).is_equal(1.0)
	for i: int in 12:
		m.step(1.0 / 60.0, Rect2(-5000, -5000, 10000, 10000), true)
	assert_float(c.outline_amount).is_equal(0.0)
	assert_float(c.amount).is_equal(0.0)


func test_leaving_and_coming_back_keeps_one_outline() -> void:
	var m: Occlusion = auto_free(Occlusion.new())
	_occluder_sprite(Vector2(3000, 300), 10)
	for round_: int in 3:
		var c: Occludable = _character(Vector2(3000, 300))
		_step(m, 3)
		assert_object(c.outline).is_not_null()
		var body: Node = c.get_parent()
		remove_child(body)
		body.free()
	var count: int = 0
	for n: Node in find_children("*", "OcclusionOutline", true, false):
		count += 1
	assert_int(count).is_equal(0)
