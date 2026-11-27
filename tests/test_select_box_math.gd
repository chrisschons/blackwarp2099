extends GdUnitTestSuite
## The select box's maths (addons/select_box/box_math.gd): handles, resizing from a handle with
## the far side held (or the middle, or the aspect kept), rotating about a point, snapping a turn.

const BoxMath: Script = preload("res://addons/select_box/box_math.gd")
const R: Rect2 = Rect2(0, 0, 100, 50)


func test_handle_points() -> void:
	assert_vector(BoxMath.handle_point(R, -1, -1)).is_equal(Vector2(0, 0))
	assert_vector(BoxMath.handle_point(R, 1, 1)).is_equal(Vector2(100, 50))
	assert_vector(BoxMath.handle_point(R, 0, -1)).is_equal(Vector2(50, 0))
	assert_vector(BoxMath.handle_point(R, 1, 0)).is_equal(Vector2(100, 25))


func test_corner_drag_holds_the_far_corner() -> void:
	var m: Transform2D = BoxMath.scale_box(R, 1, 1, Vector2(200, 100), false, false)
	var r: Rect2 = BoxMath.xform_rect(m, R)
	assert_vector(r.position).is_equal_approx(Vector2(0, 0), Vector2(0.001, 0.001))
	assert_vector(r.size).is_equal_approx(Vector2(200, 100), Vector2(0.001, 0.001))


func test_edge_drag_changes_one_way() -> void:
	var m: Transform2D = BoxMath.scale_box(R, -1, 0, Vector2(-50, 999), false, false)
	var r: Rect2 = BoxMath.xform_rect(m, R)
	assert_vector(r.position).is_equal_approx(Vector2(-50, 0), Vector2(0.001, 0.001))
	assert_vector(r.size).is_equal_approx(Vector2(150, 50), Vector2(0.001, 0.001))


func test_from_center() -> void:
	var m: Transform2D = BoxMath.scale_box(R, 1, 0, Vector2(150, 0), false, true)
	var r: Rect2 = BoxMath.xform_rect(m, R)
	assert_vector(r.position).is_equal_approx(Vector2(-50, 0), Vector2(0.001, 0.001))
	assert_vector(r.size).is_equal_approx(Vector2(200, 50), Vector2(0.001, 0.001))


func test_keep_aspect() -> void:
	var m: Transform2D = BoxMath.scale_box(R, 1, 1, Vector2(300, 60), true, false)
	var r: Rect2 = BoxMath.xform_rect(m, R)
	assert_vector(r.size).is_equal_approx(Vector2(300, 150), Vector2(0.001, 0.001))


func test_never_zero() -> void:
	var m: Transform2D = BoxMath.scale_box(R, 1, 1, Vector2(0, 0), false, false)
	assert_float(absf(m.determinant())).is_greater(0.0)


func test_rotate_about() -> void:
	var m: Transform2D = BoxMath.rotate_about(Vector2(10, 10), PI / 2.0)
	assert_vector(m * Vector2(10, 10)).is_equal_approx(Vector2(10, 10), Vector2(0.001, 0.001))
	assert_vector(m * Vector2(20, 10)).is_equal_approx(Vector2(10, 20), Vector2(0.001, 0.001))


func test_snap_turn() -> void:
	var step: float = PI / 12.0
	var d: float = BoxMath.snap_turn(0.1, 0.3, step)  # 0.4 rad → 30° (0.5236)
	assert_float(0.1 + d).is_equal_approx(step * 2.0, 0.0001)


func test_axis_lock() -> void:
	assert_vector(BoxMath.axis_lock(Vector2(10, -3))).is_equal(Vector2(10, 0))
	assert_vector(BoxMath.axis_lock(Vector2(2, -30))).is_equal(Vector2(0, -30))


func test_pieces_that_draw_through_internal_children_report_their_box() -> void:
	var plugin: GDScript = load("res://addons/select_box/plugin.gd")
	var w: Water = auto_free(Water.new())
	w.left = 100.0
	w.right = 400.0
	w.surface_y = 50.0
	w.depth = 80.0
	assert_that(plugin.call(&"_own_rect", w)).is_equal(Rect2(100, 50, 300, 80))
	var t: Tear = auto_free(Tear.new())
	t.size = Vector2(200, 100)
	assert_that(plugin.call(&"_own_rect", t)).is_equal(Rect2(-100, -50, 200, 100))
	assert_bool(plugin.call(&"_sized", t)).is_false()  # (scaled, not resized from its corner)
