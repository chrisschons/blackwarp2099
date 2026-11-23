@tool
class_name WaveDef
extends Resource
## A wave: enemies coming out of Warp tears in growing numbers (played by WaveSpawner). Files in
## content/waves/. Times are seconds into the wave, counted from the end of `start_delay`.
##
## How it plays: after the start delay the spawner keeps topping the room up toward the count
## curve, opening a tear every `tear_gap` seconds while it's below the target. Each tear lets out
## a small group of one enemy kind, picked from `mix`. Elites arrive at their times regardless.

## Runs until it's stopped (never sends `finished`). Off: it ends after `duration`.
@export var endless: bool = true:
	set(v):
		endless = v
		notify_property_list_changed()
## Seconds the wave spawns for, then `finished`. Enemies still alive stay; the spawner sends
## `cleared` once they're dead too.
@export_range(1, 3600, 1, "or_greater", "suffix:s") var duration: float = 120.0
## Seconds of nothing before the first tear. All other times count from the end of this.
@export_range(0, 30, 0.1, "suffix:s") var start_delay: float = 2.0

@export_group("Count")
## The shape of the build-up: x 0–1 is 0–`build_up_time`, y 0–1 is 0–`count_max` enemies alive.
## After the build-up it holds the curve's end. None: a straight ramp.
@export var count_curve: Curve
## Seconds the count takes to follow the curve to its end.
@export_range(0, 600, 1, "or_greater", "suffix:s") var build_up_time: float = 120.0
## Enemies alive at the top of the curve (y = 1).
@export_range(0, 200, 1, "or_greater") var count_max: int = 20

@export_group("Tears")
## Seconds between tears while below the target (a random pick between min and max each time).
@export_range(0, 10, 0.05, "suffix:s") var tear_gap_min: float = 0.5
@export_range(0, 10, 0.05, "suffix:s") var tear_gap_max: float = 1.2
## Enemies out of one tear, for mix entries that don't set their own.
@export_range(1, 20, 1) var per_tear_min: int = 1
@export_range(1, 20, 1) var per_tear_max: int = 3

@export_group("Enemies")
## Which kinds come out of tears, how often (weight) and when (from / until).
@export var mix: Array[WaveEntry] = []
## One-off arrivals at set times, outside the count. Never recycled.
@export var elites: Array[WaveElite] = []

@export_group("Preview")
## What the settings above add up to (worked out, not saved).
@export_multiline var preview: String:
	get:
		return summary()
	set(_v):
		pass


func _validate_property(property: Dictionary) -> void:
	var n: String = property.name
	if n == "duration" and endless:
		property.usage = PROPERTY_USAGE_STORAGE  # kept, but hidden while endless
	elif n == "preview":
		property.usage = PROPERTY_USAGE_EDITOR | PROPERTY_USAGE_READ_ONLY


## Older wave files used other names; read them into the new ones (saved under the new names).
func _set(property: StringName, value: Variant) -> bool:
	match property:
		&"length":
			endless = float(value) <= 0.0
			if not endless:
				duration = value
		&"quiet":
			start_delay = value
		&"alive":
			count_curve = value
		&"ramp_time":
			build_up_time = value
		&"alive_max":
			count_max = value
		&"gap_min":
			tear_gap_min = value
		&"gap_max":
			tear_gap_max = value
		&"group_min":
			per_tear_min = value
		&"group_max":
			per_tear_max = value
		_:
			return false
	return true


## Seconds it spawns for; 0 when endless.
func length() -> float:
	return 0.0 if endless else duration


## How many should be alive at time t.
func target(t: float) -> int:
	return target_at(t, count_curve, build_up_time, count_max)


## The mix entry picked at time t for a roll in [0, 1). Null if nothing is in the mix then.
func pick(t: float, roll: float) -> WaveEntry:
	return pick_from(mix, t, roll)


## How many come out of one tear for this entry: { min, max }.
func per_tear(entry: WaveEntry) -> Vector2i:
	return per_tear_for(entry, per_tear_min, per_tear_max)


## The count at time t: the curve (or a straight ramp) over the build-up, holding its end after.
static func target_at(t: float, curve: Curve, ramp: float, most: int) -> int:
	var x: float = 1.0 if ramp <= 0.0 else clampf(t / ramp, 0.0, 1.0)
	var y: float = curve.sample(x) if curve != null else x
	return maxi(0, roundi(y * most))


## Weighted pick among the entries active at t. roll in [0, 1).
static func pick_from(entries: Array[WaveEntry], t: float, roll: float) -> WaveEntry:
	var total: float = 0.0
	for e: WaveEntry in entries:
		if e != null and e.active(t):
			total += e.weight
	if total <= 0.0:
		return null
	var at: float = roll * total
	var last: WaveEntry = null
	for e: WaveEntry in entries:
		if e == null or not e.active(t):
			continue
		last = e
		at -= e.weight
		if at < 0.0:
			return e
	return last


## The entry's own per-tear range if it sets one, else the wave's. max is never below min.
static func per_tear_for(entry: WaveEntry, wave_min: int, wave_max: int) -> Vector2i:
	var lo: int = wave_min
	var hi: int = wave_max
	if entry != null and entry.own_per_tear:
		lo = entry.per_tear_min
		hi = entry.per_tear_max
	lo = maxi(1, lo)
	return Vector2i(lo, maxi(lo, hi))


## A few lines on what the wave does: the count over time, when it ends, the mix and the elites.
func summary() -> String:
	var lines: PackedStringArray = []
	var points: PackedStringArray = []
	var ramp: float = maxf(0.0, build_up_time)
	for k: int in 5:
		var t: float = ramp * k / 4.0
		points.append("%d at %d s" % [target(t), roundi(t)])
	lines.append("Alive: " + " · ".join(points) + ", then holds")
	var start: String = "starts %s s in" % _num(start_delay)
	if endless:
		lines.append("Endless; " + start)
	else:
		var ends: String = "Spawns for %s s; %s" % [_num(duration), start]
		if duration < ramp:
			ends += "; ends before the count tops out (%d of %d)" % [target(duration), count_max]
		else:
			ends += "; at the top for the last %s s" % _num(duration - ramp)
		lines.append(ends)
	var total: float = 0.0
	for e: WaveEntry in mix:
		if e != null and e.enemy != null:
			total += e.weight
	for e: WaveEntry in mix:
		if e == null or e.enemy == null:
			continue
		var share: int = roundi(100.0 * e.weight / total) if total > 0.0 else 0
		var tear: Vector2i = per_tear(e)
		lines.append("  %s  %d%%  %s  %s per tear" % [e.label(), share, e.window(), _span(tear.x, tear.y)])
	for el: WaveElite in elites:
		if el != null and el.enemy != null:
			lines.append("  elite: " + el.label())
	return "\n".join(lines)


static func _span(lo: int, hi: int) -> String:
	return str(lo) if lo == hi else "%d–%d" % [lo, hi]


static func _num(v: float) -> String:
	return str(roundi(v)) if is_equal_approx(v, roundf(v)) else "%.1f" % v
