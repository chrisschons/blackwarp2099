extends GdUnitTestSuite
## Dungeon runs (plans/dungeon-runs.md): what a dungeon is made of, how it gets harder, what the
## boss offers, and how a run is kept and forgotten. Saves go to a file of their own, not yours.

const SAVE: String = "user://test_dungeon_progress.json"

var _was: Dictionary
var _room: String
var _at: String
var _path: String


func before_test() -> void:
	_was = Progress.dungeon
	_room = Progress.room
	_at = Progress.at
	_path = Progress.path
	Progress.path = SAVE
	Progress.dungeon = {}


func after_test() -> void:
	Dungeon.active = false
	Dungeon.number = 0
	Run.end()
	Progress.dungeon = _was
	Progress.room = _room
	Progress.at = _at
	Progress.path = _path
	DirAccess.remove_absolute(SAVE)


func _rng(s: int) -> RandomNumberGenerator:
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = s
	return r


func _w(id: String) -> WeaponDef:
	return load("res://content/weapons/%s.tres" % id)


func test_a_dungeon_is_different_fight_rooms_then_the_boss() -> void:
	var def: DungeonDef = DungeonDef.main()
	for s: int in 20:
		var rooms: Array[StringName] = def.pick_rooms(_rng(s))
		assert_int(rooms.size()).is_equal(def.fights + 1)
		assert_str(String(rooms.back())).is_equal(String(def.boss_room))
		assert_bool(rooms[0] == rooms[1]).is_false()


func test_more_fights_than_rooms_never_repeat_back_to_back() -> void:
	var def: DungeonDef = DungeonDef.main().duplicate()
	def.fights = 8
	for s: int in 20:
		var rooms: Array[StringName] = def.pick_rooms(_rng(s))
		assert_int(rooms.size()).is_equal(9)
		for i: int in range(1, rooms.size()):
			assert_bool(rooms[i] == rooms[i - 1]).is_false()


func test_one_fight_room_can_fill_a_dungeon() -> void:  # (and doesn't loop forever)
	var def: DungeonDef = DungeonDef.main().duplicate()
	def.fight_rooms = [&"a"] as Array[StringName]
	assert_int(def.pick_rooms(_rng(1)).size()).is_equal(def.fights + 1)


func test_each_dungeon_is_harder_and_bosses_take_turns() -> void:
	var def: DungeonDef = DungeonDef.new()
	assert_float(def.health_at(1)).is_equal(1.0)
	assert_float(def.health_at(3)).is_equal_approx(1.3, 0.001)
	assert_int(def.count_at(12, 1)).is_equal(12)
	assert_int(def.count_at(12, 3)).is_equal(16)
	assert_int(def.count_at(12, 99)).is_equal(def.count_cap)
	assert_int(def.count_at(40, 2)).is_equal(40)  # a room already past the cap keeps its own
	var main: DungeonDef = DungeonDef.main()
	assert_object(main.boss_at(1)).is_not_same(main.boss_at(2))
	assert_object(main.boss_at(1 + main.bosses.size())).is_same(main.boss_at(1))


func test_offers_are_different_and_never_legendary() -> void:
	var pool: Array[WeaponDef] = DungeonDef.pool()
	assert_bool(pool.any(func(w: WeaponDef) -> bool: return w.legendary)).is_false()
	assert_bool(pool.any(func(w: WeaponDef) -> bool: return w.slot == WeaponDef.Slot.PRIMARY)).is_true()
	assert_bool(pool.any(func(w: WeaponDef) -> bool: return w.slot == WeaponDef.Slot.SPECIAL)).is_true()
	for s: int in 30:
		var out: Array[WeaponDef] = DungeonDef.draw_offers(pool, 3, _rng(s))
		assert_int(out.size()).is_equal(3)
		assert_bool(out[0] == out[1] or out[1] == out[2] or out[0] == out[2]).is_false()
	assert_int(DungeonDef.draw_offers(pool.slice(0, 2), 3, _rng(1)).size()).is_equal(2)


func test_offers_stay_inside_the_room() -> void:
	var size: Vector2 = Vector2(2000, 1200)
	for at: Vector2 in [Vector2.ZERO, size, Vector2(1000, 600)]:
		var mid: Vector2 = DungeonRoom.offers_at(at, size, 3)
		var row: float = DungeonRoom.OFFER_GAP
		assert_bool(Rect2(Vector2.ZERO, size).has_point(mid - Vector2(row, 0))).is_true()
		assert_bool(Rect2(Vector2.ZERO, size).has_point(mid + Vector2(row, 0))).is_true()


func test_quitting_comes_back_to_the_start_of_the_dungeon_with_the_loadout() -> void:
	Run.begin([_w("crystals")] as Array[WeaponDef], [_w("shards")] as Array[WeaponDef])
	Run.take(_w("bomb"))
	Run.take(_w("bomb"))
	Dungeon.checkpoint(4)
	Progress.dungeon = JSON.parse_string(JSON.stringify(Progress.dungeon))  # as the save file has it
	Run.end()
	assert_bool(Dungeon.resume()).is_true()
	assert_int(Dungeon.number).is_equal(4)
	assert_int(Dungeon.index).is_equal(0)
	assert_int(Run.copies(_w("bomb"))).is_equal(2)
	assert_int(Run.summon_level()).is_equal(3)


func test_dying_forgets_the_run() -> void:
	Run.begin([_w("crystals")] as Array[WeaponDef], [_w("shards")] as Array[WeaponDef])
	Dungeon.checkpoint(2)
	assert_bool(Dungeon.resume()).is_true()
	Dungeon._on_died()
	assert_bool(Dungeon.active).is_false()
	assert_bool(Dungeon.resume()).is_false()


func test_enemy_health_grows_only_during_a_run() -> void:
	Dungeon.number = 3
	assert_float(Dungeon.enemy_health()).is_equal(1.0)
	Dungeon.active = true
	assert_float(Dungeon.enemy_health()).is_equal_approx(Dungeon.def.health_at(3), 0.001)


func test_every_dungeon_room_has_what_it_needs() -> void:
	var def: DungeonDef = DungeonDef.main()
	for id: StringName in def.fight_rooms + [def.boss_room]:
		assert_bool(Areas.world.has_room(id)).override_failure_message("%s isn't in the world" % id).is_true()
		var a: Node = auto_free((load(WorldDef.scene_path(id)) as PackedScene).instantiate())
		var leads: Array = []
		var rooms: Array[DungeonRoom] = []
		var spawners: Array[WaveSpawner] = []
		for n: Node in a.find_children("*", "", true, false):
			if n is DungeonDoor:
				leads.append(n.leads)
			elif n is DungeonRoom:
				rooms.append(n)
			elif n is WaveSpawner:
				spawners.append(n)
		assert_int(rooms.size()).is_equal(1)
		assert_bool(leads.has(DungeonDoor.Leads.ON)).is_true()
		assert_bool(rooms[0].boss).is_equal(id == def.boss_room)
		if rooms[0].boss:
			assert_bool(leads.has(DungeonDoor.Leads.HOME)).is_true()
		else:
			assert_bool(spawners[0].autostart).is_false()  # DungeonRoom starts it
			assert_bool(spawners[0].wave.endless).is_false()
