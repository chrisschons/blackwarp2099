@tool
extends "res://addons/workshop/workspace.gd"
## The Music and Sounds bench: a playbar to hear the open item in the editor. Music: its loop or its
## swell (MusicDef). Sounds: one of its streams, or a random one each play, at a pitch picked from
## its range (SoundDef). Volume (and the sound's bus) come from the item, so inspector edits are
## heard at once. Scrub with the bar; Loop plays it again from the start at the end.
## Not here (play only): the swell fading in and out over the loop, voices_max, gap, duck, 3D.

const RANDOM: String = "Random each play"

var _music: MusicDef
var _sound: SoundDef
var _player: AudioStreamPlayer
var _track: OptionButton
var _play_btn: Button
var _bar: HSlider
var _time: Label
var _loop: CheckBox
var _seeking: bool = false
var _last_pos: float = 0.0
var _paused: bool = false


func _ready() -> void:
	super()
	var res: Resource = load(path) if ResourceLoader.exists(path) else null
	_music = res as MusicDef
	_sound = res as SoundDef
	if _music == null and _sound == null:
		return
	_player = AudioStreamPlayer.new()
	_player.finished.connect(_on_finished)
	add_child(_player)
	_build()
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			_stop())
	if view != null and view.has_signal(&"edited"):
		view.connect(&"edited", _apply)


func _exit_tree() -> void:
	if view != null and view.has_signal(&"edited") and view.is_connected(&"edited", _apply):
		view.disconnect(&"edited", _apply)


func _build() -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	add_child(row)
	_play_btn = _button(row, "", "demo", _toggle_play, "Play / pause")
	_play_btn.custom_minimum_size = Vector2(40, 32)
	_button(row, "", "stop", _stop, "Stop (back to the start)")
	_bar = HSlider.new()
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bar.step = 0.01
	_bar.tooltip_text = "Drag to scrub"
	_bar.drag_started.connect(func() -> void: _seeking = true)
	_bar.drag_ended.connect(func(_changed: bool) -> void:
		_seeking = false
		_seek(_bar.value))
	_bar.value_changed.connect(func(v: float) -> void:
		if not _seeking:
			return
		_time.text = _say_time(v))
	row.add_child(_bar)
	_time = Label.new()
	_time.modulate = DIM
	_time.custom_minimum_size = Vector2(96, 0)
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_time)
	_loop = CheckBox.new()
	_loop.text = "Loop"
	_loop.tooltip_text = "Play it again from the start at the end"
	_loop.button_pressed = _music != null or (_sound != null and _sound.loop)
	row.add_child(_loop)

	var picks: HBoxContainer = HBoxContainer.new()
	picks.add_theme_constant_override(&"separation", 8)
	add_child(picks)
	_track = OptionButton.new()
	_track.tooltip_text = "Which stream plays"
	if _music != null:
		_track.add_item("Loop")
		if _music.swell != null:
			_track.add_item("Swell")
	else:
		if _sound.streams.size() > 1:
			_track.add_item(RANDOM)
		for i: int in _sound.streams.size():
			var s: AudioStream = _sound.streams[i]
			_track.add_item("%d: %s" % [i + 1, s.resource_path.get_file() if s != null else "(empty)"])
	_track.item_selected.connect(func(_i: int) -> void:
		var was: bool = _player.playing
		_stop()
		if was:
			_play_from(0.0))
	picks.add_child(_track)
	_track.visible = _track.item_count > 1
	_load_stream()


# ---------------- playing ----------------

## The picked stream into the player (a random one picks again at each play).
func _load_stream() -> void:
	var s: AudioStream = null
	if _music != null:
		s = _music.swell if _track.get_item_text(_track.selected) == "Swell" else _music.stream
	elif not _sound.streams.is_empty():
		var i: int = _track.selected
		if _track.get_item_text(0) == RANDOM:
			i = randi() % _sound.streams.size() if i == 0 else i - 1
		s = _sound.streams[clampi(i, 0, _sound.streams.size() - 1)]
	_player.stream = s
	_bar.max_value = maxf(s.get_length(), 0.01) if s != null else 0.01
	_apply()
	_say()


## Volume, bus and pitch from the item (inspector edits too).
func _apply() -> void:
	if _player == null:
		return
	if _music != null:
		_player.volume_db = _music.volume_db
		_player.bus = &"Music"
	else:
		_player.volume_db = _sound.volume_db
		_player.bus = StringName(_sound.bus)


func _toggle_play() -> void:
	if _player.playing and not _paused:
		_paused = true
		_player.stream_paused = true
	elif _paused:
		_paused = false
		_player.stream_paused = false
	else:
		_play_from(_bar.value if _bar.value < _bar.max_value - 0.05 else 0.0)
	_say()


func _play_from(at: float) -> void:
	_load_stream()
	if _player.stream == null:
		return
	if _sound != null:
		_player.pitch_scale = _sound.pick_pitch()
	_paused = false
	_player.stream_paused = false
	_player.play(at)
	_last_pos = at
	_say()


func _stop() -> void:
	if _player == null:
		return
	_player.stop()
	_paused = false
	_last_pos = 0.0
	if _bar != null:
		_bar.set_value_no_signal(0.0)
	_say()


func _seek(at: float) -> void:
	if _player.playing:
		_player.seek(at)
		_last_pos = at
	_say()


func _on_finished() -> void:
	if _loop.button_pressed:
		_play_from(0.0)
	else:
		_stop()


func _process(_delta: float) -> void:
	if _player == null or not _player.playing or _paused or _seeking:
		return
	var pos: float = _player.get_playback_position()
	# A stream imported with loop on never finishes: it wraps. Without Loop, stop at the wrap.
	if pos + 0.25 < _last_pos and not _loop.button_pressed:
		_stop()
		return
	_last_pos = pos
	_bar.set_value_no_signal(pos)
	_time.text = _say_time(pos)


func _say() -> void:
	if _play_btn == null:
		return
	var on: bool = _player.playing and not _paused
	_play_btn.icon = ICONS.get_icon("pause" if on else "demo")
	_time.text = _say_time(_bar.value)


## "0:12 / 2:30"; short sounds (under 10 s) in tenths: "0.4 / 1.2 s".
func _say_time(at: float) -> String:
	var total: float = _bar.max_value if _player.stream != null else 0.0
	if total < 10.0:
		return "%.1f / %.1f s" % [at, total]
	return "%s / %s" % [_clock(at), _clock(total)]


static func _clock(s: float) -> String:
	var t: int = floori(s)
	return "%d:%02d" % [t / 60, t % 60]
