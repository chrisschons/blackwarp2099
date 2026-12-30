extends GdUnitTestSuite
## The Beast attacks: the Punch, its combo and what every Beast attack shares.

const PUNCH: String = "res://content/beasts/punch.tres"


func _room() -> GdUnitSceneRunner:
	Run.beast = load(PUNCH)
	return scene_runner("res://tests/scenes/test_area.tscn")


func test_punch_numbers() -> void:
	var h: BeastDef = load(PUNCH)
	var b: PunchBehaviour = h.behaviour
	assert_object(b).is_not_null()
	assert_float(h.cooldown).is_equal(0.14)
	assert_float(h.chain_window).is_equal(0.3)
	assert_float(h.damage).is_equal(3.0)
	assert_float(h.knock).is_equal(200.0)
	assert_float(h.shake).is_equal(2.0)
	assert_float(h.hitstop).is_equal(0.02)
	assert_float(b.anim).is_equal(0.12)
	assert_float(b.lunge).is_equal(8.0)
	assert_float(b.reach).is_equal(120.0)
	assert_float(b.half_height).is_equal(55.0)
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
	var slot: BeastSlot = player.beast
	var dummy: Enemy = runner.find_child("Dummy1")
	await runner.simulate_frames(2)
	player.face = 1
	dummy.position = player.position + Vector2(70, 0)
	var x0: float = player.position.x
	assert_float(dummy.hp).is_equal(30.0)
	slot.strike()
	assert_float(dummy.hp).is_equal_approx(30.0 - 3.0 * Combat.damage_scale(), 0.001)
	assert_float(player.position.x).is_equal_approx(x0 + 8.0, 0.001)
	assert_float(Combat.current.stop).is_greater(0.0)


func test_punch_and_block_reflect() -> void:
	var runner: GdUnitSceneRunner = _room()
	var player: Player = runner.find_child("Player")
	var slot: BeastSlot = player.beast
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


func test_every_beast_loads_in_order_with_a_behaviour() -> void:
	var paths: Array[String] = BeastDef.paths()
	assert_array(paths.slice(0, 6).map(func(p: String) -> String: return p.get_file().get_basename())) \
		.is_equal(["punch", "swipe", "longswipe", "ram", "uppercut", "slam"])
	for path: String in paths:
		var h: BeastDef = load(path)
		assert_object(h.behaviour).override_failure_message(path).is_not_null()
		assert_float(h.block_after).override_failure_message(path).is_greater(0.0)  # every Beast attack blocks
		assert_float(h.proc).is_equal(1.0 if path == PUNCH else 1.5)  # (the punch lands more often)


func test_every_beast_hits_a_dummy_in_front_once() -> void:
	for path: String in BeastDef.paths():
		Run.beast = load(path)
		var runner: GdUnitSceneRunner = scene_runner("res://tests/scenes/test_area.tscn")
		var player: Player = runner.find_child("Player")
		var dummy: Enemy = runner.find_child("Dummy1")
		await runner.simulate_frames(2)
		player.face = 1
		dummy.position = player.position + Vector2(60, 0)
		player.beast.strike()
		await runner.simulate_frames(30, 16)
		assert_float(dummy.hp).override_failure_message("%s left %s" % [path, dummy.hp]) \
			.is_equal_approx(30.0 - Run.beast.damage * Combat.damage_scale(), 0.001)
		(player.get_node("Shape") as CollisionShape2D).disabled = true  # (this room stays till the test ends: out of the next one's way)


func test_ram_and_uppercut_move_the_player() -> void:
	for id: String in ["ram", "uppercut"]:
		Run.beast = load("res://content/beasts/%s.tres" % id)
		var runner: GdUnitSceneRunner = scene_runner("res://tests/scenes/test_area.tscn")
		var player: Player = runner.find_child("Player")
		await runner.simulate_frames(2)
		player.face = 1
		var at: Vector2 = player.position
		player.beast.strike()
		await runner.simulate_frames(10, 16)
		assert_float(player.position.x).override_failure_message(id).is_greater(at.x + 8.0)
		if id == "uppercut":
			assert_float(player.position.y).is_less(at.y - 20.0)


func test_swipe_cuts_a_shot_in_front() -> void:
	Run.beast = load("res://content/beasts/swipe.tres")
	var runner: GdUnitSceneRunner = scene_runner("res://tests/scenes/test_area.tscn")
	var player: Player = runner.find_child("Player")
	var bullets: Bullets = runner.find_child("Bullets")
	await runner.simulate_frames(2)
	player.face = 1
	bullets.clear()
	bullets.add(load("res://content/projectiles/enemy_turret.tres"), player.position + Vector2(60, 10),
		Vector2(-50, 0), null, null, true)
	player.beast.strike()
	assert_int(bullets.count()).is_equal(0)


# ---------------- the punch combo ----------------

const SAVE: String = "user://test_beasts_progress.json"
const ALL: Array[String] = ["swipe", "uppercut", "long_swipe", "shockwave"]

var _path: String
var _found: Array[String]


func before_test() -> void:
	_path = Progress.path
	_found = Progress.unlocked_combos.duplicate()
	Progress.path = SAVE
	Progress.unlocked_combos = []


func after_test() -> void:
	Input.action_release("beast")
	Progress.path = _path
	Progress.unlocked_combos = _found
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)


func _names(moves: Array[BeastDef]) -> Array:
	return moves.map(func(m: BeastDef) -> String: return m.name)


func test_combo_moves_join_in_their_own_order() -> void:
	var h: BeastDef = load(PUNCH)
	assert_array(_names(h.moves([]))).is_equal(["Punch", "Punch"])
	assert_array(_names(h.moves(["shockwave", "swipe"]))).is_equal(["Punch", "Punch", "Swipe", "Shockwave"])
	assert_array(_names(h.moves(ALL))).is_equal(["Punch", "Punch", "Swipe", "Uppercut", "Long swipe", "Shockwave"])


func test_combo_builds_in_damage() -> void:
	var last: float = 0.0
	for m: BeastDef in (load(PUNCH) as BeastDef).moves(ALL):
		assert_float(m.damage).is_greater_equal(last)
		assert_object(m.behaviour).is_not_null()
		last = m.damage


func test_the_whole_combo_is_quick() -> void:
	var all: Array[BeastDef] = (load(PUNCH) as BeastDef).moves(ALL)
	var before_last: float = 0.0
	for m: BeastDef in all.slice(0, -1):
		before_last += m.cooldown
	assert_float(before_last).is_less_equal(0.85)  # first punch to Shockwave, tapping fast
	assert_float(all[-1].cooldown).is_less_equal(0.35)


func test_strikes_walk_the_combo_and_a_gap_starts_it_over() -> void:
	var runner: GdUnitSceneRunner = _room()
	var slot: BeastSlot = (runner.find_child("Player") as Player).beast
	Progress.unlocked_combos = ["swipe"]
	await runner.simulate_frames(2)
	var struck: Array = []
	var note: Callable = func(s: StringName) -> void: struck.append(String(s))
	Events.beast.connect(note)
	for i: int in 4:
		slot.strike()
	Events.beast.disconnect(note)
	assert_array(struck).is_equal(["punch", "punch", "swipe", "punch"])
	assert_int(slot.step).is_equal(1)
	slot._combo_left = 0.01
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_int(slot.step).is_equal(0)


func test_the_shockwave_outlasts_the_next_strike() -> void:
	var runner: GdUnitSceneRunner = _room()
	var player: Player = runner.find_child("Player")
	var dummy: Enemy = runner.find_child("Dummy1")
	Progress.unlocked_combos = ["shockwave"]
	await runner.simulate_frames(2)
	player.face = 1
	dummy.position = player.position + Vector2(-180, 0)  # behind, where only the ring gets
	player.beast.step = 2
	player.beast.strike()
	player.beast.strike()
	await runner.simulate_frames(30, 16)
	assert_float(dummy.hp).is_equal_approx(30.0 - 12.0 * Combat.damage_scale(), 0.001)


func test_a_press_during_hitstop_or_cooldown_still_strikes() -> void:
	var runner: GdUnitSceneRunner = _room()
	var slot: BeastSlot = (runner.find_child("Player") as Player).beast
	await runner.simulate_frames(2)
	slot.strike()
	slot._cool = 0.05
	Combat.current.stop = 0.05
	Input.action_press("beast")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release("beast")
	assert_int(slot.step).is_equal(1)
	for i: int in 20:
		await get_tree().physics_frame
	assert_int(slot.step).is_equal(0)  # (two punches: round to the first again)


func test_learning_a_combo_is_saved_and_a_new_run_keeps_it() -> void:
	var runner: GdUnitSceneRunner = _room()
	await runner.simulate_frames(2)
	var find: ComboFind = ComboFind.new()
	find.combo = load("res://content/combos/swipe.tres")
	runner.scene().add_child(find)
	find.use()
	find.use()
	assert_array(Progress.unlocked_combos).is_equal(["swipe"])
	Run.end()
	Progress.unlocked_combos = []
	Progress.load_file()
	assert_array(Progress.unlocked_combos).is_equal(["swipe"])
	var again: ComboFind = ComboFind.new()
	again.combo = find.combo
	runner.scene().add_child(again)
	assert_bool(again.is_queued_for_deletion()).is_true()


func test_every_combo_can_be_found_in_the_world() -> void:
	var text: String = ""
	for id: StringName in Areas.world.order:
		text += FileAccess.get_file_as_string("res://areas/%s.tscn" % String(id).replace("-", "_"))
	for m: BeastDef in (load(PUNCH) as BeastDef).chain:
		assert_str(text).contains('combo = ExtResource("combo_%s")' % m.id())
