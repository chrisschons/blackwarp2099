extends GdUnitTestSuite
## The enemy test scene (tools/enemy_test): every kind turns up, inside the room, and killing a batch
## brings the next. Your save isn't touched.

const SCENE: String = "res://tools/enemy_test/enemy_test.tscn"


func after_test() -> void:
	EnemyTest._last = 0
	Run.end()


func _open() -> EnemyTest:
	var t: EnemyTest = auto_free((load(SCENE) as PackedScene).instantiate())
	add_child(t)
	return t


func test_has_every_kind_once() -> void:
	var files: Array = EnemyTest.all_kinds().map(func(f: DungeonFoe) -> String: return f.enemy.resource_path.get_file().get_basename())
	for f: DungeonFoe in DungeonDef.main().foes:
		assert_int(files.count(f.enemy.resource_path.get_file().get_basename())).is_equal(1)
	for id: String in ["weaver", "toller", "kiln", "discus", "clasper", "torcher", "conductor", "anvil", "gulper", "scribe", "cannoneer", "gunner", "dungeon-eye-a", "bone-dragon", "warp-wyrm", "warp-wyrmling", "maw", "idol-six", "warded-eye", "idol", "moth-queen", "watcher", "drifter"]:
		assert_int(files.count(id)).override_failure_message(id).is_equal(1)
	for id: String in ["dummy", "bigdummy", "splitter-small", "wyrmling", "taken-drifter", "eye_boss", "dungeon-eye-b"]:
		assert_int(files.count(id)).override_failure_message(id).is_equal(0)


func test_every_batch_arrives_dies_and_brings_the_next() -> void:
	var was: Dictionary = Progress.to_dict().duplicate(true)
	var t: EnemyTest = _open()
	var combat: Combat = Combat.current
	for i: int in t.kinds.size():
		var what: String = t.title(i)
		assert_int(t.at).override_failure_message(what).is_equal(i)
		assert_int(t.alive().size()).override_failure_message(what).is_equal(t.batch_size(t.kinds[i]) + EnemyTest.company(t.kinds[i]).size())
		for e: Enemy in t.alive():
			assert_bool(Rect2(Vector2.ZERO, t._area.size).has_point(e.position)).override_failure_message(what).is_true()
			assert_bool(t._area.solids.has_point(e.position)).override_failure_message("%s is in the terrain" % what).is_false()
			assert_float(e.position.distance_to(combat.player.position)).override_failure_message(what).is_greater(150.0)
		for tries: int in 20:  # (pieces come out of some)
			for e: Enemy in t.alive():
				e.die()
			await get_tree().process_frame
		assert_int(t.alive().size()).override_failure_message(what).is_equal(0)
		t._physics_process(EnemyTest.REST)
	assert_int(t.at).is_equal(0)  # round again
	var now: Dictionary = Progress.to_dict()
	for key: String in ["hour", "day", "weather"]:  # (the world's clock runs on anywhere)
		was.erase(key)
		now.erase(key)
	assert_dict(now).is_equal(was)


func test_a_warden_has_someone_to_shield() -> void:
	var t: EnemyTest = _open()
	t.go(t.kinds.find_custom(func(f: DungeonFoe) -> bool: return f.enemy.brain is WardenBrain))
	for i: int in 240:  # (they arrive, and it finds them)
		await get_tree().physics_frame
		if t.alive().any(func(e: Enemy) -> bool: return e.ward > 0.0):
			return
	fail("it shields nobody")


func test_effects_go_on_when_one_wearing_an_effect_is_freed() -> void:
	var t: EnemyTest = _open()
	var worn: Node2D = Node2D.new()
	t.add_child(worn)
	var inst: Dictionary = Combat.current.fx.play(EffectDef.find(&"taken"), { "host": worn })
	worn.free()
	Combat.current.fx.step(0.01)
	assert_bool(inst.stopped).is_true()
	assert_bool(inst.host == null).is_true()


func test_you_start_in_the_open() -> void:
	var t: EnemyTest = _open()
	assert_vector(Combat.current.player.position).is_equal_approx(t._area.size * EnemyTest.START, Vector2.ONE)


func test_you_cant_die_and_only_here() -> void:
	var was: bool = Tune.god
	var t: EnemyTest = _open()
	var p: Player = Combat.current.player
	Combat.current.hurt_player(Vector2.UP, 999.0)
	assert_int(p.hp).is_equal(p.max_hp)
	assert_bool(p.dead).is_false()
	remove_child(t)
	assert_bool(Tune.god).is_equal(was)


func test_the_mid_size_ones_come_in_twos_and_h_goes_through_them() -> void:
	var t: EnemyTest = _open()
	var met: Dictionary = {}
	for f: DungeonFoe in t.kinds.filter(EnemyTest.mid_size):
		assert_int(t.batch_size(f)).override_failure_message(f.enemy.name).is_equal(2)
		t.go(t.next_mid_size())
		assert_bool(EnemyTest.mid_size(t.kinds[t.at])).is_true()
		met[t.at] = true
	assert_int(met.size()).is_equal(t.kinds.filter(EnemyTest.mid_size).size())
