extends GdUnitTestSuite
## LinkRouter: which sides the World tab's passage curves leave from, and that they stay clear.

const R = preload("res://addons/world_editor/link_router.gd")


## Whether a route's curve goes back into either of its own rooms (past its anchors).
func _enters_own(r: Dictionary, a_box: Rect2, b_box: Rect2) -> bool:
	var pts: PackedVector2Array = R.sample(r.points)
	return R.path_hits_rect(pts, a_box, r.a, R.OWN_SKIP) or R.path_hits_rect(pts, b_box, r.b, R.OWN_SKIP)


func test_side_by_side_connect_on_facing_sides() -> void:
	var r: Dictionary = R.route(Rect2(0, 0, 100, 100), Vector2(50, 50), Rect2(200, 0, 100, 100), Vector2(250, 50))
	assert_int(r.a_side).is_equal(R.Side.RIGHT)
	assert_int(r.b_side).is_equal(R.Side.LEFT)
	assert_int(r.crossings).is_equal(0)


## The real map: brute-bar and secret-stash side by side, overlapping vertically.
func test_brute_bar_to_secret_stash() -> void:
	var bar: Rect2 = Rect2(-301, 668, 180.1, 100)
	var stash: Rect2 = Rect2(-58, 718, 240, 120)
	var r: Dictionary = R.route(bar, Vector2(-151.9, 734.4), stash, Vector2(-2.8, 784.4))
	assert_int(r.a_side).is_equal(R.Side.RIGHT)
	assert_int(r.b_side).is_equal(R.Side.LEFT)
	var gap: float = stash.position.x - bar.end.x
	assert_float(R.length(R.sample(r.points))).is_less(1.5 * gap)


func test_room_above_connects_bottom_to_top() -> void:
	var top: Rect2 = Rect2(0, 0, 200, 100)
	var low: Rect2 = Rect2(0, 300, 200, 100)
	for doors: Array in [[Vector2(100, 50), Vector2(100, 350)], [Vector2(15, 50), Vector2(185, 350)], [Vector2(190, 20), Vector2(10, 390)]]:
		var r: Dictionary = R.route(top, doors[0], low, doors[1])
		assert_int(r.a_side).is_equal(R.Side.BOTTOM)
		assert_int(r.b_side).is_equal(R.Side.TOP)


func test_door_near_far_side_still_leaves_facing_target() -> void:
	var a: Rect2 = Rect2(0, 0, 300, 100)
	var b: Rect2 = Rect2(500, 0, 100, 100)
	var r: Dictionary = R.route(a, Vector2(10, 50), b, Vector2(550, 50))
	assert_int(r.a_side).is_equal(R.Side.RIGHT)
	assert_int(r.b_side).is_equal(R.Side.LEFT)
	assert_int(r.crossings).is_equal(0)


## B placed all round A, near and far, doors in corners: the curve never re-enters either room.
func test_never_through_own_rooms() -> void:
	var a: Rect2 = Rect2(0, 0, 200, 120)
	var doors: Array[Vector2] = [Vector2(10, 10), Vector2(190, 110), Vector2(100, 60), Vector2(10, 110)]
	for dist: float in [30.0, 120.0, 400.0]:
		for n: int in 8:
			var dir: Vector2 = Vector2.RIGHT.rotated(TAU * n / 8.0)
			var c: Vector2 = a.get_center() + dir * (Vector2(100, 60).length() + dist + 90.0)
			var b: Rect2 = Rect2(c - Vector2(80, 50), Vector2(160, 100))
			for da: Vector2 in doors:
				var db: Vector2 = b.position + Vector2(160, 100) - da * 0.8
				var r: Dictionary = R.route(a, da, b, db)
				assert_int(r.crossings).override_failure_message("crosses at dist %s dir %d door %s" % [dist, n, da]).is_equal(0)
				assert_bool(_enters_own(r, a, b)).is_false()


## brute-outpost → brute-bar on the real map: the old nearest-side pick hooked out of brute-bar's
## left side and cut back through it.
func test_brute_outpost_to_brute_bar_stays_out() -> void:
	var outpost: Rect2 = Rect2(-346, 361, 240, 245)
	var bar: Rect2 = Rect2(-301, 668, 180.1, 100)
	var r: Dictionary = R.route(outpost, Vector2(-252.1, 534.2), bar, Vector2(-270.4, 701.9))
	assert_int(r.a_side).is_equal(R.Side.BOTTOM)
	assert_int(r.b_side).is_equal(R.Side.TOP)
	assert_bool(_enters_own(r, outpost, bar)).is_false()


func test_room_between_is_avoided() -> void:
	var a: Rect2 = Rect2(0, 0, 100, 100)
	var b: Rect2 = Rect2(200, 0, 100, 100)
	var wall: Rect2 = Rect2(130, 10, 40, 80)
	var r: Dictionary = R.route(a, Vector2(90, 50), b, Vector2(210, 50), [wall] as Array[Rect2])
	assert_int(r.crossings).is_equal(0)
	assert_bool(r.a_side == R.Side.RIGHT and r.b_side == R.Side.LEFT).is_false()
	assert_bool(R.path_hits_rect(R.sample(r.points), wall.grow(R.MARGIN))).is_false()


func test_facing_aligned_ends_are_almost_straight() -> void:
	var r: Dictionary = R.route(Rect2(0, 0, 100, 100), Vector2(50, 50), Rect2(140, 0, 100, 100), Vector2(190, 50))
	assert_float(R.length(R.sample(r.points))).is_equal_approx(40.0, 0.5)


func test_crowded_side_anchors_are_spread() -> void:
	var boxes: Array[Rect2] = [Rect2(0, 0, 100, 100), Rect2(300, -100, 100, 100), Rect2(300, 100, 100, 100)]
	var links: Array[Dictionary] = [
		{ "a": 0, "a_door": Vector2(80, 50), "b": 1, "b_door": Vector2(350, -50) },
		{ "a": 0, "a_door": Vector2(80, 50), "b": 2, "b_door": Vector2(350, 150) },
	]
	var routes: Array[Dictionary] = R.route_all(links, boxes, [] as Array[Rect2])
	assert_int(routes[0].a_side).is_equal(R.Side.RIGHT)
	assert_int(routes[1].a_side).is_equal(R.Side.RIGHT)
	var pa: Vector2 = routes[0].a
	var pb: Vector2 = routes[1].a
	assert_float(absf(pa.y - pb.y)).is_greater_equal(R.SPREAD - 0.01)
	assert_float(pa.y).is_less(pb.y)  # the one heading up leaves above
	assert_float(pa.x).is_equal(100.0)
	assert_vector(routes[0].points[0]).is_equal(pa)


func test_segment_hits_rect() -> void:
	var r: Rect2 = Rect2(0, 0, 10, 10)
	assert_bool(R.segment_hits_rect(Vector2(-5, 5), Vector2(15, 5), r)).is_true()
	assert_bool(R.segment_hits_rect(Vector2(-5, -5), Vector2(-1, 20), r)).is_false()
	assert_bool(R.segment_hits_rect(Vector2(2, 2), Vector2(3, 3), r)).is_true()
	assert_bool(R.segment_hits_rect(Vector2(-5, 12), Vector2(15, 12), r)).is_false()
