extends GdUnitTestSuite
## Slots and stacks in Run (plans/dungeons.md): copies share a slot, a 4th kind needs a swap,
## a swap loses the whole stack, and the loadout survives a save.

const W: String = "res://content/weapons/%s.tres"


func before_test() -> void:
	Run.begin([_w("crystals")] as Array[WeaponDef], [_w("shards")] as Array[WeaponDef])


func after_test() -> void:
	Run.end()


func _w(id: String) -> WeaponDef:
	return load(W % id)


func test_copies_stack_in_one_slot_and_add_up_to_the_summon_level() -> void:
	Run.take(_w("bomb"))
	assert_int(Run.take(_w("bomb"))).is_equal(Run.Took.STACKED)
	Run.take(_w("drill_launcher"))
	assert_int(Run.specials.size()).is_equal(3)
	assert_int(Run.copies(_w("bomb"))).is_equal(2)
	assert_int(Run.summon_level()).is_equal(4)
	assert_int(Run.copies(_w("quake"))).is_equal(0)


func test_a_fourth_kind_is_refused_until_one_goes_but_a_copy_still_stacks() -> void:
	Run.take(_w("bomb"), 2)
	Run.take(_w("quake"))
	assert_int(Run.take(_w("tentacles"))).is_equal(Run.Took.FULL)
	assert_int(Run.specials.size()).is_equal(3)
	assert_int(Run.take(_w("quake"))).is_equal(Run.Took.STACKED)
	assert_int(Run.take(_w("spread"))).is_equal(Run.Took.ADDED)  # primaries have their own slots


func test_a_swap_loses_the_whole_stack_and_the_new_one_is_the_newest() -> void:
	Run.take(_w("bomb"), 2)
	Run.take(_w("quake"))
	assert_int(Run.replace(_w("bomb"), _w("tentacles"))).is_equal(2)
	assert_int(Run.copies(_w("bomb"))).is_equal(0)
	assert_array(Run.specials).is_equal([_w("shards"), _w("quake"), _w("tentacles")])


func test_a_swap_that_makes_no_sense_changes_nothing() -> void:
	Run.take(_w("bomb"))
	assert_int(Run.replace(_w("quake"), _w("tentacles"))).is_equal(0)  # not carried
	assert_int(Run.replace(_w("bomb"), _w("spread"))).is_equal(0)  # the other kind of slot
	assert_int(Run.replace(_w("bomb"), _w("shards"))).is_equal(0)  # already carried
	assert_array(Run.specials).is_equal([_w("shards"), _w("bomb")])


func test_a_stacked_primary_fires_faster_and_a_stacked_special_cools_down_as_before() -> void:
	var c: WeaponDef = _w("crystals")
	var one: float = Combat.cooldown_of(c)
	Run.take(c, 2)
	assert_float(Combat.cooldown_of(c)).is_equal_approx(one / (1.0 + 2.0 * Tune.stack_fire_rate), 0.0001)
	var special: float = Combat.cooldown_of(_w("shards"))
	Run.take(_w("shards"))
	assert_float(Combat.cooldown_of(_w("shards"))).is_equal_approx(special, 0.0001)


func test_the_loadout_survives_a_json_save() -> void:
	Run.take(_w("bomb"), 3)
	Run.beast = load("res://content/beasts/punch.tres")
	Run.relics[&"mug"] = 2
	var kept: Dictionary = JSON.parse_string(JSON.stringify(Run.to_save()))
	Run.end()
	Run.from_save(kept)
	assert_array(Run.specials).is_equal([_w("shards"), _w("bomb")])
	assert_int(Run.copies(_w("bomb"))).is_equal(3)
	assert_str(Run.beast.resource_path).is_equal("res://content/beasts/punch.tres")
	assert_int(int(Run.relics[&"mug"])).is_equal(2)
	assert_bool(Run.active).is_true()


func test_a_save_from_before_the_beast_was_named_keeps_it() -> void:
	Run.from_save({ "primaries": [[W % "crystals", 1]], "heavy": "res://content/heavies/swipe.tres" })
	assert_str(Run.beast.resource_path).is_equal("res://content/beasts/swipe.tres")


func test_a_save_naming_a_weapon_that_is_gone_skips_it() -> void:
	Run.from_save({ "primaries": [[W % "crystals", 1]], "specials": [[W % "no_such_thing", 4], [W % "bomb", 1]] })
	assert_array(Run.specials).is_equal([_w("bomb")])
