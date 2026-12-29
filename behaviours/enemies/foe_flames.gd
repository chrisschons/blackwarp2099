class_name FoeFlames
extends RefCounted
## Fire made of loose pieces: each swells as it flies, slows, drifts up and burns out. An enemy keeps one in its
## state, adds pieces where its fire comes from, and draws them itself (flat, a dark edge round the lot).
##   flames.add(at, vel, size, life)   flames.step(delta, solids)   flames.draw(e)

## Outside to middle, then what a piece fades to.
const FIRE: Array[Color] = [Color("#ff5a1f"), Color("#ffb03c"), Color("#fff3c4"), Color("#7a2a24")]
const WARP: Array[Color] = [Color("#7a2fd6"), Color("#b77bff"), Color("#f3e6ff"), Color("#2a1140")]
const ENERGY: Array[Color] = [Color("#e8a21e"), Color("#ffd977"), Color("#ffffff"), Color("#8a5410")]
## No more pieces than this (the oldest go).
const MOST: int = 170

var colors: Array[Color] = FIRE
## How fast they drift up, and how fast they slow down.
var rise: float = 260.0
var drag: float = 2.2
## Told where a piece hits terrain: (at: Vector2). It stops there and burns out.
var landed: Callable

var at: PackedVector2Array = []
var vel: PackedVector2Array = []
var age: PackedFloat32Array = []
var life: PackedFloat32Array = []
var size: PackedFloat32Array = []


func _init(colors_: Array[Color] = FIRE) -> void:
	colors = colors_


func count() -> int:
	return at.size()


## A new piece; `size_`: half its width when it's biggest.
func add(p: Vector2, v: Vector2, size_: float, life_: float) -> void:
	if at.size() >= MOST:
		_drop(0)
	at.append(p)
	vel.append(v)
	age.append(0.0)
	life.append(maxf(life_, 0.01))
	size.append(size_)


## A few at once, each a bit different.
func puff(p: Vector2, v: Vector2, size_: float, life_: float, n: int = 1, spread: float = 0.14) -> void:
	for i: int in n:
		add(p, v.rotated(randf_range(-spread, spread)) * randf_range(0.85, 1.1), size_ * randf_range(0.7, 1.15), life_ * randf_range(0.8, 1.1))


func _drop(i: int) -> void:
	at.remove_at(i)
	vel.remove_at(i)
	age.remove_at(i)
	life.remove_at(i)
	size.remove_at(i)


func step(delta: float, solids: Solids = null) -> void:
	var slow: float = exp(-drag * delta)
	for i: int in range(at.size() - 1, -1, -1):
		age[i] += delta
		if age[i] >= life[i]:
			_drop(i)
			continue
		var v: Vector2 = vel[i] * slow - Vector2(0, rise * delta)
		var to: Vector2 = at[i] + v * delta
		if solids != null and solids.has_point_fast(to):
			if landed.is_valid() and v.length() > 60.0:
				landed.call(at[i])
			vel[i] = Vector2.ZERO
			continue
		vel[i] = v
		at[i] = to


## Half a piece's width, k (0 → 1) through its life: it swells, then burns out.
static func wide(full: float, k: float) -> float:
	return full * lerpf(0.3, 1.0, ease(clampf(k / 0.6, 0.0, 1.0), 0.6)) * (1.0 - smoothstep(0.7, 1.0, k))


## Hurts the player if any piece that's still hot is on them. True if one was.
func hurt(combat: Combat, damage: float = 1.0) -> bool:
	var p: Vector2 = combat.player.position
	var pr: float = combat.player.radius() * 0.6
	for i: int in at.size():
		var k: float = age[i] / life[i]
		if k < 0.8 and p.distance_to(at[i]) < wide(size[i], k) * 0.8 + pr:
			var away: Vector2 = vel[i] if vel[i].length() > 40.0 else p - at[i]
			combat.hurt_player(away.normalized() if away != Vector2.ZERO else Vector2.UP, damage)
			return true
	return false


func draw(e: Enemy) -> void:
	for layer: int in 4:  # (all the edges, then all the colours: they run together into one fire)
		for i: int in at.size():
			var k: float = age[i] / life[i]
			var r: float = wide(size[i], k)
			if r < 1.0:
				continue
			var c: Color = FoeKit.INK
			var tip: float = 1.9
			match layer:
				0:
					r += 4.0
				1:
					c = colors[0].lerp(colors[3], smoothstep(0.55, 0.95, k))
				2:
					if k > 0.7:
						continue
					c = colors[1]
					r *= 0.68 * (1.0 - k * 0.5)
				3:
					if k > 0.4:
						continue
					c = colors[2]
					r *= 0.4 * (1.0 - k)
					tip = 1.5
			var p: Vector2 = at[i] - e.position
			var d: Vector2 = (vel[i] * 0.004 + Vector2(sin(age[i] * 17.0 + i) * 0.35, -0.8)).normalized()
			var side: Vector2 = d.orthogonal() * r * 0.92
			e.draw_circle(p, r, c)
			e.draw_primitive([p + side, p + d * r * tip, p - side], [c], [])
