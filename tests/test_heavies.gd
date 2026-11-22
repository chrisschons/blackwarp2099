extends GdUnitTestSuite
## The heavies (H1): the Punch through its behaviour must play as it did in T1.3.

const PUNCH: String = "res://content/heavies/punch.tres"


func _room() -> GdUnitSceneRunner:
	Run.heavy = load(PUNCH)
	return scene_runner("res://rooms/sandbox/test_room.tscn")


func test_punch_numbers_unchanged() -> void:
	var h: HeavyDef = load(PUNCH)
	var b: PunchBehaviour = h.behaviour
	assert_object(b).is_not_null()
	assert_float(h.cooldown).is_equal(0.38)
	assert_float(h.damage).is_equal(4.5)
	assert_float(h.knock).is_equal(520.0)
	assert_float(h.shake).is_equal(5.0)
	assert_float(h.hitstop).is_equal(0.06)
	assert_float(b.anim).is_equal(0.18)
	assert_float(b.lunge).is_equal(14.0)
	assert_float(b.reach).is_equal(120.0)
	assert_float(b.half_height).is_equal(45.0)
	assert_float(b.reflect_reach).is_equal(110.0)
	assert_float(b.reflect_damage).is_equal(2.0)
	assert_float(h.block_after).is_equal(0.22)
	assert_float(h.block_slow).is_equal(0.5)
	assert_float(h.block_reach).is_equal(46.0)
	assert_float(h.block_damage).is_equal(1.0)


func test_punch_box() -> void:
	assert_bool(PunchBehaviour.reaches(Vector2(100, 0), 10.0, 1.0, 120.0, 45.0)).is_true()
	assert_bool(PunchBehaviour.reaches(Vector2(131, 0), 10.0, 1.0, 120.0, 45.0)).is_false()
	assert_bool(PunchBehaviour.reaches(Vector2(-100, 0), 10.0, 1.0, 120.0, 45.0)).is_false()
	assert_bool(PunchBehaviour.reaches(Vector2(-100, 0), 10.0, -1.0, 120.0, 45.0)).is_true()
	assert_bool(PunchBehaviour.reaches(Vector2(50, 56), 10.0, 1.0, 120.0, 45.0)).is_false()


func test_punch_hits_dummy_with_hitstop_and_lunge() -> void:
	var runner: GdUnitSceneRunner = _room()
	var player: Player = runner.find_child("Player")
	var slot: HeavySlot = player.heavy
	var dummy: Enemy = runner.find_child("Dummy1")
	await runner.simulate_frames(2)
	player.face = 1
	dummy.position = player.position + Vector2(70, 0)
	var x0: float = player.position.x
	assert_float(dummy.hp).is_equal(30.0)
	slot.strike()
	assert_float(dummy.hp).is_equal_approx(30.0 - 4.5 * Combat.damage_scale(), 0.001)
	assert_float(player.position.x).is_equal_approx(x0 + 14.0, 0.001)
	assert_float(Combat.current.stop).is_greater(0.0)


func test_punch_and_block_reflect() -> void:
	var runner: GdUnitSceneRunner = _room()
	var player: Player = runner.find_child("Player")
	var slot: HeavySlot = player.heavy
	var bullets: Bullets = runner.find_child("Bullets")
	await runner.simulate_frames(2)
	player.face = 1
	var shot: ProjectileDef = load("res://content/projectiles/enemy_turret.tres")
	bullets.clear()
	bullets.add(shot, player.position + Vector2(80, 0), Vector2(-100, 0), null, null, true)
	slot.strike()
	assert_int(bullets._enemy[0]).is_equal(0)
	assert_float(bullets._vel[0].x).is_greater(0.0)
	bullets.clear()  # the block: a shot within 46 bounces back for half the punch's 2
	bullets.add(shot, player.position + Vector2(30, 0), Vector2(-100, 0), null, null, true)
	assert_bool(slot.reflect(load(PUNCH).block_reach, load(PUNCH).block_damage)).is_true()
	assert_float(bullets._damage[0]).is_equal_approx(1.0 * Combat.damage_scale(), 0.001)


func test_dash_overrides_movement_and_respects_fixed() -> void:
	var runner: GdUnitSceneRunner = _room()
	var player: Player = runner.find_child("Player")
	await runner.simulate_frames(2)
	var x0: float = player.position.x
	player.dash(0.1, Vector2(600, 0))
	assert_bool(player.dashing()).is_true()
	await runner.simulate_frames(4, 20)
	assert_float(player.position.x).is_greater(x0 + 20.0)
	player.fixed = true
	player._dash = 0.0
	player.dash(0.1, Vector2(600, 0))
	assert_bool(player.dashing()).is_false()


func test_every_heavy_loads_in_order_with_a_behaviour() -> void:
	var paths: Array[String] = HeavyDef.paths()
	assert_array(paths.slice(0, 6).map(func(p: String) -> String: return p.get_file().get_basename())) \
		.is_equal(["punch", "swipe", "longswipe", "ram", "uppercut", "slam"])
	for path: String in paths:
		var h: HeavyDef = load(path)
		assert_object(h.behaviour).override_failure_message(path).is_not_null()
		assert_float(h.block_after).override_failure_message(path).is_greater(0.0)  # every heavy blocks
		assert_float(h.proc).is_equal(1.5)


func test_every_heavy_hits_a_dummy_in_front_once() -> void:
	for path: String in HeavyDef.paths():
		Run.heavy = load(path)
		var runner: GdUnitSceneRunner = scene_runner("res://rooms/sandbox/test_room.tscn")
		var player: Player = runner.find_child("Player")
		var dummy: Enemy = runner.find_child("Dummy1")
		await runner.simulate_frames(2)
		player.face = 1
		dummy.position = player.position + Vector2(60, 0)
		player.heavy.strike()
		await runner.simulate_frames(30, 16)
		assert_float(dummy.hp).override_failure_message(path) \
			.is_equal_approx(30.0 - Run.heavy.damage * Combat.damage_scale(), 0.001)


func test_ram_and_uppercut_move_the_player() -> void:
	for id: String in ["ram", "uppercut"]:
		Run.heavy = load("res://content/heavies/%s.tres" % id)
		var runner: GdUnitSceneRunner = scene_runner("res://rooms/sandbox/test_room.tscn")
		var player: Player = runner.find_child("Player")
		await runner.simulate_frames(2)
		player.face = 1
		var at: Vector2 = player.position
		player.heavy.strike()
		await runner.simulate_frames(10, 16)
		assert_float(player.position.x).override_failure_message(id).is_greater(at.x + 8.0)
		if id == "uppercut":
			assert_float(player.position.y).is_less(at.y - 20.0)


func test_swipe_cuts_a_shot_in_front() -> void:
	Run.heavy = load("res://content/heavies/swipe.tres")
	var runner: GdUnitSceneRunner = scene_runner("res://rooms/sandbox/test_room.tscn")
	var player: Player = runner.find_child("Player")
	var bullets: Bullets = runner.find_child("Bullets")
	await runner.simulate_frames(2)
	player.face = 1
	bullets.clear()
	bullets.add(load("res://content/projectiles/enemy_turret.tres"), player.position + Vector2(60, 10),
		Vector2(-50, 0), null, null, true)
	player.heavy.strike()
	assert_int(bullets.count()).is_equal(0)
