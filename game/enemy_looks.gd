class_name EnemyLooks
extends RefCounted
## How each enemy is drawn (port of enemies.js drawEnemies), in the enemy's own coordinates.
## col: its colour now (white while flashing, tinted by statuses); t: the combat clock.


static func draw(e: Enemy, col: Color, ink: Color, t: float) -> void:
	var r: float = e.def.radius
	var wob: Vector2 = Vector2(sin(t * 60.0) * e.wobble, 0.0)
	var flashing: bool = e.flash > 0.0
	var tell_on: bool = e.tell > 0.0 and int(e.tell * 10.0) % 2 == 1
	e.draw_set_transform(wob)
	match e.def.look:
		EnemyDef.Look.DUMMY, EnemyDef.Look.BIG_DUMMY:  # an egg with target rings (a strap: armoured)
			e.draw_set_transform(wob, 0.0, Vector2(0.8, 1.25))
			e.draw_circle(Vector2.ZERO, r, col)
			e.draw_circle(Vector2.ZERO, r, ink, false, 2.0)
			e.draw_set_transform(wob)
			var ring: Color = Color("#ff3f7f") if flashing else ink
			var rings: PackedFloat32Array = PackedFloat32Array([0.7, 0.45, 0.2]) \
				if e.def.look == EnemyDef.Look.BIG_DUMMY else PackedFloat32Array([0.55, 0.25])
			for k: float in rings:
				e.draw_circle(Vector2.ZERO, r * k, ring, false, 2.0)
			if e.def.look == EnemyDef.Look.BIG_DUMMY:
				e.draw_line(Vector2(-r * 0.8, -r * 0.2), Vector2(r * 0.8, -r * 0.2), ring, 4.0)
		EnemyDef.Look.DRIFTER:  # a diamond
			_poly(e, [Vector2(0, -r), Vector2(r * 0.8, 0), Vector2(0, r), Vector2(-r * 0.8, 0)], col, ink)
		EnemyDef.Look.SWARMER:  # a dot with buzzing wings
			e.draw_circle(Vector2.ZERO, r, col)
			e.draw_circle(Vector2.ZERO, r, ink, false, 2.0)
			var f: float = sin(t * 80.0 + e.clock) * r * 0.3
			e.draw_set_transform(wob + Vector2(-r * 0.5, -r - f * 0.5), 0.4, Vector2(1.0, 0.5))
			e.draw_circle(Vector2.ZERO, r * 0.65, Color(1, 1, 1, 0.6))
			e.draw_set_transform(wob + Vector2(r * 0.5, -r + f * 0.5), -0.4, Vector2(1.0, 0.5))
			e.draw_circle(Vector2.ZERO, r * 0.65, Color(1, 1, 1, 0.6))
			e.draw_set_transform(wob)  # a face, now it's big enough to have one
			var look: Vector2 = e.vel.limit_length(1.0) * r * 0.25
			for side: float in [-1.0, 1.0]:
				e.draw_circle(look + Vector2(side * r * 0.35, -r * 0.1), r * 0.24, ink)
			e.draw_line(look + Vector2(-r * 0.3, r * 0.45), look + Vector2(r * 0.3, r * 0.45), ink, 2.0)
		EnemyDef.Look.CHASER:  # an arrowhead along its path
			e.draw_set_transform(wob, e.vel.angle() if e.vel.length() > 1.0 else 0.0)
			_poly(e, [Vector2(r * 1.4, 0), Vector2(-r, -r), Vector2(-r * 0.5, 0), Vector2(-r, r)], col, ink)
		EnemyDef.Look.DARTER:  # a dart; aiming: where it's about to go
			var aiming: bool = e.state.get("mode", &"") in [&"aim", &"dash"]
			e.draw_set_transform(wob, e.aim.angle() if aiming else (e.vel.angle() if e.vel.length() > 1.0 else 0.0))
			_poly(e, [Vector2(r * 1.8, 0), Vector2(-r, -r * 0.7), Vector2(-r * 0.6, 0), Vector2(-r, r * 0.7)],
				Color.WHITE if tell_on else col, ink)
			if e.state.get("mode", &"") == &"aim":
				_dashes(e, Vector2(r * 2.0, 0), Vector2(260, 0), Color(1.0, 0.35, 0.24, 0.25 + e.tell * 0.5))
		EnemyDef.Look.ORBITER:  # a ball in a tilted ring that turns
			e.draw_circle(Vector2.ZERO, r, col)
			e.draw_circle(Vector2.ZERO, r, ink, false, 2.0)
			e.draw_set_transform(wob, t * 2.0, Vector2(1.8, 0.6))
			e.draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, Color(1, 1, 1, 0.4 + e.tell * 0.6) if e.tell > 0.0 else col, 1.5)
			e.draw_set_transform(wob)
			e.draw_circle(Vector2.ZERO, r * 0.35, ink)
		EnemyDef.Look.TURRET:  # a ball with a barrel; glowing before it fires
			e.draw_circle(Vector2.ZERO, r, col)
			e.draw_circle(Vector2.ZERO, r, ink, false, 2.0)
			e.draw_set_transform(wob, e.aim.angle())
			var barrel: Color = Color(1, 1, 1, 0.4 + e.tell * 0.6) if e.tell > 0.0 else ink
			e.draw_rect(Rect2(0, -4, r + 10.0, 8), barrel)
			if e.tell > 0.0:
				e.draw_circle(Vector2.ZERO, r * (0.3 + e.tell * 0.5), barrel)
		EnemyDef.Look.HOPPER:  # a blob with feet: squashed on take-off, stretched in the air
			var sq: float = 1.0 - e.state.get("squash", 0.0) * 3.0 if e.state.get("ground", false) else 1.15
			e.draw_set_transform(wob, 0.0, Vector2(1.0 / sq, sq))
			e.draw_circle(Vector2.ZERO, r, col)
			e.draw_circle(Vector2.ZERO, r, ink, false, 2.0)
			var lx: float = signf(Combat.current.player.position.x - e.position.x) * 3.0 if Combat.current != null else 0.0
			e.draw_circle(Vector2(lx - 4, -3), 2.5, ink)
			e.draw_circle(Vector2(lx + 4, -3), 2.5, ink)
			e.draw_rect(Rect2(-r * 0.8, r * 0.7, 4, 5), ink)
			e.draw_rect(Rect2(r * 0.8 - 4, r * 0.7, 4, 5), ink)
		EnemyDef.Look.CRAWLER:
			_crawler(e, col, ink, t, tell_on)
		EnemyDef.Look.MIDBOSS:
			_midboss(e, col, ink, t)
	e.draw_set_transform(Vector2.ZERO)


static func _poly(e: Enemy, pts: PackedVector2Array, fill: Color, ink: Color) -> void:
	e.draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	e.draw_polyline(pts, ink, 2.0)


static func _dashes(e: Enemy, a: Vector2, b: Vector2, c: Color) -> void:
	var d: Vector2 = b - a
	var n: int = int(d.length() / 12.0)
	for i: int in n:
		e.draw_line(a + d * (float(i) / n), a + d * ((i + 0.5) / n), c, 2.0)


## The caterpillar: body parts (back to front), each a little shell facing out from its surface,
## then the head with antennae, legs and eyes; it flashes before a burst.
static func _crawler(e: Enemy, col: Color, ink: Color, t: float, tell_on: bool) -> void:
	var walk: float = e.state.get("walk", 0.0)
	var green: Color = Color.WHITE if e.flash > 0.0 else Color("#6fd04a")
	var normals: Array = e.state.get("part_normals", [])
	for k: int in range(e.parts.size() - 1, -1, -1):
		var q: Vector2 = e.parts[k] - e.position
		var qr: float = e.part_radius[k]
		var n: Vector2 = normals[k] if k < normals.size() else Vector2.UP
		e.draw_set_transform(q, n.angle() + PI / 2.0)
		for s2: float in [-1.0, 1.0]:
			e.draw_rect(Rect2(s2 * qr * 0.45 - 1.5 + sin(walk + k * 1.3 + s2) * 2.5, qr * 0.2, 3, qr * 0.75), ink)
		var shell: PackedVector2Array = []
		for i: int in 13:
			var a: float = PI + PI * i / 12.0
			shell.append(Vector2(cos(a) * qr * 1.05, sin(a) * qr * 0.85))
		_poly(e, shell, col if k % 2 == 1 else green, ink)
	var hn: Vector2 = e.state.get("normal", Vector2.UP)
	var r: float = e.def.radius
	e.draw_set_transform(Vector2.ZERO, hn.angle() + PI / 2.0)
	for s2: float in [-1.0, 1.0]:  # antennae
		e.draw_line(Vector2(s2 * r * 0.3, -r * 0.6), Vector2(s2 * r * 0.7, -r * 1.3 + sin(walk * 0.7 + s2) * 2.0), ink, 1.5)
	for i: int in 3:  # legs, scuttling
		e.draw_rect(Rect2((i - 1) * r * 0.7 - 1.5 + sin(walk + i * 2.0) * 3.0, r * 0.2, 3, r * 0.8), ink)
	var head: PackedVector2Array = []
	for i: int in 13:
		var a: float = PI + PI * i / 12.0
		head.append(Vector2(cos(a) * r * 1.2, sin(a) * r * 0.8))
	_poly(e, head, Color.WHITE if tell_on else col, ink)
	e.draw_circle(Vector2(-r * 0.4, -r * 0.3), 2.0, ink)
	e.draw_circle(Vector2(r * 0.4, -r * 0.3), 2.0, ink)


## A big floating eye in a ring of spikes; it swells and the eye glows before it lets a pack out.
## Enraged: a pulsing red glow behind it, and it goes red.
static func _midboss(e: Enemy, col: Color, ink: Color, t: float) -> void:
	var r: float = e.def.radius
	var rage: bool = e.state.get("rage", false)
	if rage:
		var pulse: float = 0.5 + 0.5 * sin(t * 8.0)
		e.draw_circle(Vector2.ZERO, r * (1.6 + 0.2 * pulse), Color(1.0, 0.16, 0.24, 0.18 + 0.2 * pulse))
		if e.flash <= 0.0:
			col = Color((190.0 + 50.0 * pulse) / 255.0, 40.0 / 255.0, 70.0 / 255.0)
	var swell: float = 1.0 + e.tell * 0.12
	e.draw_set_transform(Vector2.ZERO, 0.0, Vector2(swell, swell))
	for i: int in 10:  # spikes, slowly turning
		var a: float = e.clock * 0.4 + TAU * i / 10.0
		_poly(e, [Vector2.from_angle(a - 0.15) * r * 0.9, Vector2.from_angle(a) * r * 1.3,
			Vector2.from_angle(a + 0.15) * r * 0.9], col, ink)
	e.draw_circle(Vector2.ZERO, r, col)
	e.draw_circle(Vector2.ZERO, r, ink, false, 2.0)
	e.draw_set_transform(Vector2.ZERO, 0.0, Vector2(swell * 0.55, swell * 0.4))
	e.draw_circle(Vector2.ZERO, r, Color("#ece4d0"))  # the eye
	e.draw_set_transform(Vector2.ZERO, 0.0, Vector2(swell, swell))
	var look: float = (Combat.current.player.position - e.position).angle() if Combat.current != null else 0.0
	var pupil: Color = Color(1.0, (63.0 + 150.0 * (1.0 - e.tell)) / 255.0, 0.5) if e.tell > 0.0 else ink
	e.draw_circle(Vector2(cos(look) * r * 0.22, sin(look) * r * 0.15), r * 0.2, pupil)
