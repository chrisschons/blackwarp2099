extends GdUnitTestSuite
## plans/terrain.md TR1: a TerrainPiece's parts take their z from z_for, relative to their layer.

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
