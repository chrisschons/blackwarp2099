extends GdUnitTestSuite
## Dungeon runs (plans/dungeons.md): how each dungeon gets harder, what the guardian
## offers, and how a run is kept and forgotten. Saves go to a file of their own, not yours.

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
	DungeonRun.leave()
	DungeonRun.number = 0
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


func test_each_dungeon_is_harder() -> void:
	var def: DungeonDef = DungeonDef.new()
	assert_float(def.health_at(1)).is_equal(1.0)
	assert_float(def.health_at(3)).is_equal_approx(1.3, 0.001)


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


func test_a_copy_of_a_summon_you_hold_is_among_the_offers() -> void:
	var held: Array[WeaponDef] = [_w("shards"), _w("quake")]
	var pool: Array[WeaponDef] = [_w("bomb"), _w("spread"), _w("missiles"), _w("helix")]
	for s: int in 20:
		var out: Array[WeaponDef] = DungeonDef.with_a_copy(DungeonDef.draw_offers(pool, 3, _rng(s)), held, _rng(s))
		assert_int(out.size()).is_equal(3)
		assert_int(out.filter(func(w: WeaponDef) -> bool: return held.has(w)).size()).is_equal(1)
	var none: Array[WeaponDef] = []
	assert_array(DungeonDef.with_a_copy(pool, none, _rng(1))).is_equal(pool)
	assert_array(DungeonDef.with_a_copy(held, held, _rng(1))).is_equal(held)  # already there


func _room_of(kind: DungeonRoomDef.Kind) -> int:
	for i: int in DungeonRun.layout.rooms.size():
		if DungeonRun.layout.rooms[i].def.kind == kind:
			return i
	return -1


func test_the_arena_gives_summons_once_from_dungeon_two() -> void:
	Run.begin([_w("crystals")] as Array[WeaponDef], [_w("shards")] as Array[WeaponDef])
	DungeonRun._set_dungeon(1)
	DungeonRun.room = _room_of(DungeonRoomDef.Kind.ARENA)
	assert_array(DungeonRun.room_offers()).is_empty()
	DungeonRun._set_dungeon(2)
	DungeonRun.room = _room_of(DungeonRoomDef.Kind.LONG)
	assert_array(DungeonRun.room_offers()).is_empty()
	DungeonRun.room = _room_of(DungeonRoomDef.Kind.ARENA)
	var out: Array[WeaponDef] = DungeonRun.room_offers()
	assert_int(out.size()).is_equal(DungeonRun.def.offers)
	assert_bool(out.all(func(w: WeaponDef) -> bool: return w.slot == WeaponDef.Slot.SPECIAL)).is_true()
	assert_bool(out.has(_w("shards"))).is_true()
	DungeonRun.found[DungeonRun.room] = []  # taken: beating it again gives nothing
	assert_array(DungeonRun.room_offers()).is_empty()


func test_always_taking_a_summon_reaches_every_charge_by_dungeon_five() -> void:
	Run.begin([_w("crystals")] as Array[WeaponDef], [_w("shards")] as Array[WeaponDef])
	for n: int in range(1, 6):
		DungeonRun._set_dungeon(n)
		DungeonRun.room = _room_of(DungeonRoomDef.Kind.ARENA)
		for offers: Array[WeaponDef] in [DungeonRun.room_offers(), DungeonRun.guardian_offers()]:
			for w: WeaponDef in offers:
				if w.slot == WeaponDef.Slot.SPECIAL and Run.take(w) != Run.Took.FULL:
					break
	assert_int(Run.summon_level()).is_greater_equal(9)


func test_quitting_comes_back_to_the_start_of_the_dungeon_with_the_loadout() -> void:
	Run.begin([_w("crystals")] as Array[WeaponDef], [_w("shards")] as Array[WeaponDef])
	Run.take(_w("bomb"))
	Run.take(_w("bomb"))
	DungeonRun.checkpoint(4, 77)
	Progress.dungeon = JSON.parse_string(JSON.stringify(Progress.dungeon))  # as the save file has it
	Run.end()
	assert_bool(DungeonRun.resume()).is_true()
	assert_int(DungeonRun.number).is_equal(4)
	assert_int(DungeonRun.room).is_equal(0)
	assert_int(DungeonRun.layout.run_seed).is_equal(77)
	assert_int(Run.copies(_w("bomb"))).is_equal(2)
	assert_int(Run.summon_level()).is_equal(3)


func test_dying_forgets_the_run() -> void:
	Run.begin([_w("crystals")] as Array[WeaponDef], [_w("shards")] as Array[WeaponDef])
	DungeonRun.checkpoint(2, -1)
	assert_bool(DungeonRun.resume()).is_true()
	DungeonRun._on_died()
	assert_bool(Progress.dungeon.is_empty()).is_true()
	assert_bool(DungeonRun.resume()).is_false()


func test_enemy_health_grows_only_during_a_run() -> void:
	DungeonRun.number = 3
	assert_float(DungeonRun.enemy_health()).is_equal(1.0)
	DungeonRun._set_dungeon(3)
	assert_float(DungeonRun.enemy_health()).is_equal_approx(DungeonRun.def.health_at(3), 0.001)


func test_the_next_dungeon_starts_unexplored_with_what_you_carry() -> void:
	Run.begin([_w("crystals")] as Array[WeaponDef], [_w("shards")] as Array[WeaponDef])
	DungeonRun._set_dungeon(1)
	DungeonRun.room = 3
	DungeonRun.set_down()
	DungeonRun.set_opened()
	Run.take(_w("bomb"))
	DungeonRun._set_dungeon(2)
	assert_bool(DungeonRun.is_down() or DungeonRun.opened()).is_false()
	assert_int(Run.summon_level()).is_equal(2)


func test_a_beaten_rooms_passages_stay_open_when_it_fills_up_again() -> void:
	DungeonRun._set_dungeon(1)
	DungeonRun.room = 2
	assert_bool(DungeonRun.opened()).is_false()
	DungeonRun.set_down()
	DungeonRun.set_opened()
	DungeonRun._left = { 2: 0.0 }
	DungeonRun.time = DungeonRun.def.reset_after + 1.0
	DungeonRun.refill()
	assert_bool(DungeonRun.is_down()).is_false()
	assert_bool(DungeonRun.opened()).is_true()
	DungeonRun.time = 0.0
