@tool
class_name DayCycleDef
extends Resource
## The day cycle (plans/complete/light.md L2, L1b): keyframes at hours (0–24), each the area's own
## atmosphere (its day) or an overlay on it (dusk, night; dawn is dusk with the sun mirrored), and
## the look at any time between them, the blend of the two around it (wrapping past midnight). Live
## and held areas look like this at WorldTime's hour; the editor shows `preview_hour`.

const PATH: String = "res://content/day_cycle.tres"

@export var keys: Array[DayKey] = []:
	set(v):
		keys = v
		emit_changed()
## The hour areas show in the editor.
@export_range(0, 24, 0.25, "suffix:h") var preview_hour: float = 12.0:
	set(v):
		preview_hour = v
		emit_changed()

static var _main: DayCycleDef


## The game's cycle (content/day_cycle.tres), or null.
static func main() -> DayCycleDef:
	if _main == null and ResourceLoader.exists(PATH):
		_main = load(PATH) as DayCycleDef
	return _main


## Where `t` falls among keyframe `hours` (any order): [index before, index after, w 0..1 between].
## Wraps past 24: before the first hour it's between the last and the first.
static func around(hours: Array[float], t: float) -> Array:
	var n: int = hours.size()
	if n == 0:
		return [-1, -1, 0.0]
	t = fposmod(t, 24.0)
	var order: Array = range(n)
	order.sort_custom(func(a: int, b: int) -> bool: return hours[a] < hours[b])
	var pos: int = n - 1  # the latest key at or before t; none: the last one, from yesterday
	for p: int in n:
		if hours[order[p]] <= t:
			pos = p
	var i: int = order[pos]
	var j: int = order[(pos + 1) % n]
	var span: float = fposmod(hours[j] - hours[i], 24.0)
	if span <= 0.0:
		span = 24.0
	return [i, j, clampf(fposmod(t - hours[i], 24.0) / span, 0.0, 1.0)]


## The look at hour `t` on an area's `base` atmosphere (its day; null: the default): the keys
## around `t` (each base itself, or an overlay on it), blended. Between two base keys: `base`
## itself. No keys: `base`.
func look_at(t: float, base: AtmosphereDef = null) -> AtmosphereDef:
	if base == null:
		base = AtmosphereDef.new()
	var usable: Array[DayKey] = []
	var hours: Array[float] = []
	for k: DayKey in keys:
		if k != null:
			usable.append(k)
			hours.append(k.hour)
	var a: Array = around(hours, t)
	if a[0] < 0:
		return base
	return AtmosphereDef.mix(usable[a[0]].look_on(base), usable[a[1]].look_on(base), a[2])
