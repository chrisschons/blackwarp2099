extends GdUnitTestSuite
## plans/occlusion.md OC1: covered(), the covering set, the ease, z, TerrainPiece's Occluder.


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
