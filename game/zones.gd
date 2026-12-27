class_name Zones
extends Node2D
## Lingering things in the world, and quick lines (port of combat.js zones): black holes, ink blobs,
## mines, flare columns; lightning bolts and laser rays (just drawn; they hit when made).
## Combat makes one if the room has none.

const INK: Color = Color("#0b0a12")

var _list: Array[Dictionary] = []  ## each: { kind, t, life, ... }


func add(z: Dictionary) -> void:
	z.t = 0.0
	_list.append(z)


## The zones of this kind with this tag (a relic's mines), oldest first.
func tagged(kind: StringName, tag: StringName) -> Array[Dictionary]:
	return _list.filter(func(z: Dictionary) -> bool: return z.kind == kind and z.get("tag", &"") == tag)


func remove(z: Dictionary) -> void:
	_list.erase(z)


func _physics_process(delta: float) -> void:
	var combat: Combat = Combat.current
	if combat == null or Combat.frozen():
		return
	for z: Dictionary in _list:
		z.t += delta
		match z.kind:
			&"hole":
				_hole(z, combat, delta)
			&"ink":
				z.tick = z.get("tick", 0.0) - delta
				for e: Enemy in combat.enemies:
					if e.alive() and e.position.distance_to(z.at) < z.reach + e.def.radius:
						combat.apply_status(e, &"ink")
						if z.get("dps", 0.0) > 0.0 and z.tick <= 0.0:  # an ink puddle hurts too
							combat.damage_enemy(e, z.dps * 0.2 * Combat.damage_scale(), Vector2.ZERO, 0.0, 0.0, 0.0,
								true, z.get("source"))
				if z.tick <= 0.0:
					z.tick = 0.2
			&"mine":
				if z.t > z.arm:
					for e: Enemy in combat.enemies:
						if e.alive() and e.position.distance_to(z.at) < z.reach + e.def.radius:
							combat.explode(z.at, z.blast_r, z.blast_d, z.color, z.source, z.get("dust", false), z.get("debris", 1.0))
							z.life = z.t
							break
			&"column":
				_column(z, combat)
	_list = _list.filter(func(z: Dictionary) -> bool: return z.t < z.life)
	Redraw.once(self)


## Pulls enemies (with mass) and enemy shots in; grinds what's at its heart; pops at the end.
func _hole(z: Dictionary, combat: Combat, delta: float) -> void:
	z.tick = z.get("tick", 0.0) - delta
	for e: Enemy in combat.enemies:
		if not e.alive():
			continue
		var to: Vector2 = z.at - e.position
		var d: float = maxf(to.length(), 0.001)
		if d < z.reach:
			if e.def.mass > 0.0:
				e.vel += to / d * (1.0 - d / z.reach) * 2400.0 * delta
			else:
				e.wobble = maxf(e.wobble, 3.0)
		if d < 70.0 + e.def.radius and z.tick <= 0.0:
			combat.damage_enemy(e, z.dps * 0.15 * Combat.damage_scale(), Vector2.ZERO, 0.0, 0.0, 0.0, true, z.source)
	if z.tick <= 0.0:
		z.tick = 0.15
	combat.bullets.pull_enemy_shots(z.at, z.reach, 3000.0 * delta)
	if z.t + delta >= z.life:
		combat.explode(z.at, z.pop_r, z.pop_d * Combat.damage_scale(), Color("#a66bff"), z.source, false, 0.0)  # (the bomb's black hole)


## A column of fire out of the surface: burns what's in it, once; eats enemy shots.
func _column(z: Dictionary, combat: Combat) -> void:
	var h: float = z.h * minf(1.0, z.t / 0.08)
	var n: Vector2 = z.normal
	for e: Enemy in combat.enemies:
		if not e.alive() or (z.hit as Array).has(e):
			continue
		var d: Vector2 = e.position - z.at
		var along: float = d.dot(n)
		var across: float = absf(d.dot(n.orthogonal()))
		if along < -e.def.radius or along > h + e.def.radius or across > z.w / 2.0 + e.def.radius:
			continue
		z.hit.append(e)
		combat.damage_enemy(e, z.damage, n, 220.0, 1.5, 0.0, false, z.source)
	combat.bullets.cut_enemy_shots(func(q: Vector2, _r: float) -> bool:
		var d: Vector2 = q - z.at
		return d.dot(n) > 0.0 and d.dot(n) < h and absf(d.dot(n.orthogonal())) < z.w / 2.0, Color("#ff7a2e"))


func _draw() -> void:
	var t: float = Combat.current.t if Combat.current != null else 0.0
	for z: Dictionary in _list:
		var fade: float = minf(1.0, z.t * 5.0) * (maxf(0.0, (z.life - z.t) / 0.3) if z.t > z.life - 0.3 else 1.0)
		match z.kind:
			&"hole":
				var k: float = minf(1.0, z.t * 4.0) * fade
				for i: int in 3:
					var r: float = fmod(z.t * 120.0 + i * 40.0, 120.0) + 20.0
					draw_arc(z.at, z.reach * (1.0 - r / 140.0) * k, 0.0, TAU, 40, Color(0.65, 0.42, 1.0, 0.35), 2.0)
				draw_circle(z.at, 26.0 * k, Color.BLACK)
				draw_arc(z.at, 28.0 * k, 0.0, TAU, 32, Color("#a66bff"), 2.0)
			&"ink":
				var pulse: float = 1.0 + sin(z.t * 5.0) * 0.08
				var r: float = z.reach * pulse * minf(1.0, z.t * 6.0)
				var pts: PackedVector2Array = []
				for i: int in 24:
					var a: float = TAU * i / 24.0
					pts.append(z.at + Vector2.from_angle(a) * r * (1.0 + sin(a * 5.0 + z.t * 3.0) * 0.07 + sin(a * 3.0 - z.t * 2.0) * 0.05))
				draw_colored_polygon(pts, Color(INK, 0.85 * fade))
				draw_circle(z.at - Vector2(r, r) * 0.3, r * 0.22, Color(1, 1, 1, 0.12 * fade))
			&"mine":
				var armed: bool = z.t > z.arm
				draw_circle(z.at, 7.0, z.color)
				for i: int in 4:
					var a: float = i * PI / 2.0 + z.t
					draw_rect(Rect2(z.at + Vector2.from_angle(a) * 9.0 - Vector2(2, 2), Vector2(4, 4)), z.color)
				if armed and int(z.t * 3.0) % 2 == 1:
					draw_circle(z.at, 2.5, Color.WHITE)
				if armed:
					draw_arc(z.at, z.reach, 0.0, TAU, 40, Color(z.color, 0.18), 1.0)
			&"column":
				var k: float = z.t / z.life
				var h: float = z.h * minf(1.0, z.t / 0.08)
				var base: float = h * maxf(0.0, (k - 0.5) * 2.0)
				var n: Vector2 = z.normal
				var s: Vector2 = n.orthogonal()
				if h - base < 2.0:  # burned out from the bottom
					continue
				var flick: float = 1.0 + sin(z.t * 60.0) * 0.12
				var w: float = z.w
				var mid: float = maxf(base + 1.0, h * 0.85)  # (kept above the burning base)
				var outer: PackedVector2Array = [z.at + s * w / 2.0 * flick + n * base, z.at + s * w * 0.25 + n * mid,
					z.at + n * maxf(mid + 1.0, h * flick), z.at - s * w * 0.25 + n * mid, z.at - s * w / 2.0 * flick + n * base]
				draw_colored_polygon(outer, Color(1.0, 0.48, 0.18, 1.0 - k * 0.6))
				if h * 0.75 * flick > base + 1.0:
					draw_colored_polygon([z.at + s * w * 0.2 + n * base, z.at + n * h * 0.75 * flick, z.at - s * w * 0.2 + n * base],
						Color(1.0, 0.88, 0.54, 1.0 - k * 0.6))
			&"bolt":
				var c: Color = z.color
				c.a = maxf(0.0, 1.0 - z.t / z.life)
				for i: int in range(1, z.pts.size()):
					var a: Vector2 = z.pts[i - 1]
					var b: Vector2 = z.pts[i]
					var d: Vector2 = b - a
					var nn: Vector2 = d.normalized().orthogonal()
					var line: PackedVector2Array = [a]
					for k2: int in range(1, 7):
						var j: float = sin(z.seed + i * 3.1 + k2 * 7.3 + t * 50.0) * 13.0 if k2 < 6 else 0.0
						line.append(a + d * (k2 / 6.0) + nn * j)
					draw_polyline(line, c, 3.75)
			&"ray":
				var k: float = maxf(0.0, 1.0 - z.t / z.life)
				var d: Vector2 = z.b - z.at
				var nn: Vector2 = d.normalized().orthogonal()
				draw_colored_polygon([z.at + nn * 9.0 * k, z.b + nn * 9.0 * k, z.b - nn * 9.0 * k, z.at - nn * 9.0 * k],
					Color(0.62, 0.94, 1.0, 0.3 * k))
				draw_line(z.at, z.b, Color(1, 1, 1, k), 4.0 * k)
