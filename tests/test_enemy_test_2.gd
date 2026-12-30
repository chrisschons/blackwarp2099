extends GdUnitTestSuite
## The second enemy test scene (tools/enemy_test_2) and what its enemies share: every kind arrives, dies and brings
## the next; waves have quiet parts; the block of ice, the grabs, the pieces, and the bosses' say over the camera.

const SCENE: String = "res://tools/enemy_test_2/enemy_test_2.tscn"


func after_test() -> void:
	EnemyTest2._was_at = 0
	Run.end()


func _open(id: String = "") -> EnemyTest2:
	var t: EnemyTest2 = auto_free((load(SCENE) as PackedScene).instantiate())
	add_child(t)
	if id != "":
		t.go(t.kinds.find_custom(func(f: DungeonFoe) -> bool: return f.enemy.resource_path.get_file().get_basename() == id))
	return t


## Its one enemy, set up, with its first step behind it.
func _boss(t: EnemyTest2) -> Enemy:
	var e: Enemy = t.alive()[0]
	for i: int in 130:
		await get_tree().physics_frame
	return e


func test_has_every_kind_in_the_folder_once_and_more_than_the_first() -> void:
	var t: EnemyTest2 = _open()
	var ids: Array = t.kinds.map(func(f: DungeonFoe) -> String: return f.enemy.resource_path.get_file())
	for file: String in ResourceLoader.list_directory(EnemyTest2.BATCH):
		assert_int(ids.count(file)).override_failure_message(file).is_equal(1)
	assert_int(ids.size()).is_greater_equal(EnemyTest.all_kinds().size())
	assert_int(t.kinds.filter(EnemyTest.mid_size).size()).is_equal(10)
	assert_int(t.kinds.filter(func(f: DungeonFoe) -> bool: return f.enemy.boss_bar).size()).is_equal(10)


func test_every_batch_arrives_dies_and_brings_the_next() -> void:
	var t: EnemyTest2 = _open()
	for i: int in t.kinds.size():
		var what: String = t.title(i)
		assert_int(t.at).override_failure_message(what).is_equal(i)
		assert_int(t.alive().size()).override_failure_message(what).is_equal(t.batch_size(t.kinds[i]) + t.friends(t.kinds[i]).size())
		for e: Enemy in t.alive():
			assert_bool(Rect2(Vector2.ZERO, t._area.size).has_point(e.position)).override_failure_message(what).is_true()
			assert_bool(t._area.solids.has_point(e.position)).override_failure_message("%s is in the terrain" % what).is_false()
		for tries: int in 20:
			for e: Enemy in t.alive():
				e.die()
			await get_tree().process_frame
		assert_int(t.alive().size()).override_failure_message(what).is_equal(0)
		t._physics_process(EnemyTest.REST)
	assert_int(t.at).is_equal(0)


func test_g_goes_through_the_bosses() -> void:
	var t: EnemyTest2 = _open()
	var met: Dictionary = {}
	for i: int in 10:
		t.go(t.newest_after(t.at))
		assert_bool(t.kinds[t.at].enemy.boss_bar).is_true()
		met[t.at] = true
	assert_int(met.size()).is_equal(10)


func test_a_wave_has_quiet_parts() -> void:
	var w: SonicWave = auto_free(SonicWave.new())
	w.holes = PackedFloat32Array([0.0, PI])
	w.hole = 0.6
	assert_bool(w.quiet(0.25)).is_true()
	assert_bool(w.quiet(-PI + 0.2)).is_true()
	assert_bool(w.quiet(0.35)).is_false()


func test_the_breath_is_a_cone() -> void:
	assert_bool(WinterBrain.in_cone(Vector2(500, 100), Vector2.RIGHT, 0.4, 900.0)).is_true()
	assert_bool(WinterBrain.in_cone(Vector2(500, 400), Vector2.RIGHT, 0.4, 900.0)).is_false()
	assert_bool(WinterBrain.in_cone(Vector2(950, 0), Vector2.RIGHT, 0.4, 900.0)).is_false()


func test_a_block_of_ice_holds_you_till_you_mash() -> void:
	var t: EnemyTest2 = _open("cryo")
	var p: Player = Combat.current.player
	assert_bool(HeldLook.grab(t.alive()[0], HeldLook.Kind.ICE, 3, 4.0)).is_true()
	assert_bool(p.grip.held()).is_true()
	for i: int in 3:
		p.grip.struggle()
	assert_bool(p.grip.held()).is_false()


func test_the_gunship_carries_a_squad_and_its_guns_come_off() -> void:
	var t: EnemyTest2 = _open("gunship")
	var e: Enemy = await _boss(t)
	assert_int(t.alive().size()).is_equal(8)  # it, five troopers, two captains
	assert_int(GunshipBrain.guns_left(e).size()).is_equal(6)
	(e.state.guns[0].piece as EnemyPart).die()
	assert_int(GunshipBrain.guns_left(e).size()).is_equal(5)


func test_the_dreadnought_pulls_the_view_out_and_opens_when_half_is_gone() -> void:
	var t: EnemyTest2 = _open("dreadnought")
	var e: Enemy = await _boss(t)
	assert_float((e.state.zoom as BossZoom).view).is_greater(1080.0)
	var src: HitSource = HitSource.new()
	assert_float(e.def.brain.guard(e, 10.0, Vector2.RIGHT, src, false)).is_less(2.0)
	for f: Dictionary in (e.state.fit as Array).slice(0, 7):
		(f.piece as EnemyPart).die()
	assert_bool(DreadnoughtBrain.bare(e)).is_true()
	assert_float(e.def.brain.guard(e, 10.0, Vector2.RIGHT, src, false)).is_equal(10.0)


func test_the_stone_face_opens_zooms_in_and_takes_punches() -> void:
	var t: EnemyTest2 = _open("geode")
	var e: Enemy = await _boss(t)
	var full: float = e.hp
	Combat.current.damage_enemy(e, 50.0, Vector2.RIGHT, 0.0)
	assert_float(e.hp).is_equal(full)  # (only the shell feels it)
	assert_float(e.state.shell).is_less(1.0)
	e.state.shell = 0.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_str(String(e.state.mode)).is_equal("open")
	assert_float((e.state.zoom as BossZoom).view).is_less(700.0)
	var punch: HitSource = HitSource.new()
	punch.breaks_shields = true
	for i: int in (e.def.brain as GeodeBrain).punches:
		e.state.last = -1.0
		e.def.brain.guard(e, 1.0, Vector2.RIGHT, punch, false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_float(e.hp).is_less(full * 0.7)
	assert_float(e.hp).is_greater(0.0)
	assert_str(String(e.state.mode)).is_not_equal("open")
