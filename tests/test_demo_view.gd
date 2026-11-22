extends GdUnitTestSuite
## Demo's camera and arena rules (tools/workshop/demo_view.gd, WS-R1).


func test_zoom_keeps_the_point_under_the_cursor() -> void:
	var vp: Vector2 = Vector2(1280, 720)
	var center: Vector2 = Vector2(1200, 675)
	var cursor: Vector2 = Vector2(1000, 200)
	var z: float = 0.5
	var world: Vector2 = center + (cursor - vp / 2.0) / z
	var r: Array = DemoView.zoom_about(center, z, cursor, vp, 2.0, 0.1, 10.0)
	assert_float(r[1]).is_equal(1.0)
	assert_vector((r[0] as Vector2) + (cursor - vp / 2.0) / float(r[1])).is_equal_approx(world, Vector2(0.001, 0.001))


func test_zoom_is_limited() -> void:
	assert_float(DemoView.zoom_about(Vector2.ZERO, 1.0, Vector2.ZERO, Vector2(100, 100), 100.0, 0.5, 4.0)[1]).is_equal(4.0)
	assert_float(DemoView.zoom_about(Vector2.ZERO, 1.0, Vector2.ZERO, Vector2(100, 100), 0.01, 0.5, 4.0)[1]).is_equal(0.5)


func test_fit_shows_the_whole_arena() -> void:
	var vp: Vector2 = Vector2(720, 1280)  # a tall view
	var arena: Vector2 = DemoView.arena_for(vp, 1.875)
	assert_vector(arena).is_equal(Vector2(1350, 2400))
	assert_float(DemoView.fit_zoom(vp, arena)).is_equal_approx(1.0 / 1.875, 0.0001)


func test_walls_sit_on_the_edges() -> void:
	var walls: Array[Rect2] = DemoView.wall_rects(Vector2(1000, 500), 20.0)
	assert_int(walls.size()).is_equal(4)
	var all: Rect2 = walls[0]
	for w: Rect2 in walls:
		all = all.merge(w)
	assert_vector(all.size).is_equal(Vector2(1000, 500))
	assert_vector(DemoView.inside(Vector2(-5, 900), 10.0, Vector2(1000, 500), 20.0)).is_equal(Vector2(30, 470))


func test_view_centre_stays_over_the_arena() -> void:
	assert_vector(DemoView.clamp_center(Vector2(-100, 3000), Vector2(2400, 1350))).is_equal(Vector2(0, 1350))
