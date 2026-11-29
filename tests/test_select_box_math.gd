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
	assert_bool(plugin.call(&"_sized", t)).is_false()  # (resized through resize_to, not `size` from a corner)
	assert_bool(plugin.call(&"_fits", t)).is_true()
	assert_bool(plugin.call(&"_fits", w)).is_true()


func test_pick_smallest_without_water() -> void:
	var hits: Array = [
		{ "area": INF, "key": Vector3i(0, 0, 1), "cover": false },
		{ "area": 500.0, "key": Vector3i(0, 0, 2), "cover": false },
		{ "area": 50.0, "key": Vector3i(0, 0, 3), "cover": false },
	]
	assert_int(BoxMath.pick(hits)).is_equal(2)


func test_pick_water_over_what_is_behind_it() -> void:
	var hits: Array = [
		{ "area": INF, "key": Vector3i(0, 0, 1), "cover": false },  # the root
		{ "area": 50.0, "key": Vector3i(0, 0, 2), "cover": false },  # a bone behind
		{ "area": 9000.0, "key": Vector3i(0, 0, 3), "cover": true },  # the water
		{ "area": 40.0, "key": Vector3i(-1000, 0, 9), "cover": false },  # the sky's canvas layer
	]
	assert_int(BoxMath.pick(hits)).is_equal(2)


func test_pick_what_is_in_front_of_water() -> void:
	var hits: Array = [
		{ "area": 9000.0, "key": Vector3i(0, 0, 3), "cover": true },
		{ "area": 60.0, "key": Vector3i(0, 0, 4), "cover": false },  # a rock in front
		{ "area": 30.0, "key": Vector3i(0, -1, 5), "cover": false },  # z below: behind
	]
	assert_int(BoxMath.pick(hits)).is_equal(1)
	assert_int(BoxMath.pick([])).is_equal(-1)


func test_water_resizes_its_fields_and_folds_scale() -> void:
	var w: Water = auto_free(Water.new())
	w.resize_to(Rect2(-50, 20, 600, 120))
	assert_that(w.edit_rect()).is_equal(Rect2(-50, 20, 600, 120))
	assert_vector(w.scale).is_equal(Vector2.ONE)
	w.scale = Vector2(2, 0.5)
	w.fold_scale()
	assert_vector(w.scale).is_equal(Vector2.ONE)
	assert_that(w.edit_rect()).is_equal(Rect2(-100, 10, 1200, 60))


func test_tear_resizes_about_its_new_middle_and_folds_scale() -> void:
	var t: Tear = auto_free(Tear.new())
	t.size = Vector2(200, 100)
	t.resize_to(Rect2(-100, -50, 300, 100))  # dragged the right edge out 100
	assert_vector(t.size).is_equal(Vector2(300, 100))
	assert_vector(t.position).is_equal(Vector2(50, 0))
	t.scale = Vector2(-2, 3)
	t.fold_scale()
	assert_vector(t.scale).is_equal(Vector2(-1, 1))  # the flip stays
	assert_vector(t.size).is_equal(Vector2(600, 300))


func test_waterfall_resizes_width_and_length_and_folds_scale() -> void:
	var f: Waterfall = auto_free(Waterfall.new())
	f.find_bottom = false
	var was: Rect2 = f.edit_rect()
	f.resize_to(Rect2(was.position, was.size + Vector2(40, 100)))
	assert_float(f.width).is_equal_approx(100.0, 0.01)
	assert_float(f.length).is_equal_approx(400.0, 0.01)
	assert_vector(f.scale).is_equal(Vector2.ONE)
	f.scale = Vector2(2, -2)  # flipped (an oil fall rising)
	f.fold_scale()
	assert_vector(f.scale).is_equal(Vector2(1, -1))
	assert_float(f.width).is_equal_approx(200.0, 0.01)
	assert_float(f.length).is_equal_approx(800.0, 0.01)
