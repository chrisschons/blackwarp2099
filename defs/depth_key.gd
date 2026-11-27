@tool
class_name DepthKey
extends Resource
## One key of an area's depth looks (plans/underground.md UG1; Area `time` DEPTH): at world height
## `y` (the area's own space, y down), the area's own atmosphere (`atmosphere` empty) or an overlay
## on it (content/atmospheres/cave.tres, deep.tres) by `weight`. Between two keys the looks blend;
## above the first and below the last the nearest key holds.

@export var y: float = 0.0:
	set(v):
		y = v
		emit_changed()
## The overlay. Empty: the area's own atmosphere.
@export var atmosphere: AtmosphereDef:
	set(v):
		atmosphere = v
		emit_changed()
## How much of the overlay at this key (0: the area's own).
@export_range(0, 1, 0.01) var weight: float = 1.0:
	set(v):
		weight = v
		emit_changed()


static func make(at: float, a: AtmosphereDef, w: float = 1.0) -> DepthKey:
	var k: DepthKey = DepthKey.new()
	k.y = at
	k.atmosphere = a
	k.weight = w
	return k


## This key's look on `base`: base itself, or base with the overlay on top.
func look_on(base: AtmosphereDef) -> AtmosphereDef:
	if atmosphere == null or weight <= 0.0:
		return base
	return AtmosphereDef.overlay(base, atmosphere, weight)


## Where height `at` falls among key heights `ys` (any order): [index above, index below, w 0..1
## between]. Above the highest key (smallest y) or below the lowest: that key twice (w 0).
static func between(ys: Array[float], at: float) -> Array:
	var n: int = ys.size()
	if n == 0:
		return [-1, -1, 0.0]
	var order: Array = range(n)
	order.sort_custom(func(a: int, b: int) -> bool: return ys[a] < ys[b])
	if at <= ys[order[0]]:
		return [order[0], order[0], 0.0]
	if at >= ys[order[n - 1]]:
		return [order[n - 1], order[n - 1], 0.0]
	for p: int in n - 1:
		var i: int = order[p]
		var j: int = order[p + 1]
		if at <= ys[j]:
			var span: float = ys[j] - ys[i]
			return [i, j, clampf((at - ys[i]) / span, 0.0, 1.0) if span > 0.0 else 1.0]
	return [order[n - 1], order[n - 1], 0.0]


## The look at height `at` from `keys` on `base` (null: the default): the two keys around it,
## blended. No keys: base.
static func look_at(keys: Array[DepthKey], at: float, base: AtmosphereDef = null) -> AtmosphereDef:
	if base == null:
		base = AtmosphereDef.new()
	var usable: Array[DepthKey] = []
	var ys: Array[float] = []
	for k: DepthKey in keys:
		if k != null:
			usable.append(k)
			ys.append(k.y)
	var b: Array = between(ys, at)
	if b[0] < 0:
		return base
	if b[0] == b[1]:
		return usable[b[0]].look_on(base)
	return AtmosphereDef.mix(usable[b[0]].look_on(base), usable[b[1]].look_on(base), b[2])


## `now` eased toward `target` over `delta` seconds with time constant `tau` (0: at once).
static func ease_toward(now: float, target: float, delta: float, tau: float) -> float:
	if tau <= 0.0 or is_nan(now):
		return target
	return lerpf(now, target, 1.0 - exp(-delta / tau))
