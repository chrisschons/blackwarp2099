extends GdUnitTestSuite
## The Workshop's stage (addons/workshop/stage.gd): pieces of every kind, sizes, duplicate, delete,
## what the tears' halos cut, and that it all comes back from the bench settings.

const STAGE: Script = preload("res://addons/workshop/stage.gd")


func _stage(bench: Dictionary, primary: String = "tear") -> Control:
	var s: Control = STAGE.new()
	s.set(&"primary", primary)
	s.set(&"bench", bench)
	s.set(&"prefix", "t_")
	s.size = Vector2(800, 600)
	add_child(s)
	return auto_free(s)


func test_starts_with_one_of_its_own_kind() -> void:
	var s: Control = _stage({}, "waterfall")
	assert_int((s.call(&"pieces_of", "waterfall") as Array).size()).is_equal(1)
	assert_int((s.call(&"pieces_of", "tear") as Array).size()).is_equal(0)


func test_adds_every_kind_and_tears_cut_falls_and_water() -> void:
	var s: Control = _stage({})
	for k: String in ["oil", "waterfall", "water", "tear"]:
		s.call(&"add_new", k)
	var tears: Array = s.call(&"pieces_of", "tear")
	assert_int(tears.size()).is_equal(2)
	assert_object(s.call(&"pieces_of", "water")[0]).is_instanceof(Water)
	for t: Tear in tears:
		assert_int(t.cut_pieces.size()).is_equal(3)  # oil, waterfall, water


func test_sizes_by_kind() -> void:
	var s: Control = _stage({})
	s.call(&"add_new", "water")
	var w: Water = s.call(&"pieces_of", "water")[0]
	s.call(&"_set_piece_size", w, Vector2(500, 120))
	assert_float(w.left).is_equal_approx(-250.0, 0.01)  # centred across
	assert_float(w.right).is_equal_approx(250.0, 0.01)
	assert_float(w.depth).is_equal_approx(120.0, 0.01)
	var t: Tear = s.call(&"pieces_of", "tear")[0]
	s.call(&"_resize", t, Vector2(300, 300), Vector2i(1, -1), Vector2(10, 10))
	assert_vector(t.size).is_equal_approx(Vector2(320, 280), Vector2(0.01, 0.01))  # both sides move
	s.call(&"add_new", "oil")
	var f: Waterfall = s.call(&"pieces_of", "oil")[0]
	s.call(&"_resize", f, Vector2(60, 400), Vector2i(0, 1), Vector2(0, 10))
	assert_float(f.length).is_equal_approx(410.0, 0.01)  # hangs from its lip: only the bottom moves


func test_duplicate_delete_and_reload() -> void:
	var bench: Dictionary = {}
	var s: Control = _stage(bench)
	var t: Tear = s.call(&"pieces_of", "tear")[0]
	s.call(&"_select", t)
	s.call(&"duplicate_selected")
	assert_int((s.call(&"pieces_of", "tear") as Array).size()).is_equal(2)
	s.call(&"add_new", "water")
	s.call(&"delete_selected")  # the new water was selected
	assert_int((s.call(&"pieces_of", "water") as Array).size()).is_equal(0)
	var again: Control = _stage(bench)
	assert_int((again.call(&"pieces_of", "tear") as Array).size()).is_equal(2)
	assert_int((bench["t_pieces"] as Array).size()).is_equal(2)
