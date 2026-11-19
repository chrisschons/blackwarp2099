extends GdUnitTestSuite
## Bullets in a real room (regressions). T2.4 once broke the full-charge split without any test
## noticing: a full-charge bomb that blows must leave its bomblets.


func test_full_charge_bomb_splits() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://rooms/test_room.tscn")
	var bullets: Bullets = runner.find_child("Bullets")
	var bomb: WeaponDef = load("res://content/weapons/bomb.tres")
	bullets.clear()
	bullets.add(bomb.on_fire[0], Vector2(1200, 300), Vector2.ZERO, bomb.full_charge)
	bullets._life[0] = 0.001  # blows on the next step
	await runner.simulate_frames(4)
	assert_int(bullets.count()).is_equal(bomb.full_charge.split_count)


func test_plain_bomb_does_not_split() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://rooms/test_room.tscn")
	var bullets: Bullets = runner.find_child("Bullets")
	var bomb: WeaponDef = load("res://content/weapons/bomb.tres")
	bullets.clear()
	bullets.add(bomb.on_fire[0], Vector2(1200, 300), Vector2.ZERO)
	bullets._life[0] = 0.001
	await runner.simulate_frames(4)
	assert_int(bullets.count()).is_equal(0)
