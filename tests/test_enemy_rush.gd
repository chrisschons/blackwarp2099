extends GdUnitTestSuite
## The three rushes (tools/rush): every kind of both enemy tests is in one of them, once, and their batches
## arrive, die and bring the next.

const RUSHES: Array[String] = ["Enemy Rush", "Midboss Rush", "Boss Rush"]


func after_test() -> void:
	EnemyRush._were_at.clear()
	Run.end()


func _open(rush: String) -> EnemyRush:
	var t: EnemyRush = (load(TitleScreen.TESTS[rush]) as PackedScene).instantiate()
	add_child(t)
	return t


func test_every_kind_is_in_one_rush() -> void:
	var ids: Array[String] = []
	var sizes: Array[int] = []
	for i: int in RUSHES.size():
		var t: EnemyRush = _open(RUSHES[i])
		assert_int(t.part).is_equal(i)
		sizes.append(t.kinds.size())
		for f: DungeonFoe in t.kinds:
			ids.append(f.enemy.resource_path)
			assert_bool(f.enemy.boss_bar).override_failure_message(f.enemy.name).is_equal(i == 2)
		await get_tree().process_frame
		t.queue_free()
		await get_tree().process_frame
	print("rush sizes: ", sizes)
	for f: DungeonFoe in EnemyTest.all_kinds():
		assert_int(ids.count(f.enemy.resource_path)).override_failure_message(f.enemy.name).is_equal(1)
	for file: String in ResourceLoader.list_directory(EnemyTest2.BATCH):
		assert_int(ids.count(EnemyTest2.BATCH + file)).override_failure_message(file).is_equal(1)


func test_every_batch_arrives_dies_and_brings_the_next() -> void:
	for rush: String in RUSHES:
		var t: EnemyRush = _open(rush)
		for i: int in t.kinds.size():
			var what: String = t.title(i)
			assert_int(t.at).override_failure_message(what).is_equal(i)
			assert_int(t.alive().size()).override_failure_message(what).is_equal(t.batch_size(t.kinds[i]) + t.friends(t.kinds[i]).size())
			for e: Enemy in t.alive():
				assert_bool(t._area.solids.has_point(e.position)).override_failure_message("%s is in the terrain" % what).is_false()
			for tries: int in 20:  # (pieces come out of some)
				for e: Enemy in t.alive():
					e.die()
				await get_tree().process_frame
			assert_int(t.alive().size()).override_failure_message(what).is_equal(0)
			t._physics_process(EnemyTest.REST)
		assert_int(t.at).is_equal(0)
		await get_tree().process_frame
		t.queue_free()
		await get_tree().process_frame


func test_firing_has_no_drums() -> void:
	var t: EnemyRush = _open("Enemy Rush")
	await get_tree().physics_frame
	var slot: PrimarySlot = Combat.current.player.find_children("*", "PrimarySlot", true, false)[0]
	slot.auto_fire = true
	Sfx._last.clear()
	for i: int in 60:
		await get_tree().physics_frame
	slot.auto_fire = false
	assert_int(slot.shots).is_greater(0)
	assert_str(String(Sfx.weapons.primary_playing())).is_equal("")
	assert_bool(Sfx._last.has(&"mw_tap")).is_false()
	assert_bool(Sfx._last.keys().any(func(id: StringName) -> bool: return String(id).begins_with("fire"))).is_true()
	t.queue_free()
	await get_tree().process_frame
