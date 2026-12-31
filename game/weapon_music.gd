class_name WeaponMusic
extends Node
## The music-based weapon sounds (PLAN.md MW), on while `Tune.music_weapons`. `Sfx.weapons`. Three
## sounds whatever the loadout: ONE primary loop, ONE special charge-and-release, the Beast hit (the
## last is just `Sfx.play(&"mw_beast")`). All D minor, 120 BPM; one bar = 2 s.
##
## Primary (off since 2026-12-30: `Tune.music_primary`): the slots call `primary()` every physics step; while any of them fires, one loop plays.
## Its step follows the fire-rate multiplier (`Tune.music_primary_steps`), Surge plays the Surge loop.
## When the music is in the game key (`MusicDef.in_game_key`) the loop starts and steps in phase with
## the music's bar: it starts at once, at the music's position within its bar. Otherwise it keeps its
## own clock from the press. A step change swaps the loop on the next beat. `mw_tap` on each press.
## The music dips by `Tune.music_primary_duck` while it plays.
##
## Special: `special()` every step. `mw_charge` (the 1 s swell) on charge start, then `mw_charge_hold`
## loops under it once the swell ends (or at full, if the charge is quicker), and at full charge
## `mw_charge_full` (the sparkle) plays over the hold. Let go: all fade out; `release_sound()` picks
## what plays.
##
## Own players (flat, on the SFX bus), not Sfx's pool, so loops can start mid-bar and fade.

const BAR: float = 2.0
const BEAT: float = 0.5
const FADE_IN: float = 0.04
const FADE_OUT: float = 0.07
## An owner not heard from for this long counts as stopped (freed, paused, frozen past hitstop).
const TIMEOUT: float = 0.25
const PRIMARY: Array[StringName] = [&"mw_primary_1", &"mw_primary_2", &"mw_primary_3"]
const PRIMARY_SURGE: StringName = &"mw_primary_surge"

var _primary: AudioStreamPlayer
var _charge: AudioStreamPlayer
var _hold: AudioStreamPlayer
var _sparkle: AudioStreamPlayer
## player → { id, k (0-1 gain), to (target), def_db }
var _voices: Dictionary = {}
## owner id → { on, mult, surging, seen }  /  { charging, full, seen }
var _primary_owners: Dictionary = {}
var _special_owners: Dictionary = {}
var _primary_on: bool = false
var _free_start: float = 0.0
var _last_pos: float = 0.0
var _charging: bool = false
var _full: bool = false
var _charge_at: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n: String in ["Primary", "Charge", "Hold", "Sparkle"]:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.name = n
		p.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
		add_child(p)
		_voices[p] = { "id": &"", "k": 0.0, "to": 0.0, "def_db": 0.0 }
	_primary = get_node("Primary")
	_charge = get_node("Charge")
	_hold = get_node("Hold")
	_sparkle = get_node("Sparkle")


# ---------------- the rules (static so tests can check them without a scene) ----------------

## The primary step (0-based) for a fire-rate multiplier: the last threshold it reaches.
static func step_for(mult: float, steps: Array[float]) -> int:
	var s: int = 0
	for i: int in steps.size():
		if mult >= steps[i] - 0.000001:
			s = i
	return s


## The primary loop's sound id: Surge's, else the step's.
static func primary_id(step: int, surging: bool) -> StringName:
	return PRIMARY_SURGE if surging else PRIMARY[clampi(step, 0, PRIMARY.size() - 1)]


## Has a clock moved past a beat line between two readings? A clock that jumped back a long way
## (the music looped or changed) counts as a new beat; a small step back is jitter, not a beat.
static func beat_crossed(last: float, now: float, beat: float = BEAT) -> bool:
	if now < last:
		return now < last - beat
	return floorf(now / beat) != floorf(last / beat)


## Where in its bar a loop starts so it plays in phase with a clock at `pos`.
static func phase(pos: float, length: float = BAR) -> float:
	return fposmod(pos, length)


## The release sound for a special let go at full charge or not, old or new set.
static func release_sound(full: bool, music: bool) -> StringName:
	if music:
		return &"mw_release_full" if full else &"mw_release"
	return &"release_full" if full else &"release"


## A release's volume (dB) by the charges it lets go: `quiet_db` at 1 charge, rising to full (0)
## at `full_at` charges and over.
static func release_db(charges: int, full_at: int, quiet_db: float) -> float:
	if full_at <= 1:
		return 0.0
	return lerpf(quiet_db, 0.0, clampf(float(charges - 1) / float(full_at - 1), 0.0, 1.0))


# ---------------- what the slots call ----------------

## A special slot let go: the stab or the big hit, as loud as its charges (Tune.music_release_*).
func release(full: bool, charges: int) -> void:
	Sfx.play(release_sound(full, true), Vector2.INF, 1.0,
		release_db(charges, Tune.music_release_full_at, Tune.music_release_quiet_db))



## A primary slot, every physics step: `on` while it fires a weapon that uses the loop.
func primary(owner_id: int, on: bool, mult: float, surging: bool) -> void:
	_primary_owners[owner_id] = { "on": on, "mult": mult, "surging": surging, "seen": _clock() }


## A special slot, every physics step: `charging` while held with charge in, `full` at full charge.
func special(owner_id: int, charging: bool, full: bool) -> void:
	_special_owners[owner_id] = { "charging": charging, "full": full, "seen": _clock() }


## What the primary loop plays now (&"" for nothing; tests and the readout).
func primary_playing() -> StringName:
	return _voices[_primary].id if _primary_on else &""


## What the special plays now: the ids of the charge, hold and sparkle voices that sound.
func special_playing() -> Array[StringName]:
	var out: Array[StringName] = []
	for p: AudioStreamPlayer in [_charge, _hold, _sparkle]:
		if p.playing and float(_voices[p].to) > 0.0:
			out.append(_voices[p].id)
	return out


func stop() -> void:
	_primary_owners.clear()
	_special_owners.clear()
	_primary_on = false
	_charging = false
	_full = false
	for p: AudioStreamPlayer in _voices:
		p.stop()
		_voices[p].k = 0.0
		_voices[p].to = 0.0
		_voices[p].id = &""
	Sfx.set_music_duck(0.0)


# ---------------- running ----------------

func _process(delta: float) -> void:
	var now: float = _clock()
	_run_primary(now)
	_run_special(now)
	for p: AudioStreamPlayer in _voices:
		var v: Dictionary = _voices[p]
		if v.k != v.to:
			var rate: float = 1.0 / (FADE_IN if v.to > v.k else FADE_OUT)
			v.k = move_toward(v.k, v.to, rate * delta)
		if v.k <= 0.0 and v.to <= 0.0 and p.playing:
			p.stop()
		p.volume_db = float(v.def_db) + linear_to_db(maxf(float(v.k), 0.0001))
	Sfx.set_music_duck(Tune.music_primary_duck * float(_voices[_primary].k))


func _run_primary(now: float) -> void:
	var on: bool = false
	var mult: float = 0.0
	var surging: bool = false
	for o: int in _primary_owners.keys():
		var st: Dictionary = _primary_owners[o]
		if now - float(st.seen) > TIMEOUT:
			_primary_owners.erase(o)
		elif st.on:
			on = true
			mult = maxf(mult, st.mult)
			surging = surging or st.surging
	var want: StringName = primary_id(step_for(mult, Tune.music_primary_steps), surging)
	if on and not _primary_on:
		_primary_on = true
		_free_start = now
		var pos: float = _pos(now)
		_play(_primary, want, phase(pos), 0.0)
		_last_pos = pos
		Sfx.play(&"mw_tap")
	elif on:
		var pos: float = _pos(now)
		if want != _voices[_primary].id and beat_crossed(_last_pos, pos):
			_play(_primary, want, phase(pos), float(_voices[_primary].k))
		_last_pos = pos
	elif _primary_on:
		_primary_on = false
		_voices[_primary].to = 0.0


func _run_special(now: float) -> void:
	var charging: bool = false
	var full: bool = false
	for o: int in _special_owners.keys():
		var st: Dictionary = _special_owners[o]
		if now - float(st.seen) > TIMEOUT:
			_special_owners.erase(o)
		elif st.charging:
			charging = true
			full = full or st.full
	if charging and not _charging:
		_play(_charge, &"mw_charge", 0.0, 1.0)
		_charge_at = now
	elif not charging and _charging:
		for p: AudioStreamPlayer in [_charge, _hold, _sparkle]:
			_voices[p].to = 0.0
	_charging = charging
	if not charging:
		_full = false
		return
	var swell: float = _charge.stream.get_length() if _charge.stream != null else 0.0
	var swell_done: bool = now - _charge_at >= swell - 0.02
	if (swell_done or full) and float(_voices[_hold].to) <= 0.0:
		_voices[_charge].to = 0.0  # a charge quicker than the swell cuts it at full
		_play(_hold, &"mw_charge_hold", 0.0, 1.0)
	if full and not _full:
		_play(_sparkle, &"mw_charge_full", 0.0, 0.0)
	_full = full


## Start `id` on a player from `from` seconds, its gain from `k` up to full.
func _play(p: AudioStreamPlayer, id: StringName, from: float, k: float) -> void:
	var d: SoundDef = Sfx.def_of(id)
	if d == null or d.streams.is_empty():
		return
	var v: Dictionary = _voices[p]
	p.stream = d.streams[randi() % d.streams.size()]
	v.id = id
	v.def_db = d.volume_db
	v.k = k
	v.to = 1.0
	p.volume_db = d.volume_db + linear_to_db(maxf(k, 0.0001))
	p.play(from)
	Sfx.plays += 1


## The clock the primary loop follows: the music's when it's in the game key, else its own.
func _pos(now: float) -> float:
	var m: float = Sfx.music_clock()
	return m if m >= 0.0 else now - _free_start


func _clock() -> float:
	return Time.get_ticks_usec() / 1000000.0
