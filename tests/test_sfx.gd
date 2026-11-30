extends GdUnitTestSuite
## The sound pool (game/sfx.gd): `voices_max` and `gap` limit plays, a full pool takes its oldest
## voice, loops stop when let go, and every SoundDef in content/sounds/ has sounds to play.

const SfxScript: GDScript = preload("res://game/sfx.gd")

var sfx: Node


func before_test() -> void:
	sfx = SfxScript.new()
	sfx.settings_path = "user://test_settings.cfg"
	add_child(sfx)


func after_test() -> void:
	sfx.stop_all()
	sfx.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_settings.cfg"))


## A second of silence, so a voice stays busy while the test looks.
func _stream() -> AudioStreamWAV:
	var s: AudioStreamWAV = AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = 44100
	var d: PackedByteArray = PackedByteArray()
	d.resize(44100 * 2)
	s.data = d
	return s


func _def(id: StringName, voices_max: int, gap: float, positional: bool = false) -> SoundDef:
	var d: SoundDef = SoundDef.new()
	d.streams = [_stream()]
	d.voices_max = voices_max
	d.gap = gap
	d.positional = positional
	sfx._defs[id] = d
	return d


func test_gap_rule() -> void:
	assert_bool(SfxScript.gap_ok(1.0, -INF, 0.1)).is_true()
	assert_bool(SfxScript.gap_ok(1.05, 1.0, 0.1)).is_false()
	assert_bool(SfxScript.gap_ok(1.1, 1.0, 0.1)).is_true()
	assert_bool(SfxScript.gap_ok(1.0, 1.0, 0.0)).is_true()


func test_duck_rule() -> void:
	assert_float(SfxScript.duck_db(1.0, 1.4, 0.4)).is_equal_approx(SfxScript.DUCK_DB, 0.001)  # just started
	assert_float(SfxScript.duck_db(1.2, 1.4, 0.4)).is_equal_approx(SfxScript.DUCK_DB * 0.5, 0.001)
	assert_float(SfxScript.duck_db(1.4, 1.4, 0.4)).is_equal(0.0)


func test_hurt_ducks_the_rest() -> void:
	_def(&"t", 4, 0.0)
	var other: Node = sfx.start(&"t", Vector2.INF, 1.0, 0.0)
	var d: SoundDef = _def(&"ouch", 1, 0.0)
	d.duck = 0.4
	var ouch: Node = sfx.start(&"ouch", Vector2.INF, 1.0, sfx._clock())
	var later: Node = sfx.start(&"t", Vector2.INF, 1.0, sfx._clock())
	assert_float(float(later.get(&"volume_db"))).is_less(-5.0)  # started inside the duck
	assert_float(float(ouch.get(&"volume_db"))).is_equal(0.0)
	assert_object(other).is_not_null()


func test_oldest_rule() -> void:
	var starts: Array[float] = [3.0, 1.0, 2.0]
	assert_int(SfxScript.oldest(starts)).is_equal(1)
	assert_int(SfxScript.oldest([] as Array[float])).is_equal(-1)


func test_voices_max_caps_what_plays_at_once() -> void:
	_def(&"t", 3, 0.0)
	for i: int in 10:
		sfx.start(&"t", Vector2.INF, 1.0, 0.01 * i)
	assert_int(sfx.playing(&"t")).is_equal(3)
	assert_int(sfx.plays).is_equal(10)  # each new one restarts the oldest of the three


func test_gap_drops_plays_too_soon() -> void:
	_def(&"t", 8, 0.1)
	assert_object(sfx.start(&"t", Vector2.INF, 1.0, 0.0)).is_not_null()
	assert_object(sfx.start(&"t", Vector2.INF, 1.0, 0.05)).is_null()
	assert_object(sfx.start(&"t", Vector2.INF, 1.0, 0.1)).is_not_null()
	assert_int(sfx.plays).is_equal(2)


func test_two_thousand_hits_in_a_frame_make_one_sound() -> void:
	_def(&"t", 4, 0.03, true)
	for i: int in 2000:
		sfx.start(&"t", Vector2(i, 0), 1.0, 5.0)
	assert_int(sfx.plays).is_equal(1)


func test_a_full_pool_takes_the_oldest_voice() -> void:
	var first: Node = null
	for i: int in SfxScript.VOICES_FLAT:
		var id: StringName = StringName("s%d" % i)
		_def(id, 4, 0.0)
		var p: Node = sfx.start(id, Vector2.INF, 1.0, 1.0 + i)
		if i == 0:
			first = p
	_def(&"late", 4, 0.0)
	assert_object(sfx.start(&"late", Vector2.INF, 1.0, 100.0)).is_same(first)
	assert_int(sfx.playing(&"s0")).is_equal(0)
	assert_int(sfx.playing(&"late")).is_equal(1)


func test_positional_and_flat_pools_are_apart() -> void:
	_def(&"far", 4, 0.0, true)
	assert_bool(sfx.start(&"far", Vector2(100, 50), 1.0, 0.0) is AudioStreamPlayer2D).is_true()
	assert_bool(sfx.start(&"far", Vector2.INF, 1.0, 1.0) is AudioStreamPlayer).is_true()  # no spot: flat


func test_hold_loops_until_let_go() -> void:
	_def(&"loop", 2, 0.0)
	sfx.hold("k", &"loop", true)
	sfx.hold("k", &"loop", true)
	assert_int(sfx.playing(&"loop")).is_equal(1)
	sfx.hold("k", &"loop", false)
	assert_int(sfx.playing(&"loop")).is_equal(0)


func test_events_play_their_sound() -> void:
	var before: int = sfx.plays
	Events.player_hurt.emit()
	assert_int(sfx.plays).is_equal(before + 1)


func test_volume_is_saved() -> void:
	sfx.set_volume(&"SFX", 0.25)
	sfx.set_muted(true)
	var other: Node = SfxScript.new()
	other.settings_path = sfx.settings_path
	other.load_settings()
	assert_float(float(other.volumes[&"SFX"])).is_equal_approx(0.25, 0.001)
	assert_bool(other.muted).is_true()
	other.free()
	sfx.set_muted(false)


func test_every_sound_has_streams() -> void:
	var files: PackedStringArray = DirAccess.get_files_at(SoundDef.DIR)
	var n: int = 0
	for f: String in files:
		if not f.ends_with(".tres"):
			continue
		n += 1
		var d: SoundDef = load(SoundDef.DIR + f) as SoundDef
		assert_object(d).override_failure_message("%s isn't a SoundDef" % f).is_not_null()
		assert_bool(d.streams.is_empty()).override_failure_message("%s has no streams" % f).is_false()
		for s: AudioStream in d.streams:
			assert_object(s).override_failure_message("%s has a missing stream" % f).is_not_null()
	assert_int(n).is_greater(30)


func test_every_sound_the_code_names_exists() -> void:
	for id: String in ["hit", "kill", "kill_elite", "release", "release_full", "boost", "relic", "hurt",
			"death", "heavy", "surge_ready", "surge_start", "surge_end", "level_up", "fire", "fire_chainsaw",
			"charge", "block", "reflect", "flip", "enemy_shot", "enemy_tell", "enrage", "tear", "ink",
			"scrap", "ui_open", "ui_close", "ui_select", "talk", "travel"]:
		assert_bool(ResourceLoader.exists(SoundDef.path_of(StringName(id)))) \
			.override_failure_message("no content/sounds/%s.tres" % id).is_true()


func test_each_primary_and_heavy_has_its_own_sound() -> void:
	for f: String in DirAccess.get_files_at("res://content/weapons/"):
		var w: WeaponDef = load("res://content/weapons/" + f) as WeaponDef
		if w == null or w.slot != WeaponDef.Slot.PRIMARY or f == "blades.tres":  # the blades orbit; no shot
			continue
		assert_str(String(sfx.id_for("fire", w, &"fire"))).is_equal("fire_" + f.get_basename())
	for f: String in DirAccess.get_files_at("res://content/heavies/"):
		var h: HeavyDef = load("res://content/heavies/" + f) as HeavyDef
		if h != null:
			var id: String = "heavy_" + h.name.to_snake_case()
			assert_bool(ResourceLoader.exists(SoundDef.path_of(StringName(id)))) \
				.override_failure_message("no %s" % id).is_true()


func _loop_def(swell: bool) -> MusicDef:
	var d: MusicDef = MusicDef.new()
	d.stream = _stream()
	d.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	d.stream.loop_end = 44100
	if swell:
		d.swells = [d.stream.duplicate(), d.stream.duplicate()]
	return d


func test_music_plays_on_its_bus_and_keeps_going_across_rooms() -> void:
	var d: MusicDef = _loop_def(false)
	sfx.music(d)
	assert_object(sfx.music_def()).is_same(d)
	assert_str(String(sfx.get_node("Music").bus)).is_equal("Music")
	var at: float = sfx.get_node("Music").get_playback_position()
	sfx.music(d)  # the next room has the same music: no restart
	assert_bool(sfx.get_node("Music").playing).is_true()
	assert_float(sfx.get_node("Music").get_playback_position()).is_greater_equal(at)
	sfx.stop_all()  # leaving a room doesn't cut the music
	assert_object(sfx.music_def()).is_same(d)


func test_a_room_without_music_plays_the_game_music() -> void:
	sfx.music(null)
	assert_str(sfx.music_def().resource_path).is_equal(MusicDef.DEFAULT)
	assert_int(sfx.music_def().swells.size()).is_equal(3)  # the party breaks


func test_swell_rule() -> void:
	assert_float(MusicDef.swell_k(-1.0, 10.0, 4.0)).is_equal(0.0)
	assert_float(MusicDef.swell_k(2.0, 10.0, 4.0)).is_equal_approx(0.5, 0.001)
	assert_float(MusicDef.swell_k(9.0, 10.0, 4.0)).is_equal(1.0)
	assert_float(MusicDef.swell_k(16.0, 10.0, 4.0)).is_equal_approx(0.5, 0.001)
	assert_float(MusicDef.swell_k(30.0, 10.0, 4.0)).is_equal(0.0)
	assert_float(MusicDef.swell_length(10.0, 4.0)).is_equal(18.0)
	# an equal-power crossfade: the loop's power and the swell's add up to one
	var db: Vector2 = MusicDef.mix_db(0.25)
	assert_float(pow(db_to_linear(db.x), 2) + pow(db_to_linear(db.y), 2)).is_equal_approx(1.0, 0.001)
	assert_float(MusicDef.mix_db(0.0).y).is_less(-70.0)
	assert_float(MusicDef.mix_db(1.0).x).is_less(-70.0)


func test_pick_swell_never_repeats_the_last() -> void:
	assert_int(MusicDef.pick_swell(0, -1, 0.5)).is_equal(-1)
	assert_int(MusicDef.pick_swell(1, 0, 0.9)).is_equal(0)
	for last: int in 3:
		var seen: Dictionary = {}
		for r: float in [0.0, 0.3, 0.6, 0.999]:
			var i: int = MusicDef.pick_swell(3, last, r)
			assert_int(i).is_not_equal(last)
			assert_bool(i >= 0 and i < 3).is_true()
			seen[i] = true
		assert_int(seen.size()).is_equal(2)  # both others come up


func test_a_swell_fades_in_then_waits_its_gap() -> void:
	var d: MusicDef = _loop_def(true)
	d.gap_min = 100.0
	d.gap_max = 100.0
	sfx.music(d)
	assert_float(sfx.swell_k()).is_equal(0.0)  # the first swell waits its gap
	sfx.swell_now()
	await get_tree().create_timer(0.3).timeout
	assert_float(sfx.swell_k()).is_greater(0.0)
	assert_bool(sfx.get_node("Swell").playing).is_true()  # one of the swells, from its start
	assert_float(sfx.get_node("Swell").volume_db).is_greater(-60.0)  # coming up


func test_music_loops() -> void:
	for path: String in [MusicDef.DEFAULT, "res://content/music/doom.tres"]:
		var d: MusicDef = load(path)
		assert_bool((d.stream as AudioStreamOggVorbis).loop).is_true()
		for sw: AudioStream in d.swells:
			assert_bool((sw as AudioStreamOggVorbis).loop).is_true()


func test_intro_k_waits_then_crossfades() -> void:
	assert_float(MusicDef.intro_k(0.0, 4.0, 4.0)).is_equal(0.0)
	assert_float(MusicDef.intro_k(4.0, 4.0, 4.0)).is_equal(0.0)
	assert_float(MusicDef.intro_k(6.0, 4.0, 4.0)).is_equal_approx(0.5, 0.001)
	assert_float(MusicDef.intro_k(20.0, 4.0, 4.0)).is_equal(1.0)
