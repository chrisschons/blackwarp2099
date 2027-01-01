extends GdUnitTestSuite
## The title screen (ui/title_screen.gd): what it offers with and without a saved dungeon run, and
## that getting there keeps the run. Saves go to a file of their own, not yours.

const SAVE: String = "user://test_title_progress.json"

var _was: Dictionary
var _path: String


func before_test() -> void:
	_was = Progress.dungeon
	_path = Progress.path
	Progress.path = SAVE
	Progress.dungeon = {}


func after_test() -> void:
	DungeonRun.leave()
	DungeonRun.number = 0
	Run.end()
	Progress.dungeon = _was
	Progress.path = _path
	DirAccess.remove_absolute(SAVE)


func _save_run(number: int) -> void:
	Run.begin([load("res://content/weapons/crystals.tres")] as Array[WeaponDef],
		[load("res://content/weapons/shards.tres")] as Array[WeaponDef])
	DungeonRun.checkpoint(number, 77)


func _title() -> TitleScreen:
	var t: TitleScreen = (load(TitleScreen.SCENE) as PackedScene).instantiate()
	add_child(t)
	return auto_free(t)


func test_continue_shows_only_with_a_saved_run() -> void:
	var t: TitleScreen = _title()
	assert_bool(t._continue.is_visible_in_tree()).is_false()
	assert_bool(t._explore.has_focus()).is_true()
	_save_run(3)
	t._refresh()
	assert_bool(t._continue.is_visible_in_tree()).is_true()
	assert_bool(t._continue.has_focus()).is_true()
	assert_str(t._notes[t._continue].text).contains("3")


func test_getting_here_keeps_the_run_being_played() -> void:
	_save_run(2)
	assert_bool(DungeonRun.resume()).is_true()
	_title()
	assert_bool(DungeonRun.active()).is_false()
	assert_bool(Run.active).is_false()
	assert_int(DungeonRun.saved()).is_equal(2)
	assert_bool(DungeonRun.resume()).is_true()
	assert_int(DungeonRun.layout.run_seed).is_equal(77)


func test_a_new_run_asks_before_replacing_the_saved_one() -> void:
	_save_run(2)
	var t: TitleScreen = _title()
	t._dungeon.grab_focus()
	t._dungeon.pressed.emit()
	assert_bool(t._armed).is_true()
	assert_int(DungeonRun.saved()).is_equal(2)
	t._explore.grab_focus()  # moving away takes it back
	assert_bool(t._armed).is_false()
	assert_str(t._dungeon.text).is_equal("Dungeon Run")


func test_a_saved_run_that_cant_be_opened_is_dropped() -> void:
	Progress.dungeon = { "number": 4, "kit": { "primaries": [["res://gone.tres", 1]] }, "seed": 1 }
	var t: TitleScreen = _title()
	t._on_continue()
	assert_int(DungeonRun.saved()).is_equal(0)
	assert_bool(t._continue.is_visible_in_tree()).is_false()


func test_the_tutorial_is_offered_and_keeps_the_saved_run() -> void:
	_save_run(2)
	var t: TitleScreen = _title()
	assert_bool(t._tutorial.is_visible_in_tree()).is_true()
	assert_bool(t._tutorial.pressed.is_connected(Tutorial.begin)).is_true()
	assert_int(DungeonRun.saved()).is_equal(2)


func test_the_scenes_to_try_are_on_the_right_and_exist() -> void:
	var t: TitleScreen = _title()
	var names: Array = t._test_menu.get_children().map(func(b: Button) -> String: return b.text)
	assert_array(names).is_equal(["Enemy Rush", "Midboss Rush", "Boss Rush", "Biomes 1", "Biomes 2", "Biomes 3", "Biomes 4", "Biomes 5", "Dungeon Biomes", "Dungeon Hearts"])
	for path: String in TitleScreen.TESTS.values():
		assert_bool(ResourceLoader.exists(path)).override_failure_message(path).is_true()
	await get_tree().process_frame  # (the lists find their places)
	await get_tree().process_frame
	t._explore.grab_focus()
	var right: Control = t._explore.find_valid_focus_neighbor(SIDE_RIGHT)
	assert_object(right.get_parent()).is_same(t._test_menu)
	assert_bool(t._menu.is_ancestor_of(right.find_valid_focus_neighbor(SIDE_LEFT))).is_true()


func test_the_pause_screen_has_the_same_list() -> void:
	assert_array(Pause._links.map(func(b: Button) -> String: return b.text)).is_equal(TitleScreen.TESTS.keys())


func test_leaving_a_run_from_the_pause_screen_keeps_it_saved_and_otherwise_you_keep_your_weapons() -> void:
	_save_run(2)
	assert_bool(DungeonRun.resume()).is_true()
	Pause._put_run_aside()
	assert_bool(DungeonRun.active()).is_false()
	assert_bool(Run.active).is_false()
	assert_int(DungeonRun.saved()).is_equal(2)
	Run.begin([load("res://content/weapons/crystals.tres")] as Array[WeaponDef], [] as Array[WeaponDef])
	Pause._put_run_aside()
	assert_int(Run.primaries.size()).is_equal(1)
