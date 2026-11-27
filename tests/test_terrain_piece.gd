extends GdUnitTestSuite
## plans/complete/terrain.md TR1: a TerrainPiece's parts take their z from z_for, relative to their layer.

const PLAY_Z: int = -60


func _piece(parts: Array[StringName]) -> TerrainPiece:
	var p: TerrainPiece = TerrainPiece.new()
	for n: StringName in parts:
		var s: Sprite2D = Sprite2D.new()
		s.name = n
		p.add_child(s)
	return p


func _z(p: TerrainPiece, part: NodePath) -> int:
	return (p.get_node(part) as Sprite2D).z_index


func test_z_for_gives_the_three_offsets() -> void:
	assert_int(TerrainPiece.z_for(&"Back", false)).is_equal(TerrainPiece.BACK)
	assert_int(TerrainPiece.z_for(&"Base", false)).is_equal(TerrainPiece.BASE)
	assert_int(TerrainPiece.z_for(&"Front", false)).is_equal(TerrainPiece.FRONT)


func test_base_over_moves_base_to_front() -> void:
	assert_int(TerrainPiece.z_for(&"Base", true)).is_equal(TerrainPiece.FRONT)
	assert_int(TerrainPiece.z_for(&"Back", true)).is_equal(TerrainPiece.BACK)
	assert_int(TerrainPiece.z_for(&"Front", true)).is_equal(TerrainPiece.FRONT)


func test_a_piece_with_only_a_base_applies() -> void:
	var p: TerrainPiece = auto_free(_piece([&"Base"]))
	add_child(p)
	assert_int(_z(p, ^"Base")).is_equal(TerrainPiece.BASE)
	assert_bool((p.get_node(^"Base") as Sprite2D).z_as_relative).is_true()


func test_order_on_the_play_layer() -> void:
	var layer: Node2D = auto_free(Node2D.new())
	layer.z_index = PLAY_Z
	var p: TerrainPiece = _piece([&"Back", &"Base", &"Front"])
	layer.add_child(p)
	add_child(layer)
	var back: int = PLAY_Z + _z(p, ^"Back")
	var base: int = PLAY_Z + _z(p, ^"Base")
	var front: int = PLAY_Z + _z(p, ^"Front")
	assert_bool(back < base).is_true()
	assert_bool(base < -1).is_true()  # under fx (-1), the player and shots (0)
	assert_bool(front > 1).is_true()  # over enemies in front (+1)
	assert_bool(front < 200).is_true()  # under the first front layer
	assert_bool(back > -199).is_true()  # over the nearest behind layer


func test_toggling_base_over_changes_only_base() -> void:
	var p: TerrainPiece = auto_free(_piece([&"Back", &"Base", &"Front"]))
	add_child(p)
	var back: int = _z(p, ^"Back")
	var front: int = _z(p, ^"Front")
	p.base_over = true
	assert_int(_z(p, ^"Base")).is_equal(TerrainPiece.FRONT)
	assert_int(_z(p, ^"Back")).is_equal(back)
	assert_int(_z(p, ^"Front")).is_equal(front)
	p.base_over = false
	assert_int(_z(p, ^"Base")).is_equal(TerrainPiece.BASE)


func test_float_rock_001_has_all_three_parts() -> void:
	var p: TerrainPiece = auto_free((load("res://areas/terrain/float_rock_001.tscn") as PackedScene).instantiate())
	add_child(p)
	for part: NodePath in [^"Back", ^"Base", ^"Front"]:
		assert_object((p.get_node(part) as Sprite2D).texture).is_not_null()
	assert_int(_z(p, ^"Back")).is_equal(TerrainPiece.BACK)
	assert_int(_z(p, ^"Front")).is_equal(TerrainPiece.FRONT)
	assert_bool((p.get_node(^"CollisionPolygon2D") as CollisionPolygon2D).polygon.is_empty()).is_false()


## TR2: a filled square inside a transparent border traces to (about) that square.
func test_trace_of_a_square_is_the_square() -> void:
	var img: Image = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	img.fill_rect(Rect2i(16, 16, 32, 32), Color.WHITE)
	var poly: PackedVector2Array = TerrainPiece.trace(img, 0.5, 0, 1.0)
	assert_int(poly.size()).is_greater_equal(4)
	var r: Rect2 = Rect2(poly[0], Vector2.ZERO)
	for p: Vector2 in poly:
		r = r.expand(p)
	assert_vector(r.position).is_equal_approx(Vector2(16, 16), Vector2(2, 2))
	assert_vector(r.end).is_equal_approx(Vector2(48, 48), Vector2(2, 2))


func test_trace_grows_and_ignores_empty_images() -> void:
	var img: Image = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	assert_bool(TerrainPiece.trace(img).is_empty()).is_true()
	img.fill_rect(Rect2i(16, 16, 32, 32), Color.WHITE)
	var poly: PackedVector2Array = TerrainPiece.trace(img, 0.5, 4, 1.0)
	var r: Rect2 = Rect2(poly[0], Vector2.ZERO)
	for p: Vector2 in poly:
		r = r.expand(p)
	assert_float(r.size.x).is_greater(34.0)


## Traced into a piece: the polygon lands round the Base sprite, in the collision node's space.
func test_trace_collision_follows_the_base_transform() -> void:
	var img: Image = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	img.fill_rect(Rect2i(16, 16, 32, 32), Color.WHITE)
	var p: TerrainPiece = auto_free(_piece([&"Base"]))
	var base: Sprite2D = p.get_node(^"Base")
	base.texture = ImageTexture.create_from_image(img)
	base.position = Vector2(100, 0)
	var col: CollisionPolygon2D = CollisionPolygon2D.new()
	col.name = &"CollisionPolygon2D"
	col.position = Vector2(-10, -10)
	p.add_child(col)
	add_child(p)
	p.trace_grow = 0
	p.trace_detail = 1.0
	p.trace_collision()
	var r: Rect2 = Rect2(col.polygon[0], Vector2.ZERO)
	for v: Vector2 in col.polygon:
		r = r.expand(v)
	# Square spans -16..16 about the centred sprite at (100, 0); the polygon node sits at (-10, -10).
	assert_vector(r.position).is_equal_approx(Vector2(94, -6), Vector2(2, 2))
	assert_vector(r.end).is_equal_approx(Vector2(126, 26), Vector2(2, 2))
