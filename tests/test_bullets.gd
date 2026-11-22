extends GdUnitTestSuite
## Bullets in a real room (regressions). T2.4 once broke the full-charge split without any test
## noticing: a full-charge bomb that blows must leave its bomblets.


func test_full_charge_bomb_splits() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://rooms/sandbox/test_room.tscn")
	var bullets: Bullets = runner.find_child("Bullets")
	var bomb: WeaponDef = load("res://content/weapons/bomb.tres")
	bullets.clear()
	bullets.add(bomb.on_fire[0], Vector2(1200, 300), Vector2.ZERO, bomb.full_charge)
	bullets._life[0] = 0.001  # blows on the next step
	await runner.simulate_frames(4)
	assert_int(bullets.count()).is_equal(bomb.full_charge.split_count)


func test_plain_bomb_does_not_split() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://rooms/sandbox/test_room.tscn")
	var bullets: Bullets = runner.find_child("Bullets")
	var bomb: WeaponDef = load("res://content/weapons/bomb.tres")
	bullets.clear()
	bullets.add(bomb.on_fire[0], Vector2(1200, 300), Vector2.ZERO)
	bullets._life[0] = 0.001
	await runner.simulate_frames(4)
	assert_int(bullets.count()).is_equal(0)


## A drill inside terrain crawls on at `dig` of its speed instead of ending at the wall.
func test_drill_digs_through_terrain_slowly() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://rooms/sandbox/test_room.tscn")
	var bullets: Bullets = runner.find_child("Bullets")
	var room: Room = bullets._room
	var at: Vector2 = Vector2(-1, -1)
	for y: int in range(20, int(room.size.y) - 20, 8):
		for x: int in range(20, int(room.size.x) - 20, 8):
			var p: Vector2 = Vector2(x, y)
			if room.solids.has_point_fast(p) and room.solids.has_point_fast(p + Vector2(16, 0)) \
					and room.solids.has_point_fast(p - Vector2(16, 0)):
				at = p
				break
		if at.x >= 0.0:
			break
	assert_float(at.x).is_greater_equal(0.0)
	var drill: ProjectileDef = load("res://content/projectiles/drill.tres")
	bullets.clear()
	bullets.add(drill, at, Vector2(drill.speed, 0.0))
	bullets._step(0.05)
	assert_int(bullets.count()).is_equal(1)
	assert_float(bullets._pos[0].x - at.x).is_equal_approx(drill.speed * drill.dig * 0.05, 0.01)
