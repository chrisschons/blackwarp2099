extends Node
## Sound effects (autoload `Sfx`). A fixed pool of voices: AudioStreamPlayer2D for sounds heard
## where they happen, AudioStreamPlayer for flat ones (the player's own, UI). `play(id, at)` plays
## `content/sounds/<id>.tres` (a SoundDef), keeping to its `voices_max` and `gap`; with every voice
## busy it takes the oldest. That's what stops four stacked primaries or a swarm of hits turning
## into a wall of noise. `hold(key, id, on)` keeps a loop going while it's called each frame.
##
## Most sounds come from `Events` (hooked up here), so combat code doesn't call sound. Firing, the
## charge, pickups and a few edges call `Sfx` directly. Runs while the tree is paused (UI sounds,
## and hitstop never pauses sound). Volumes and mute live in `user://settings.cfg`, apart from
## `Progress` so a new game doesn't reset them. M mutes.

## Sounds actually started (tests and the readout read it).
var plays: int = 0
## 0 to 1 per bus.
var volumes: Dictionary = { &"SFX": 1.0, &"Music": 1.0, &"UI": 1.0 }
var muted: bool = false
## Where the volumes are saved (tests point it elsewhere).
var settings_path: String = "user://settings.cfg"

const VOICES_2D: int = 24
const VOICES_FLAT: int = 8
## A loop not refreshed for this long stops (its owner was freed, paused, or let go mid-hitstop).
const LOOP_TIMEOUT: float = 0.25
## How far other sounds dip while a ducking sound (SoundDef.duck) starts. They come back over its time.
const DUCK_DB: float = -10.0

var _defs: Dictionary = {}  ## id → SoundDef, or null if there's no file
var _ids: Dictionary = {}  ## "kind:resource path" → the id `id_for` settled on
var _last: Dictionary = {}  ## id → when it last started
## Each voice: { player, id, start, loop }. The two pools never mix.
var _pool_2d: Array[Dictionary] = []
var _pool_flat: Array[Dictionary] = []
var _loops: Dictionary = {}  ## key → { voice, seen }
var _duck_until: float = -INF
var _duck_len: float = 0.0
## The room's music: flat players on the `Music` bus, the loop and its swells (a MusicDef's other
## tracks, crossfaded in every so often from their start; see MusicDef).
var _music: AudioStreamPlayer
var _swell: AudioStreamPlayer
var _music_def: MusicDef
## The def's intro (MusicDef.intro), playing until the loop has crossfaded over it.
var _intro: AudioStreamPlayer
var _intro_at: float = INF  ## when the intro started, on `_clock()`; INF: no intro going
var _swell_last: int = -1  ## which of the def's swells played last
var _swell_on: bool = false  ## the swell player is going (from its fade-in to its fade-out's end)
var _swell_at: float = INF  ## when the next (or current) swell starts, on `_clock()`
var _swell_hold: float = 0.0
var _music_duck: float = 0.0
## The music-based weapon sounds (MW): the primary loop, the special's charge (see WeaponMusic).
var weapons: WeaponMusic


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i: int in VOICES_2D:
		_pool_2d.append(_make_voice(AudioStreamPlayer2D.new()))
	for i: int in VOICES_FLAT:
		_pool_flat.append(_make_voice(AudioStreamPlayer.new()))
	_music = AudioStreamPlayer.new()
	_music.name = "Music"
	_music.bus = &"Music" if AudioServer.get_bus_index(&"Music") >= 0 else &"Master"
	add_child(_music)
	_swell = AudioStreamPlayer.new()
	_swell.name = "Swell"
	_swell.bus = _music.bus
	add_child(_swell)
	_intro = AudioStreamPlayer.new()
	_intro.name = "Intro"
	_intro.bus = _music.bus
	add_child(_intro)
	weapons = WeaponMusic.new()
	weapons.name = "WeaponMusic"
	add_child(weapons)
	load_settings()
	_hook_events()


func _make_voice(p: Node) -> Dictionary:
	p.name = "Voice%d" % get_child_count()
	add_child(p)
	var v: Dictionary = { "player": p, "id": &"", "start": -INF, "loop": false, "db": 0.0, "ducks": false }
	p.connect(&"finished", func() -> void:
		if v.loop:  # a loop whose stream doesn't loop itself: go round again
			p.call(&"play"))
	return v


# ---------------- the rules (static so tests can check them without a scene) ----------------

## May a sound start now? Not within `gap` of its last start.
static func gap_ok(now: float, last: float, gap: float) -> bool:
	return gap <= 0.0 or now - last >= gap - 0.000001


## How far other sounds are dipped at `now`: DUCK_DB as a ducking sound starts, back to 0 by `until`.
static func duck_db(now: float, until: float, length: float) -> float:
	if now >= until or length <= 0.0:
		return 0.0
	return DUCK_DB * clampf((until - now) / length, 0.0, 1.0)


## The index of the oldest start (the voice to take). -1 for none.
static func oldest(starts: Array[float]) -> int:
	var best: int = -1
	for i: int in starts.size():
		if best < 0 or starts[i] < starts[best]:
			best = i
	return best


## A kill's sound: `<weapon>_kill` when a weapon's own hit did it and that sound exists (the
## Scythe's coin), else kill or kill_elite.
func kill_id(source: HitSource, elite: bool) -> StringName:
	var fallback: StringName = &"kill_elite" if elite else &"kill"
	if source == null or source.from_relic or source.weapon == null or source.weapon.resource_path == "":
		return fallback
	var own: StringName = StringName(source.weapon.resource_path.get_file().get_basename() + "_kill")
	return own if def_of(own) != null else fallback


## `kind_<the resource's file name>` if that sound exists, else `fallback`. Cached.
func id_for(kind: String, res: Resource, fallback: StringName) -> StringName:
	if res == null or res.resource_path == "":
		return fallback
	var k: String = kind + ":" + res.resource_path
	if not _ids.has(k):
		var own: StringName = StringName(kind + "_" + res.resource_path.get_file().get_basename())
		_ids[k] = own if def_of(own) != null else fallback
	return _ids[k]


func def_of(id: StringName) -> SoundDef:
	if not _defs.has(id):
		_defs[id] = SoundDef.find(id)
	return _defs[id]


## Clear the cached defs (after editing or regenerating the sounds).
func reload() -> void:
	_defs.clear()
	_ids.clear()


# ---------------- playing ----------------

## Play a sound. `at`: where (world position) for a positional one; INF plays it flat. `pitch`
## scales its own jitter (the Gatling's spin). `db` on top of the def's volume (a release by its
## charges). True if it started.
func play(id: StringName, at: Vector2 = Vector2.INF, pitch: float = 1.0, db: float = 0.0) -> bool:
	return start(id, at, pitch, _clock(), false, db) != null


## `play`, at a given time (tests). Returns the voice, or null if it didn't start.
func start(id: StringName, at: Vector2, pitch: float, now: float, loop: bool = false, db: float = 0.0) -> Node:
	var d: SoundDef = def_of(id)
	if d == null or d.streams.is_empty():
		return null
	if not loop and not gap_ok(now, _last.get(id, -INF), d.gap):
		return null
	var flat: bool = not d.positional or at == Vector2.INF
	var pool: Array[Dictionary] = _pool_flat if flat else _pool_2d
	var v: Dictionary = _pick_voice(pool, id, d.voices_max)
	if v.is_empty():
		return null
	var p: Node = v.player
	HitchLog.note(&"sfx", String(id))
	p.call(&"stop")
	v.id = id
	v.start = now
	v.loop = loop
	p.set(&"stream", d.streams[randi() % d.streams.size()])
	v.db = d.volume_db + db
	v.ducks = d.duck > 0.0
	if v.ducks:
		_duck_until = now + d.duck
		_duck_len = d.duck
	p.set(&"volume_db", float(v.db) + (0.0 if v.ducks else duck_db(now, _duck_until, _duck_len)))
	p.set(&"pitch_scale", d.pick_pitch(pitch))
	p.set(&"bus", d.bus if AudioServer.get_bus_index(d.bus) >= 0 else &"Master")
	if not flat:
		(p as Node2D).global_position = at
	p.call(&"play")
	_last[id] = now
	plays += 1
	return p


## The voice for a new play of `id`: at `voices_max` already, its oldest; else a free one; else
## the oldest that isn't a held loop. Empty if every voice holds a loop.
func _pick_voice(pool: Array[Dictionary], id: StringName, voices_max: int) -> Dictionary:
	var mine: Array[Dictionary] = []
	var free: Dictionary = {}
	for v: Dictionary in pool:
		var busy: bool = v.player.call(&"is_playing") or v.loop
		if busy and v.id == id and not v.loop:
			mine.append(v)
		elif not busy and free.is_empty():
			free = v
	if mine.size() >= voices_max:
		return _oldest_of(mine)
	if not free.is_empty():
		return free
	return _oldest_of(pool.filter(func(v: Dictionary) -> bool: return not v.loop))


func _oldest_of(vs: Array) -> Dictionary:
	var starts: Array[float] = []
	for v: Dictionary in vs:
		starts.append(v.start)
	var i: int = oldest(starts)
	return vs[i] if i >= 0 else {}


## How many of `id` are playing now.
func playing(id: StringName) -> int:
	var n: int = 0
	for v: Dictionary in _pool_2d + _pool_flat:
		if v.id == id and (v.loop or v.player.call(&"is_playing")):
			n += 1
	return n


## Keep a looping sound going while `on` (call it every frame; it stops when `on` is false or the
## calls stop). key: one per owner, e.g. "%d:chainsaw" % slot.get_instance_id().
func hold(key: String, id: StringName, on: bool, at: Vector2 = Vector2.INF, pitch: float = 1.0) -> void:
	var now: float = _clock()
	if not on:
		_end_loop(key)
		return
	if not _loops.has(key):
		var p: Node = start(id, at, pitch, now, true)
		if p == null:
			return
		_loops[key] = { "voice": _voice_of(p), "seen": now, "id": id }
	var l: Dictionary = _loops[key]
	l.seen = now
	var p2: Node = l.voice.player
	var d: SoundDef = def_of(id)
	p2.set(&"pitch_scale", pitch * (d.pitch_min + d.pitch_max) * 0.5 if d != null else pitch)
	if at != Vector2.INF and p2 is Node2D:
		(p2 as Node2D).global_position = at


## Scale a held loop's volume: linear `gain` × its def's volume (the Honey Axe's buzz follows the
## swarm). Call after `hold`.
func hold_gain(key: String, gain: float) -> void:
	if not _loops.has(key):
		return
	var v: Dictionary = _loops[key].voice
	var d: SoundDef = def_of(_loops[key].id)
	if v.is_empty() or d == null:
		return
	v.db = d.volume_db + linear_to_db(maxf(0.0001, gain))
	v.player.set(&"volume_db", v.db)


func _voice_of(p: Node) -> Dictionary:
	for v: Dictionary in _pool_2d + _pool_flat:
		if v.player == p:
			return v
	return {}


func _end_loop(key: String) -> void:
	if not _loops.has(key):
		return
	var v: Dictionary = _loops[key].voice
	v.loop = false
	v.player.call(&"stop")
	_loops.erase(key)


## Play `def` as the music (a room calls it on entry); null plays the general game music
## (`MusicDef.DEFAULT`). The same def keeps going across rooms, swells and all.
func music(def: MusicDef) -> void:
	if def == null:
		def = MusicDef.find_default()
	if def == _music_def and (_music.playing or _intro.playing or def == null):
		return
	_music.stop()
	_intro.stop()
	_intro_at = INF
	_swell.stop()
	_swell_on = false
	_swell_last = -1
	_swell_at = INF
	_music_def = def
	_music.stream = null
	if def == null or def.stream == null:
		return
	_music.stream = def.stream
	if _has_swells():
		_next_swell(_clock())
	if def.intro != null:
		_intro.stream = def.intro
		_intro_at = _clock()
		_set_swell(0.0)
		_intro.play()
		return
	_set_swell(0.0)
	_music.play()


## Seconds into the music, when it's in the game key (MusicDef.in_game_key) and playing; else -1.
## The primary weapon loop keeps in phase with it. The raw position (where the next mix starts),
## not smoothed with the time since the last mix: a stream started now also starts on the next mix,
## so this is the position it has to start at (adding the time since the mix put it ahead by that).
func music_clock() -> float:
	if _music_def == null or not _music_def.in_game_key or not _music.playing:
		return -1.0
	return _music.get_playback_position()


## Dip the music by `db` (the primary weapon loop does, while it plays).
func set_music_duck(db: float) -> void:
	if is_equal_approx(db, _music_duck):
		return
	_music_duck = db
	if _music_def != null:
		_set_swell(swell_k())


## Start a swell now (tests, and to hear one without waiting).
func swell_now() -> void:
	if _has_swells():
		_swell.stop()
		_swell_on = false
		_swell_at = _clock()
		_swell_hold = randf_range(_music_def.hold_min, maxf(_music_def.hold_min, _music_def.hold_max))


## How far the swell is in, 0 to 1 (tests and the readout).
func swell_k() -> float:
	if not _has_swells():
		return 0.0
	return MusicDef.swell_k(_clock() - _swell_at, _swell_hold, _music_def.fade)


## The swell playing (or the last one), for tests and the readout; null before the first.
func swell_stream() -> AudioStream:
	return _swell.stream if _swell_on else null


func _has_swells() -> bool:
	return _music_def != null and not _music_def.swells.is_empty()


func _next_swell(now: float) -> void:
	_swell_at = now + randf_range(_music_def.gap_min, maxf(_music_def.gap_min, _music_def.gap_max))
	_swell_hold = randf_range(_music_def.hold_min, maxf(_music_def.hold_min, _music_def.hold_max))


func _start_swell() -> void:
	var i: int = MusicDef.pick_swell(_music_def.swells.size(), _swell_last, randf())
	_swell_last = i
	_swell.stream = _music_def.swells[i]
	_swell_on = _swell.stream != null
	if _swell_on:
		_swell.play()


func _set_swell(k: float) -> void:
	var db: Vector2 = MusicDef.mix_db(k)
	var base: float = (_music_def.volume_db if _music_def != null else 0.0) + _music_duck
	_music.volume_db = base + db.x
	_swell.volume_db = base + db.y
	if _intro_at < INF:
		var mix: Vector2 = MusicDef.mix_db(MusicDef.intro_k(_clock() - _intro_at, _music_def.intro_time, _music_def.intro_fade))
		_intro.volume_db = base + mix.x
		_music.volume_db += mix.y


## What's playing as music (tests).
func music_def() -> MusicDef:
	return _music_def if _music.playing else null


## Stop everything (leaving a room, tests).
func stop_all() -> void:
	weapons.stop()
	for key: String in _loops.keys():
		_end_loop(key)
	for v: Dictionary in _pool_2d + _pool_flat:
		v.player.call(&"stop")


func _process(_delta: float) -> void:
	var now: float = _clock()
	if now < _duck_until + 0.1:  # a duck going on (and one frame after, to land at 0)
		var dip: float = duck_db(now, _duck_until, _duck_len)
		for v: Dictionary in _pool_2d + _pool_flat:
			if not v.ducks:
				v.player.set(&"volume_db", float(v.db) + dip)
	for key: String in _loops.keys():
		if now - float(_loops[key].seen) > LOOP_TIMEOUT:
			_end_loop(key)
	if _intro_at < INF and _music_def != null:
		var t: float = now - _intro_at
		if not _music.playing and t >= _music_def.intro_time:
			_music.play()
		_set_swell(swell_k())
		if t >= _music_def.intro_time + _music_def.intro_fade:
			_intro.stop()
			_intro_at = INF
			_set_swell(swell_k())
	if _has_swells():
		if not _swell_on and now >= _swell_at:
			_start_swell()
		_set_swell(swell_k())
		if now - _swell_at > MusicDef.swell_length(_swell_hold, _music_def.fade):
			_swell.stop()
			_swell_on = false
			_next_swell(now)


func _clock() -> float:
	return Time.get_ticks_usec() / 1000000.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("mute") and not event.is_echo():
		set_muted(not muted)
		get_viewport().set_input_as_handled()


# ---------------- under water ----------------

## Fully under water, the SFX and music buses are cut above this (plans/complete/water.md SW3).
const MUFFLE_HZ: float = 650.0
const MUFFLE_NAME: String = "WaterMuffle"
var _muffle: float = 0.0


## Under water: a low-pass on the SFX and music buses, 0 (off) to 1 (fully under).
func muffle(k: float) -> void:
	k = clampf(k, 0.0, 1.0)
	if absf(k - _muffle) < 0.01 and (k > 0.0) == (_muffle > 0.0):
		return
	_muffle = k
	for bus: StringName in [&"SFX", &"Music"]:
		var i: int = AudioServer.get_bus_index(bus)
		if i < 0:
			continue
		var at: int = _muffle_effect(i)
		var e: AudioEffectLowPassFilter = AudioServer.get_bus_effect(i, at)
		e.cutoff_hz = muffle_cutoff(k)
		AudioServer.set_bus_effect_enabled(i, at, k > 0.0)


## The low-pass cutoff at muffle k: 20 kHz (open) down to MUFFLE_HZ, evenly by pitch.
static func muffle_cutoff(k: float) -> float:
	return 20000.0 * pow(MUFFLE_HZ / 20000.0, clampf(k, 0.0, 1.0))


## The bus's muffle filter (added the first time).
func _muffle_effect(bus: int) -> int:
	for j: int in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, j).resource_name == MUFFLE_NAME:
			return j
	var e: AudioEffectLowPassFilter = AudioEffectLowPassFilter.new()
	e.resource_name = MUFFLE_NAME
	AudioServer.add_bus_effect(bus, e)
	return AudioServer.get_bus_effect_count(bus) - 1


# ---------------- volume ----------------

func set_volume(bus: StringName, v: float) -> void:
	volumes[bus] = clampf(v, 0.0, 1.0)
	_apply_volumes()
	save_settings()


func set_muted(on: bool) -> void:
	muted = on
	_apply_volumes()
	save_settings()


func _apply_volumes() -> void:
	for bus: StringName in volumes:
		var i: int = AudioServer.get_bus_index(bus)
		if i >= 0:
			AudioServer.set_bus_volume_db(i, linear_to_db(maxf(0.0001, float(volumes[bus]))))
			AudioServer.set_bus_mute(i, float(volumes[bus]) <= 0.0)
	AudioServer.set_bus_mute(0, muted)


func load_settings() -> void:
	var c: ConfigFile = ConfigFile.new()
	if c.load(settings_path) == OK:
		for bus: StringName in volumes:
			volumes[bus] = clampf(float(c.get_value("volume", String(bus), 1.0)), 0.0, 1.0)
		muted = bool(c.get_value("volume", "muted", false))
	_apply_volumes()


func save_settings() -> void:
	var c: ConfigFile = ConfigFile.new()
	c.load(settings_path)  # keep anything else in there
	for bus: StringName in volumes:
		c.set_value("volume", String(bus), volumes[bus])
	c.set_value("volume", "muted", muted)
	c.save(settings_path)


# ---------------- Events ----------------

func _hook_events() -> void:
	Events.hit.connect(func(_s: HitSource, e: Enemy, info: Dictionary) -> void:
		if not info.get("status", false):  # status ticks stay quiet
			play(&"hit", e.position))
	Events.kill.connect(func(s: HitSource, e: Enemy) -> void:
		play(kill_id(s, e.elite), e.position))
	Events.full_charge.connect(func(_slot: StringName) -> void:
		if not Tune.music_weapons:  # the music release comes from the slot, with its charges
			play(&"release_full"))
	Events.boost_start.connect(func() -> void: play(&"boost"))
	Events.relic_found.connect(func(_id: StringName) -> void: play(&"relic"))
	Events.player_hurt.connect(func() -> void: play(&"hurt"))
	Events.player_died.connect(func() -> void: play(&"death"))
	Events.heavy.connect(func(strike: StringName) -> void:
		if Tune.music_weapons:
			play(&"mw_heavy")
			return
		var own: StringName = StringName("heavy_" + String(strike))
		play(own if def_of(own) != null else &"heavy"))
	Events.surge_ready.connect(func() -> void: play(&"surge_ready"))
	Events.surge_start.connect(func() -> void: play(&"surge_start"))
	Events.surge_end.connect(func() -> void: play(&"surge_end"))
	Events.super_fired.connect(func(_r: SuperRecipe) -> void: play(&"surge_start"))
	Progress.leveled.connect(func(_lv: int) -> void: play(&"level_up"))
