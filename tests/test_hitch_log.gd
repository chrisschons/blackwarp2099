extends GdUnitTestSuite
## The hitch logger's line and its first-time marks (game/hitch_log.gd).


func after_test() -> void:
	HitchLog.on = false
	HitchLog._seen.clear()
	HitchLog._notes.clear()


func test_line_lists_what_happened() -> void:
	var s: String = HitchLog.line(41.24, "rail", 12.3, 1.2, 312, { "Sprite2D": 200, "Polygon2D": 100, "Node2D": 12 },
		{ &"fx": ["*hit-spark"], &"sfx": ["boost"] }, 2.14, 40)
	assert_str(s).contains("[rail 12.3s] 41.2 ms (physics 1.2)")
	assert_str(s).contains("nodes +312 (Sprite2D 200, Polygon2D 100, Node2D 12)")
	assert_str(s).contains("fx: *hit-spark")
	assert_str(s).contains("sfx: boost")
	assert_str(s).contains("vram +2.1 MB")
	assert_str(s).contains("objects +40")


func test_line_leaves_out_what_did_not_happen() -> void:
	var s: String = HitchLog.line(30.0, "town", 1.0, 0.2, 0, {}, {}, 0.0, 0)
	assert_str(s).not_contains("nodes")
	assert_str(s).not_contains("vram")
	assert_str(s).not_contains("objects")


func test_first_time_is_marked_once() -> void:
	HitchLog.on = true
	HitchLog.note(&"fx", "hit-spark")
	assert_array(HitchLog._notes[&"fx"]).contains_exactly(["*hit-spark"])
	HitchLog._notes.clear()
	HitchLog.note(&"fx", "hit-spark")
	assert_array(HitchLog._notes[&"fx"]).contains_exactly(["hit-spark"])


func test_off_notes_nothing() -> void:
	HitchLog.on = false
	HitchLog.note(&"fx", "hit-spark")
	assert_bool(HitchLog._notes.is_empty()).is_true()
