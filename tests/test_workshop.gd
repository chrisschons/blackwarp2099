extends GdUnitTestSuite
## The Workshop's Library (WS1): every content file shows in its section, the filter, and the
## preview-tab rule for open items.


func test_every_content_file_is_in_the_library() -> void:
	var files: Dictionary = WorkshopLibrary.scan()
	var all: PackedStringArray = []
	for k: StringName in files:
		all.append_array(files[k])
	for dir: String in DirAccess.get_directories_at("res://content"):
		for f: String in DirAccess.get_files_at("res://content".path_join(dir)):
			if f.get_extension() == "tres":
				assert_bool(all.has("res://content/%s/%s" % [dir, f])).override_failure_message(
					"%s/%s isn't in the Library" % [dir, f]).is_true()
	for f: String in DirAccess.get_files_at("res://rigs"):
		if f.get_extension() == "tscn":
			assert_bool(all.has("res://rigs/" + f)).is_true()
	assert_bool(all.has("res://content/enemies/chaser.tres")).is_true()
	assert_bool(all.has("res://content/world.tres")).is_false()  # the World tab's


func test_kind_of_and_label() -> void:
	assert_str(String(WorkshopLibrary.kind_of("res://content/effects/spark-spray.tres"))).is_equal("effects")
	assert_str(String(WorkshopLibrary.kind_of("res://rigs/crawler.tscn"))).is_equal("rigs")
	assert_str(String(WorkshopLibrary.kind_of("res://content/world.tres"))).is_equal("")
	assert_str(WorkshopLibrary.label("res://content/effects/spark-spray.tres")).is_equal("spark-spray")


func test_filter() -> void:
	var p: String = "res://content/effects/halftone-explosion.tres"
	assert_bool(WorkshopLibrary.matches(p, "")).is_true()
	assert_bool(WorkshopLibrary.matches(p, "Halftone")).is_true()
	assert_bool(WorkshopLibrary.matches(p, "explo half")).is_true()
	assert_bool(WorkshopLibrary.matches(p, "halftone_explosion")).is_true()
	assert_bool(WorkshopLibrary.matches(p, "spark")).is_false()


func test_single_click_replaces_the_preview_tab() -> void:
	var tabs: Array[Dictionary] = []
	assert_int(WorkshopLibrary.open(tabs, "a", false)).is_equal(0)
	assert_int(WorkshopLibrary.open(tabs, "b", false)).is_equal(0)
	assert_int(tabs.size()).is_equal(1)
	assert_str(str(tabs[0].path)).is_equal("b")


func test_double_click_or_edit_pins() -> void:
	var tabs: Array[Dictionary] = []
	WorkshopLibrary.open(tabs, "a", true)  # double click
	assert_int(WorkshopLibrary.open(tabs, "b", false)).is_equal(1)  # a new preview tab
	assert_bool(WorkshopLibrary.pin(tabs, "b")).is_true()  # an edit
	assert_int(WorkshopLibrary.open(tabs, "c", false)).is_equal(2)
	assert_int(tabs.size()).is_equal(3)
	assert_int(WorkshopLibrary.open(tabs, "a", false)).is_equal(0)  # already open: just shown
	assert_int(WorkshopLibrary.open(tabs, "c", true)).is_equal(2)
	assert_bool(tabs[2].pinned).is_true()
	assert_bool(WorkshopLibrary.pin(tabs, "z")).is_false()


func test_close() -> void:
	var tabs: Array[Dictionary] = []
	for p: String in ["a", "b", "c"]:
		WorkshopLibrary.open(tabs, p, true)
	assert_int(WorkshopLibrary.close(tabs, 2, 2)).is_equal(1)  # closing the last, active one
	assert_int(WorkshopLibrary.close(tabs, 0, 1)).is_equal(0)  # closing one before the active one
	assert_str(str(tabs[0].path)).is_equal("b")
	assert_int(WorkshopLibrary.close(tabs, 0, 0)).is_equal(-1)


func test_weapons_split_into_primary_and_special_sections() -> void:
	var files: Dictionary = { &"weapons": PackedStringArray(["a/spread.tres", "a/bomb.tres"]), &"rigs": PackedStringArray(["r/x.tscn"]) }
	var out: Array[Dictionary] = WorkshopLibrary.sections(files, func(p: String) -> bool: return p.contains("bomb"))
	assert_str(out[0].id).is_equal("weapons_primary")
	assert_array(Array(out[0].paths)).contains_exactly(["a/spread.tres"])
	assert_str(out[1].id).is_equal("weapons_special")
	assert_array(Array(out[1].paths)).contains_exactly(["a/bomb.tres"])
	assert_int(out.size()).is_equal(WorkshopLibrary.KINDS.size() + 1)
	assert_bool(WorkshopLibrary.is_special("res://content/weapons/bomb.tres")).is_true()
	assert_bool(WorkshopLibrary.is_special("res://content/weapons/spread.tres")).is_false()
