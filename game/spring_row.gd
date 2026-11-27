class_name SpringRow
extends RefCounted
## plans/complete/water.md SW1: a water surface as a row of springs. Each column has a height offset `h`
## (y down: positive is below rest) and a velocity `v`. A step: each column springs back to rest
## (stiffness) and loses some speed (damping), then pulls on its neighbours `passes` times
## (spread), so a bump travels both ways. The ends have no neighbour beyond them, so waves bounce
## back off them. Plain data and plain functions: tests drive it directly (tests/test_water.gd).

var h: PackedFloat32Array = PackedFloat32Array()
var v: PackedFloat32Array = PackedFloat32Array()
var stiffness: float = 0.02
var damping: float = 0.02
var spread: float = 0.2
var passes: int = 4
## Limits: no column further than max_h from rest or faster than max_v (0: no limit).
var max_h: float = 0.0
var max_v: float = 0.0
var _l: PackedFloat32Array = PackedFloat32Array()  ## scratch: what each column gives its neighbours
var _r: PackedFloat32Array = PackedFloat32Array()


func _init(columns: int = 0) -> void:
	resize(columns)


func size() -> int:
	return h.size()


func resize(columns: int) -> void:
	h.resize(maxi(columns, 0))
	v.resize(maxi(columns, 0))
	_l.resize(maxi(columns, 0))
	_r.resize(maxi(columns, 0))
	h.fill(0.0)
	v.fill(0.0)


## Adds `dv` to column i's velocity (positive: pushed down). Out of range does nothing.
func push(i: int, dv: float) -> void:
	if i >= 0 and i < v.size():
		v[i] = _cap(v[i] + dv, max_v)


## A soft bump: the columns within `half` columns of c (fractional) get dv, all of it at c and
## fading to nothing at the edge (a cosine).
func push_bump(c: float, half: float, dv: float) -> void:
	var r: float = maxf(half, 0.5)
	for i: int in range(ceili(c - r), floori(c + r) + 1):
		var d: float = absf(i - c) / r
		if d < 1.0:
			push(i, dv * (0.5 + 0.5 * cos(PI * d)))


## One step of the columns from..to-1 (to < 0: to the end). Columns outside the window don't move
## and aren't pulled; the window's edges act like ends.
func step(from: int = 0, to: int = -1) -> void:
	var n: int = h.size()
	var a: int = clampi(from, 0, n)
	var b: int = n if to < 0 else clampi(to, a, n)
	if b - a < 1:
		return
	for i: int in range(a, b):
		v[i] += -stiffness * h[i] - damping * v[i]
		h[i] += v[i]
	for _p: int in passes:
		for i: int in range(a, b):
			_l[i] = spread * (h[i] - h[i - 1]) if i > a else 0.0
			_r[i] = spread * (h[i] - h[i + 1]) if i < b - 1 else 0.0
		for i: int in range(a, b):
			if i > a:
				v[i - 1] += _l[i]
				h[i - 1] += _l[i]
			if i < b - 1:
				v[i + 1] += _r[i]
				h[i + 1] += _r[i]
	if max_h > 0.0 or max_v > 0.0:
		for i: int in range(a, b):
			h[i] = _cap(h[i], max_h)
			v[i] = _cap(v[i], max_v)


static func _cap(x: float, m: float) -> float:
	return clampf(x, -m, m) if m > 0.0 else x


## True when every column from..to-1 is within `eps` of rest and nearly still.
func is_calm(eps: float = 0.05, from: int = 0, to: int = -1) -> bool:
	var n: int = h.size()
	var b: int = n if to < 0 else mini(to, n)
	for i: int in range(maxi(from, 0), b):
		if absf(h[i]) > eps or absf(v[i]) > eps:
			return false
	return true


## Sets columns from..to-1 exactly to rest (after they've gone calm, so they stay skipped).
func settle(from: int = 0, to: int = -1) -> void:
	var n: int = h.size()
	var b: int = n if to < 0 else mini(to, n)
	for i: int in range(maxi(from, 0), b):
		h[i] = 0.0
		v[i] = 0.0


## Sum of h² + v² over columns from..to-1 (how much the surface is out of rest).
func energy(from: int = 0, to: int = -1) -> float:
	var n: int = h.size()
	var b: int = n if to < 0 else mini(to, n)
	var e: float = 0.0
	for i: int in range(maxi(from, 0), b):
		e += h[i] * h[i] + v[i] * v[i]
	return e


## The height at column position c (fractional: between two columns, their blend; clamped).
func height_at_column(c: float) -> float:
	var n: int = h.size()
	if n == 0:
		return 0.0
	var x: float = clampf(c, 0.0, n - 1.0)
	var i: int = mini(floori(x), n - 1)
	var j: int = mini(i + 1, n - 1)
	return lerpf(h[i], h[j], x - i)
