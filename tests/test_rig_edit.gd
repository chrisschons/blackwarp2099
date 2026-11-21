extends GdUnitTestSuite
## The rig workspace's maths (WS6): dragged points back into a part's numbers, the Layers order,
## ids, loops, and a new rig's scene.


func test_parent_local_round_trips_like_the_rig() -> void:
	for psx: float in [1.0, -1.0]:
		var pw: Vector2 = Vector2(30, -12)
		var local: Vector2 = Vector2(14, -5)
		var w: Vector2 = RigEdit.from_parent_local(local, pw, 0.7, psx, 1.5)
		var back: Vector2 = RigEdit.to_parent_local(w, pw, 0.7, psx, 1.5)
		assert_float(back.distance_to(local)).is_less(0.0001)


func test_from_parent_local_matches_a_real_rig() -> void:
	var rig: Rig = auto_free((load("res://rigs/test_npc.tscn") as PackedScene).instantiate())
	var root: Node2D = auto_free(Node2D.new())
	get_tree().root.add_child(root)
	root.add_child(rig)
	for p: RigPart in rig._parts:
		var par: RigPart = rig._by_id.get(p.parent_id)
		if par == null:
			continue
		var w: Vector2 = RigEdit.from_parent_local(p.rest, Vector2(par.wx, par.wy), par.wrot, par.wsx, par.wscale)
		assert_float(w.distance_to(Vector2(p.wx, p.wy))).override_failure_message(String(p.part_id)).is_less(0.01)
	root.get_parent().remove_child(root)


func test_local_rot() -> void:
	assert_float(RigEdit.local_rot(1.0, 0.25, 1.0)).is_equal_approx(0.75, 0.0001)
	assert_float(RigEdit.local_rot(1.0, 0.25, -1.0)).is_equal_approx(-0.75, 0.0001)


func test_unique_id() -> void:
	assert_str(String(RigEdit.unique_id([&"body"], "arm"))).is_equal("arm")
	assert_str(String(RigEdit.unique_id([&"arm", &"arm2"], "arm"))).is_equal("arm3")


func test_layer_rows_and_loops() -> void:
	var parts: Array = [{ "id": "arm", "parent": "body" }, { "id": "body", "parent": "" },
		{ "id": "hand", "parent": "arm" }, { "id": "tail", "parent": "body" }, { "id": "lost", "parent": "gone" }]
	var rows: Array[Dictionary] = RigEdit.layer_rows(parts)
	var flat: Array = rows.map(func(r: Dictionary) -> String: return "%s%d" % [r.id, r.depth])
	assert_array(flat).is_equal(["body0", "arm1", "hand2", "tail1", "lost0"])
	assert_bool(RigEdit.is_under(parts, &"hand", &"body")).is_true()
	assert_bool(RigEdit.is_under(parts, &"body", &"hand")).is_false()
	var loop: Array = [{ "id": "a", "parent": "b" }, { "id": "b", "parent": "a" }]
	assert_int(RigEdit.layer_rows(loop).size()).is_equal(2)


func test_new_rig() -> void:
	assert_str(RigEdit.new_rig_path("Tiny Bot")).is_equal("res://rigs/tiny_bot.tscn")
	assert_str(RigEdit.new_rig_path("  ")).is_equal("")
	var scene: PackedScene = PackedScene.new()
	var path: String = "user://test_new_rig.tscn"
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(RigEdit.new_rig_text("Tiny Bot"))
	f.close()
	scene = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	var rig: Rig = auto_free(scene.instantiate())
	assert_str(rig.name).is_equal("TinyBot")
	assert_int(rig.get_child_count()).is_equal(1)
	assert_str(String((rig.get_child(0) as RigPart).part_id)).is_equal("body")
	DirAccess.remove_absolute(path)
