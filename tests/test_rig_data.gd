extends GdUnitTestSuite
## Typed rig data (WS5): every rig, at rest, after half a second of motion, and partway through
## and after blending into each pose, puts its parts, chains and sockets exactly where it did with
## the old Dictionary data (tests/data/rig_baseline.json, recorded before the change).

const SNAP: Script = preload("res://tests/rig_snapshot.gd")
const EPS: float = 0.001


func test_rigs_match_the_baseline() -> void:
	var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/data/rig_baseline.json"))
	var root: Node2D = auto_free(Node2D.new())
	get_tree().root.add_child(root)
	for id: String in base:
		var want: Dictionary = base[id]
		var got: Dictionary = SNAP.take(root, id, want.poses)
		for frame: String in want.snap:
			_same("%s %s" % [id, frame], want.snap[frame], got.get(frame, {}))
	root.get_parent().remove_child(root)


func _same(where: String, a: Variant, b: Variant) -> void:
	if a is Dictionary:
		assert_bool(b is Dictionary and (b as Dictionary).size() == (a as Dictionary).size()) \
			.override_failure_message("%s: keys %s vs %s" % [where, (a as Dictionary).keys(), (b as Dictionary).keys() if b is Dictionary else b]).is_true()
		for k: Variant in a:
			_same("%s.%s" % [where, k], a[k], (b as Dictionary).get(k) if b is Dictionary else null)
	elif a is Array:
		for i: int in (a as Array).size():
			_same("%s[%d]" % [where, i], a[i], (b as Array)[i] if b is Array and i < (b as Array).size() else null)
	elif a is float or a is int:
		var bf: float = float(b) if (b is float or b is int) else NAN
		assert_bool(absf(float(a) - bf) <= EPS).override_failure_message("%s: %s vs %s" % [where, a, b]).is_true()
	else:
		assert_that(b).override_failure_message("%s: %s vs %s" % [where, a, b]).is_equal(a)


func test_poses_motions_aims_sets_are_typed() -> void:
	var rig: Rig = auto_free((load("res://rigs/chain_test.tscn") as PackedScene).instantiate())
	assert_int(rig.poses.size()).is_equal(2)
	var alert: RigPose = rig.poses[0]
	assert_str(String(alert.name)).is_equal("alert")
	assert_float(alert.time).is_equal(0.25)
	var head: RigPartPose = alert.of(&"head")
	assert_bool(head.set_rot and head.set_y and not head.set_x).is_true()
	assert_float(head.y).is_equal(-26.0)
	assert_int(rig.sets.size()).is_equal(1)
	assert_str(String(rig.sets[0].default)).is_equal("point")
	assert_int(rig.aims[0].target).is_equal(RigAim.Target.PLAYER)
	assert_that(rig.aims[0].limits).is_equal(Vector2(-0.6, 0.6))
	assert_int(rig.motions[1].type).is_equal(RigMotion.Type.NOISE)
