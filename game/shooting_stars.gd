class_name ShootingStars
extends RefCounted
## Shooting stars (plans/sky.md SK6): events, not a constant. Plain and static so the tests can run
## a long night: `next_after` gives the next one's time (random gaps, mean 60 / rate seconds),
## `make` rolls one, `streak_at` says where its head is and how bright it is at an age, `step`
## keeps a running sky's list (at most MAX at once). The backdrop's sky pass draws them
## (fx/sky.gdshader meteor_*). Positions are in aspect space: x and y in screen heights.

const MAX: int = 2
## Seconds a smoke trace lingers after a big one has burnt out.
const SMOKE: float = 1.6


## Seconds to the next one at `rate` per minute (`u` a 0..1 roll). Rate 0: never.
## A stable 0..1 hash of a seed and a value.
static func hash01(seed: int, x: float) -> float:
	return float(hash(Vector2(float(seed), x)) & 0xFFFFFF) / 16777215.0


static func gap(rate: float, u: float) -> float:
	if rate <= 0.0:
		return INF
	return -log(1.0 - clampf(u, 0.0, 0.999999)) * 60.0 / rate


## When the next one comes after time `t` (seconds) at `rate` per minute.
static func next_after(t: float, rate: float, seed: int) -> float:
	return t + gap(rate, hash01(seed, snappedf(t, 0.001)))


## A new one born at `born`: { born, start, dir, speed, length, life, end, size, warm, fireball,
## smoke }. Starts in the upper sky, heads down on a diagonal (either side, `angle_range` degrees
## below the horizontal from 15°).
static func make(seed: int, born: float, aspect: float, angle_range: float = 35.0, fireball_chance: float = 0.07) -> Dictionary:
	var r: Callable = func(k: float) -> float: return hash01(seed, k)
	var fire: bool = float(r.call(1.0)) < fireball_chance
	var size: float = lerpf(0.6, 1.4, float(r.call(2.0)))
	var side: float = -1.0 if float(r.call(3.0)) < 0.5 else 1.0
	var ang: float = deg_to_rad(15.0 + float(r.call(4.0)) * angle_range)
	var dir: Vector2 = Vector2(side * cos(ang), sin(ang))
	var start: Vector2 = Vector2(lerpf(0.12, 0.88, float(r.call(5.0))) * aspect, lerpf(0.04, 0.34, float(r.call(6.0))))
	var speed: float = lerpf(0.7, 1.3, float(r.call(7.0))) * (0.55 if fire else 1.0)
	var length: float = 0.09 * size * (1.7 if fire else 1.0)
	var life: float = lerpf(0.45, 1.0, float(r.call(8.0))) * (3.0 if fire else 1.0)
	var smoky: bool = fire or size > 1.15
	return { "born": born, "start": start, "dir": dir, "speed": speed, "length": length, "life": life,
		"end": life + (SMOKE if smoky else 0.0), "size": size * (1.6 if fire else 1.0),
		"warm": 1.0 if fire else 0.0, "fireball": fire, "smoke": smoky }


## At `age` seconds: { visible, head, tail, bright, smoke, frag }. A quick rise, a long glide, a
## flare and a fade at the end; then (big ones) the smoke trace fades.
static func streak_at(ev: Dictionary, age: float) -> Dictionary:
	var life: float = ev.life
	if age < 0.0 or age > float(ev.end):
		return { "visible": false, "head": ev.start, "tail": 0.0, "bright": 0.0, "smoke": 0.0, "frag": 0.0 }
	var k: float = clampf(age / life, 0.0, 1.0)
	var bright: float = 0.0
	if age <= life:
		bright = minf(1.0, k / 0.12)
		bright += 0.5 * smoothstep(0.74, 0.84, k) * (1.0 - smoothstep(0.84, 0.9, k))
		bright *= 1.0 - smoothstep(0.86, 1.0, k)
	var head: Vector2 = ev.start + (ev.dir as Vector2) * float(ev.speed) * minf(age, life)
	var smoke: float = 0.0
	if ev.smoke:
		smoke = 0.3 * smoothstep(0.15, 0.5, k) * (1.0 - smoothstep(life, float(ev.end), age))
	var frag: float = smoothstep(0.72, 0.95, k) if ev.fireball and age <= life else 0.0
	return { "visible": true, "head": head, "tail": float(ev.length) * minf(1.0, k / 0.2) if age <= life else 0.0,
		"bright": bright, "smoke": smoke, "frag": frag }


## Moves a running sky on to `now`: drops finished ones, and adds the next when it's due (never
## more than MAX at once). `rate`: per minute, already × the sky's star strength. state: { events,
## next, n (how many so far), seed }.
static func step(state: Dictionary, now: float, rate: float, aspect: float, angle_range: float = 35.0,
		fireball_chance: float = 0.07) -> void:
	var evs: Array = state.get("events", [])
	evs = evs.filter(func(e: Dictionary) -> bool: return now - float(e.born) <= float(e.end))
	var next: float = float(state.get("next", -1.0))
	if rate <= 0.0:
		next = -1.0
	elif next < 0.0:
		next = next_after(now, rate, int(state.get("seed", 1)) + int(state.get("n", 0)))
	elif now >= next:
		var n: int = int(state.get("n", 0)) + 1
		state.n = n
		if evs.size() < MAX:
			evs.append(make(int(state.get("seed", 1)) * 977 + n, now, aspect, angle_range, fireball_chance))
		next = next_after(now, rate, int(state.get("seed", 1)) + n)
	state.events = evs
	state.next = next


## The shader's uniforms for the running ones (fx/sky.gdshader meteor_*).
static func uniforms(events: Array, now: float, aspect: float) -> Dictionary:
	var head: Array[Vector4] = []
	var dirs: Array[Vector4] = []
	var smoke: Array[Vector4] = []
	for i: int in MAX:
		if i >= events.size():
			head.append(Vector4.ZERO)
			dirs.append(Vector4.ZERO)
			smoke.append(Vector4.ZERO)
			continue
		var e: Dictionary = events[i]
		var s: Dictionary = streak_at(e, now - float(e.born))
		var h: Vector2 = s.head
		var st: Vector2 = e.start
		var vis: float = maxf(float(s.bright), 0.0001 if float(s.smoke) > 0.0 else 0.0) if s.visible else 0.0
		head.append(Vector4(h.x / aspect, h.y, float(s.tail), vis))
		dirs.append(Vector4(e.dir.x, e.dir.y, 2.2 * float(e.size), float(e.warm)))
		smoke.append(Vector4(st.x / aspect, st.y, float(s.smoke), float(s.frag)))
	return { "meteor_head": head, "meteor_dir": dirs, "meteor_smoke": smoke }
