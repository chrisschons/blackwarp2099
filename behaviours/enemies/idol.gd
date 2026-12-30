@tool
class_name IdolBrain
extends BossBrain
## A huge stone mask with hands floating beside it, two or more (`hands_at`: one place for each pair). By turns
## fists drop on you and send shots out along the ground, the hands clap shut on where you are, each pair from its
## own way, and the fingers take aim. Below half health the mask cracks, and more fists drop, one after the other.
## Its hands can be shot to pieces, one by one; with none left it bellows shots. Get a fist to come down on an IdolSpike and it's stuck there: the Idol is stunned,
## and everything hurts it more.

@export_range(0, 1000, 5, "suffix:px") var hand_radius: float = 66.0
## Each one's health, as a share of its own.
@export_range(0.001, 1, 0.005) var hand_health: float = 0.13
## Where each pair of hands floats: the right one, from the mask (the left is its mirror).
@export var hands_at: PackedVector2Array = [Vector2(290, 70)]
@export_range(0, 2000, 10, "suffix:px") var above: float = 295.0
@export var shot: ProjectileDef
@export_group("Slam")
@export_range(0, 5, 0.05, "suffix:s") var slam_tell: float = 0.95
@export_range(0, 5000, 10, "suffix:px/s") var slam_speed: float = 1900.0
## It lies there this long after: hit it.
@export_range(0, 5, 0.05, "suffix:s") var slam_rest: float = 0.9
@export_range(0, 40, 1) var slam_shots: int = 9
## Fists one after another; and below half health.
@export_range(1, 12, 1) var slams: int = 1
@export_range(1, 12, 1) var slams_angry: int = 2
@export_group("Stuck")
@export_range(0, 20, 0.1, "suffix:s") var stuck_time: float = 3.6
## Hits do this much more meanwhile.
@export_range(1, 10, 0.1) var stuck_takes: float = 1.6
## Spikes it brings along if the area has none.
@export_range(0, 10, 1) var spikes: int = 3
@export_group("Clap")
@export_range(0, 5, 0.05, "suffix:s") var clap_tell: float = 1.0
@export_range(0, 2000, 10, "suffix:px") var clap_reach: float = 430.0
@export_range(0, 5000, 10, "suffix:px/s") var clap_speed: float = 1700.0
@export_range(0, 60, 1) var clap_shots: int = 16
@export_group("Fingers")
@export_range(1, 20, 1) var volleys: int = 6
@export_range(0.05, 5, 0.05, "suffix:s") var volley_every: float = 0.42
@export_range(0, 2000, 10, "suffix:px/s") var shot_speed: float = 380.0
@export_group("Bellow")
@export_range(1, 20, 1) var bellows: int = 4
@export_range(0.05, 5, 0.05, "suffix:s") var bellow_every: float = 0.55
@export_range(1, 60, 1) var bellow_shots: int = 9


func attacks() -> Array[StringName]:
	return [&"slam", &"fingers", &"clap"]


func draw_reach() -> float:
	return 1400.0


## How many hands it has.
func hands() -> int:
	return hands_at.size() * 2


func guard(e: Enemy, dmg: float, _n: Vector2, _source: HitSource, _status: bool) -> float:
	return dmg * stuck_takes if e.state.get("mode", &"") == &"stuck" else dmg


func start(e: Enemy, combat: Combat) -> void:
	var pts: PackedVector2Array = []
	var radii: PackedFloat32Array = []
	var fists: Array = []
	var pieces: Array = []
	for i: int in hands():
		pts.append(home_of(e, i))
		radii.append(-1000.0)  # (they're EnemyParts, hit apart from it)
		fists.append(0.0)
		var piece: EnemyPart = EnemyPart.make(e, hand_radius, e.max_hp * hand_health, feel, burst_piece)
		piece.position = pts[i]
		pieces.append(piece)
	e.state.pieces = pieces
	e.parts = pts
	e.part_radius = radii
	e.state.hand = 0
	e.state.used = []
	e.state.fist = fists
	if spikes_in(e).is_empty():
		for i: int in spikes:
			var at: Vector2 = _spot(e, combat, i)
			if at != Vector2.INF:
				var s: IdolSpike = IdolSpike.new()
				s.owned_by = e
				s.position = at
				e.get_parent().add_child.call_deferred(s)


## The spikes in its area.
static func spikes_in(e: Enemy) -> Array[IdolSpike]:
	var out: Array[IdolSpike] = []
	if e.is_inside_tree():
		for s: Node in e.get_tree().get_nodes_in_group(IdolSpike.GROUP):
			if not s.is_queued_for_deletion() and (s as IdolSpike).get_parent() == e.get_parent() or (s as IdolSpike).owned_by == e:
				out.append(s as IdolSpike)
	return out


## Ground for its i-th spike, on one side of you or the other (INF: none).
func _spot(e: Enemy, combat: Combat, i: int) -> Vector2:
	var solids: Solids = FoeKit.solids_of(e)
	var room: Area = Area.current(e)
	if solids == null:
		return Vector2.INF
	var p: Vector2 = combat.player.position
	for k: int in 24:
		var x: float = p.x + (i - (spikes - 1) * 0.5) * 430.0 + randf_range(-1.0, 1.0) * (60.0 + k * 25.0)
		var y: float = FoeKit.floor_y(solids, Vector2(x, p.y - 60.0), 1000.0)
		if x < 120.0 or x > room.size.x - 120.0 or is_nan(y) or absf(y - (p.y - 60.0)) < 30.0:
			continue
		var level: bool = true  # (not on a slope or an edge)
		for s: float in [-40.0, 40.0]:
			var by: float = FoeKit.floor_y(solids, Vector2(x + s, y - 60.0), 120.0)
			level = level and not is_nan(by) and absf(by - y) < 26.0
		if level and not solids.has_point_fast(Vector2(x, y - 170.0)):
			return Vector2(x, y + 3.0)
	return Vector2.INF


## Has it still got hand i?
static func has_hand(e: Enemy, i: int) -> bool:
	var pieces: Array = e.state.get("pieces", [])
	return i < pieces.size() and piece_whole(pieces[i])


func hands_left(e: Enemy) -> PackedInt32Array:
	var out: PackedInt32Array = []
	for i: int in hands():
		if has_hand(e, i):
			out.append(i)
	return out


## The first pair with both hands (−1: none).
func _pair(e: Enemy) -> int:
	for j: int in hands_at.size():
		if has_hand(e, j * 2) and has_hand(e, j * 2 + 1):
			return j
	return -1


## Its own spikes come along when you've gone somewhere else.
func always(e: Enemy, combat: Combat, delta: float) -> void:
	for i: int in hands_left(e):
		var piece: EnemyPart = e.state.pieces[i]
		piece.position = e.parts[i]
		piece_touch(e, combat, piece)
	e.state.look = float(e.state.get("look", 0.5)) - delta
	if e.state.look > 0.0:
		return
	e.state.look = 0.5
	var i: int = 0
	for s: IdolSpike in spikes_in(e):
		if s.owned_by == e and s != e.state.get("spike") and s.position.distance_to(combat.player.position) > 1100.0:
			var at: Vector2 = _spot(e, combat, i)
			if at != Vector2.INF:
				s.move_to(at)
		i += 1


## The spike hand i has just come down on (null: none).
func _caught(e: Enemy, i: int) -> IdolSpike:
	if not has_hand(e, i):
		return null
	for s: IdolSpike in spikes_in(e):
		if s.catches(e.parts[i], hand_radius * 0.9):
			return s
	return null


func _stick(e: Enemy, combat: Combat, i: int, s: IdolSpike) -> void:
	s.hold(true)
	e.state.spike = s
	e.state.hand = i
	e.state.stun = stuck_time
	e.tell = 0.0
	combat.fx.sparks(s.tip(), IdolSpike.GOLD, 18, 1.8)
	combat.fx.ring(s.tip(), 120.0, IdolSpike.GOLD)
	combat.add_shake(9.0)
	Sfx.play(&"kill_elite", s.position)
	go(e, &"stuck", stuck_time)


## Where hand i floats: even ones on its left, odd on its right.
func home_of(e: Enemy, i: int) -> Vector2:
	var at: Vector2 = hands_at[i / 2]
	return e.position + Vector2(at.x * _side(i), at.y + sin(e.clock * 1.9 + i * 2.0) * 22.0)


static func _side(i: int) -> float:
	return -1.0 if i % 2 == 0 else 1.0


## The way pair j claps along: each its own.
func _axis(j: int) -> float:
	return PI * j / hands_at.size()


func _hand(e: Enemy, i: int, to: Vector2, rate: float, delta: float, fist: float = 0.0) -> void:
	var pts: PackedVector2Array = e.parts
	pts[i] = toward(pts[i], to, rate, delta)
	e.parts = pts
	e.state.fist[i] = move_toward(e.state.fist[i], fist, delta * 5.0)


func _float(e: Enemy, combat: Combat, delta: float, k: float = 1.0) -> void:
	glide(e, combat.player.position + Vector2(sin(e.clock * 0.7) * 260.0, -above), delta, k)


func idle(e: Enemy, combat: Combat, delta: float) -> void:
	_float(e, combat, delta)
	for i: int in hands():
		_hand(e, i, home_of(e, i), 5.0, delta)


func begin(e: Enemy, combat: Combat, attack: StringName) -> void:
	var left: int = hands_left(e).size()
	if left == 0:
		attack = &"bellow"
	elif attack == &"clap" and _pair(e) < 0:
		attack = &"slam"
	match attack:
		&"bellow":
			e.state.n = bellows + (2 if angry(e) else 0)
			go(e, &"bellow", 0.7)
		&"slam":
			e.state.slams = mini(left, slams_angry if angry(e) else slams)
			e.state.used = []
			_raise(e, combat)
		&"fingers":
			e.state.n = volleys
			go(e, &"fingers", 0.7)
		&"clap":
			go(e, &"open", clap_tell)


## The hand nearest you goes up (not one that has just been, while there are others).
func _raise(e: Enemy, combat: Combat) -> void:
	var used: Array = e.state.used
	var left: PackedInt32Array = hands_left(e)
	if left.is_empty():
		rest(e)
		return
	if Array(left).all(func(i: int) -> bool: return used.has(i)):
		used.clear()
	var best: int = -1
	for i: int in left:
		if not used.has(i) and (best < 0 or absf(e.parts[i].x - combat.player.position.x) < absf(e.parts[best].x - combat.player.position.x)):
			best = i
	used.append(best)
	e.state.hand = best
	go(e, &"raise", slam_tell)


func act(e: Enemy, combat: Combat, delta: float, mode: StringName) -> void:
	var p: Vector2 = combat.player.position
	var t: float = e.state.t
	var h: int = e.state.hand
	if mode in [&"raise", &"drop", &"down", &"stuck"] and not has_hand(e, h):  # shot off as it was at it
		_let_go(e)
		rest(e)
		return
	if mode in [&"open", &"clap"] and _pair(e) < 0:
		rest(e)
		return
	if mode in [&"raise", &"drop", &"down"]:
		_float(e, combat, delta, 0.35)
	if mode in [&"raise", &"drop", &"down", &"stuck"]:
		for i: int in hands():
			if i != h:
				_hand(e, i, home_of(e, i) + (Vector2(0, 90) if mode == &"stuck" else Vector2.ZERO), 5.0, delta)
	match mode:
		&"raise":  # over you, then still for a moment
			e.tell = clampf(1.0 - t / slam_tell, 0.001, 1.0)
			if e.tell < 0.78:
				e.state.over = p + Vector2(0, -330.0)
			_hand(e, h, e.state.over, 9.0, delta, 1.0)
			if t <= 0.0:
				e.tell = 0.0
				go(e, &"drop", 1.0)
		&"drop":
			var pts: PackedVector2Array = e.parts
			var solids: Solids = FoeKit.solids_of(e)
			var step: float = slam_speed * delta
			var hit: bool = false
			var on: IdolSpike = null
			var foot: Vector2 = pts[h] + Vector2(0, hand_radius * 0.8)
			while step > 0.0 and not hit and on == null:  # (small steps, or it'd sink into the floor)
				foot.y += minf(step, 6.0)
				step -= 6.0
				# Out of any terrain it was raised into first: that isn't the ground under you.
				hit = solids != null and foot.y > p.y - 40.0 and solids.has_point_fast(foot)
				pts[h] = foot - Vector2(0, hand_radius * 0.8)
				e.parts = pts
				on = _caught(e, h)
			if on != null:
				_stick(e, combat, h, on)
			elif hit or t <= 0.0:
				_landed(e, combat, foot)
				go(e, &"down", slam_rest * (rage if angry(e) else 1.0))
		&"down":
			if t <= 0.0:
				e.state.slams -= 1
				if e.state.slams > 0:
					_raise(e, combat)
				else:
					rest(e)
		&"stuck":  # it tugs at it, dizzy
			FoeKit.stunned(e, delta)
			glide(e, e.position, delta)
			var s: Variant = e.state.get("spike")
			var gone: bool = not is_instance_valid(s)
			if not gone:
				_hand(e, h, (s as IdolSpike).tip() + Vector2(sin(e.clock * 40.0) * 5.0, hand_radius * 0.35 - absf(sin(e.clock * 7.0)) * 10.0), 14.0, delta, 1.0)
			if t <= 0.0 or gone:
				_let_go(e)
				combat.add_shake(5.0)
				rest(e)
		&"open":  # a hand either side of you
			_float(e, combat, delta, 0.5)
			e.tell = clampf(1.0 - t / clap_tell, 0.001, 1.0)
			if e.tell < 0.75:
				e.state.over = p
			for i: int in hands():
				_hand(e, i, (e.state.over as Vector2) + Vector2(_side(i) * clap_reach, 0).rotated(_axis(i / 2)), 8.0, delta)
			if t <= 0.0:
				e.tell = 0.0
				go(e, &"clap", 1.5)
		&"clap":
			var pts: PackedVector2Array = e.parts
			var mid: Vector2 = e.state.over
			for i: int in hands():
				var far: float = hand_radius * (0.6 + 0.35 * (hands_at.size() - 1))
				pts[i] = pts[i].move_toward(mid + Vector2(_side(i) * far, 0).rotated(_axis(i / 2)), clap_speed * delta)
			e.parts = pts
			for i: int in hands():
				var on: IdolSpike = _caught(e, i)
				if on != null:
					_stick(e, combat, i, on)
					return
			var j: int = _pair(e) * 2
			if pts[j].distance_to(pts[j + 1]) < hand_radius * (1.3 + 0.7 * (hands_at.size() - 1)) or t <= 0.0:
				FoeKit.ring(e, shot, clap_shots, shot_speed * 0.85, randf() * TAU, mid - e.position)
				combat.fx.ring(mid, 150.0, e.def.color)
				combat.add_shake(8.0)
				Sfx.play(&"beast_shockwave", mid)
				go(e, &"held", 0.45)
		&"held":
			if t <= 0.0:
				rest(e)
		&"bellow":  # no hands: out of its mouth, a fan at you and then a ring
			_float(e, combat, delta, 0.8)
			e.tell = clampf(1.0 - t / bellow_every, 0.001, 1.0)
			if t <= 0.0:
				var mouth: Vector2 = Vector2(0, e.def.radius * 0.7)
				if int(e.state.n) % 2 == 0:
					FoeKit.fan(e, shot, bellow_shots, 1.5, shot_speed, (p - e.position - mouth).normalized(), mouth)
				else:
					FoeKit.ring(e, shot, bellow_shots * 2, shot_speed * 0.8, randf() * TAU, mouth)
				combat.add_shake(3.0)
				e.state.n -= 1
				e.state.t = bellow_every * (rage if angry(e) else 1.0)
				if e.state.n <= 0:
					rest(e)
		&"fingers":  # one hand, then the other: five fingers, five shots
			_float(e, combat, delta, 0.5)
			var left: PackedInt32Array = hands_left(e)
			if left.is_empty():
				rest(e)
				return
			var i: int = left[int(e.state.n) % left.size()]
			for k: int in hands():
				_hand(e, k, home_of(e, k) + (Vector2(0, -60) if k == i else Vector2.ZERO), 7.0, delta)
			e.state.hand = i
			e.tell = clampf(1.0 - t / volley_every, 0.001, 1.0)
			if t <= 0.0:
				var from: Vector2 = e.parts[i]
				var dir: Vector2 = (p - from).normalized()
				FoeKit.fan(e, shot, 5, 0.85, shot_speed, dir, from + dir * hand_radius - e.position)
				e.state.n -= 1
				e.state.t = volley_every * (rage if angry(e) else 1.0)
				if e.state.n <= 0:
					rest(e)


## Off the spike it was stuck on.
func _let_go(e: Enemy) -> void:
	var s: Variant = e.state.get("spike")
	if is_instance_valid(s):
		(s as IdolSpike).hold(false)
	e.state.erase("spike")
	e.state.stun = 0.0


## The fist is down: shots out along the ground both ways, and a few up.
func _landed(e: Enemy, combat: Combat, foot: Vector2) -> void:
	var from: Vector2 = foot + Vector2(0, -16) - e.position
	for s: float in [-1.0, 1.0]:
		for i: int in 3:
			e.shoot(shot, Vector2(s * shot_speed * (0.8 + 0.35 * i), 0), from + Vector2(s * hand_radius, 0))
	FoeKit.fan(e, shot, slam_shots, 2.4, shot_speed * 0.8, Vector2.UP, from + Vector2(0, -hand_radius))
	FoeKit.dirt(combat, foot + Vector2(0, -6), Vector2.UP, 18, 1.6)
	combat.fx.ring(foot, 130.0, e.def.color)
	combat.add_shake(9.0)
	Sfx.play(&"beast_shockwave", foot)


func died(e: Enemy, combat: Combat) -> void:
	for i: int in hands_left(e):
		var p: Vector2 = e.parts[i]
		combat.fx.ring(p, hand_radius * 1.6, e.def.color)
		combat.fx.sparks(p, e.def.color, 12, 1.4)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	if not e.state.has("fist"):
		return true
	var gold: Color = Color("#f2b632")
	_mask(e, col, gold, t)
	var mode: StringName = e.state.mode
	for i: int in hands_left(e):
		var tells: bool = e.tell > 0.0 and (mode == &"open" or i == int(e.state.hand))
		var c: Color = FoeKit.blink(col, e.tell) if tells and mode != &"fingers" else col
		if (e.state.pieces[i] as Enemy).flash > 0.0:
			c = Color.WHITE
		var turn: float = 0.0
		if mode in [&"open", &"clap", &"held"]:
			turn = -_side(i) * PI / 2.0 + _axis(i / 2)  # palms in
		_draw_hand(e, e.parts[i] - e.position, _side(i), turn, e.state.fist[i], c, gold if not (tells and mode == &"fingers") else gold.lerp(Color.WHITE, e.tell))
	e.draw_set_transform(Vector2.ZERO)
	FoeKit.dizzy(e, e.def.radius * 1.5, t)
	if mode == &"raise":  # where it will come down
		var at: Vector2 = e.parts[int(e.state.hand)] - e.position
		e.draw_line(at + Vector2(0, hand_radius), at + Vector2(0, hand_radius + 700.0 * e.tell), Color(gold, 0.45 * e.tell), 10.0)
	return true


func _mask(e: Enemy, col: Color, gold: Color, t: float) -> void:
	var r: float = e.def.radius
	var dark: Color = col.darkened(0.35)
	for i: int in 7:  # the crown
		var a: float = -PI / 2.0 + (i - 3) * 0.36
		var d: Vector2 = Vector2.from_angle(a)
		var n: Vector2 = d.orthogonal() * r * 0.17
		FoeKit.poly(e, [d * r * 0.75 - n, d * r * (1.62 if i % 2 == 1 else 1.38), d * r * 0.75 + n], gold if i % 2 == 1 else dark, 4.0)
	for s: float in [-1.0, 1.0]:  # ears
		FoeKit.poly(e, [Vector2(s * r * 0.8, -r * 0.35), Vector2(s * r * 1.2, -r * 0.2), Vector2(s * r * 1.15, r * 0.4), Vector2(s * r * 0.75, r * 0.35)], dark, 4.0)
		FoeKit.disc(e, Vector2(s * r * 1.05, r * 0.55), r * 0.14, gold, 4.0)
	FoeKit.poly(e, [Vector2(-r * 0.62, -r * 0.92), Vector2(r * 0.62, -r * 0.92), Vector2(r * 0.95, -r * 0.45), Vector2(r * 0.86, r * 0.5),
		Vector2(r * 0.42, r * 1.15), Vector2(-r * 0.42, r * 1.15), Vector2(-r * 0.86, r * 0.5), Vector2(-r * 0.95, -r * 0.45)], col, 6.0)
	var look: Vector2 = ((Combat.current.player.position if Combat.current != null else e.position) - e.position).limit_length(1.0)
	for s: float in [-1.0, 1.0]:
		FoeKit.poly(e, [Vector2(s * r * 0.12, -r * 0.42), Vector2(s * r * 0.82, -r * 0.62), Vector2(s * r * 0.78, -r * 0.42), Vector2(s * r * 0.14, -r * 0.2)], dark, 4.0)
		e.draw_colored_polygon([Vector2(s * r * 0.18, -r * 0.12), Vector2(s * r * 0.7, -r * 0.3), Vector2(s * r * 0.62, r * 0.08), Vector2(s * r * 0.3, r * 0.12)], FoeKit.INK)
		e.draw_circle(Vector2(s * r * 0.44, -r * 0.08) + look * r * 0.09, r * (0.09 + 0.05 * e.tell), gold.lerp(Color.WHITE, e.tell))
		e.draw_line(Vector2(s * r * 0.84, r * 0.2), Vector2(s * r * 0.5, r * 0.32), gold, 8.0)
	FoeKit.poly(e, [Vector2(-r * 0.1, -r * 0.3), Vector2(r * 0.1, -r * 0.3), Vector2(r * 0.22, r * 0.34), Vector2(-r * 0.22, r * 0.34)], dark, 4.0)
	var gape: float = r * (0.16 + 0.16 * e.tell + 0.02 * sin(t * 3.0))
	var lips: PackedVector2Array = [Vector2(-r * 0.46, r * 0.5), Vector2(r * 0.46, r * 0.5), Vector2(r * 0.34, r * 0.56 + gape), Vector2(-r * 0.34, r * 0.56 + gape)]
	e.draw_colored_polygon(lips, FoeKit.INK)
	for i: int in 4:
		var x: float = (i - 1.5) * r * 0.2
		e.draw_rect(Rect2(x - r * 0.07, r * 0.5, r * 0.14, r * 0.11), FoeKit.CREAM)
	if angry(e):  # cracked
		e.draw_polyline([Vector2(-r * 0.3, -r * 0.92), Vector2(-r * 0.12, -r * 0.62), Vector2(-r * 0.34, -r * 0.4), Vector2(-r * 0.2, 0), Vector2(-r * 0.55, r * 0.35), Vector2(-r * 0.5, r * 0.95)], FoeKit.INK, 7.0)
		e.draw_polyline([Vector2(-r * 0.34, -r * 0.4), Vector2(-r * 0.7, -r * 0.35), Vector2(-r * 0.92, -r * 0.1)], FoeKit.INK, 5.0)


## A hand, fingers down (turned by `turn`), closing as `fist` goes to 1. `s`: which side its thumb is on.
func _draw_hand(e: Enemy, q: Vector2, s: float, turn: float, fist: float, col: Color, tips: Color) -> void:
	var r: float = hand_radius
	e.draw_set_transform(q, turn)
	FoeKit.poly(e, [Vector2(-r * 0.5, -r * 1.25), Vector2(r * 0.5, -r * 1.25), Vector2(r * 0.62, -r * 0.85), Vector2(-r * 0.62, -r * 0.85)], tips, 4.0)  # a cuff
	var long: float = lerpf(1.0, 0.42, fist)
	for i: int in 4:
		var x: float = (i - 1.5) * r * 0.42
		var end: float = r * (0.45 + (0.95 if i == 1 or i == 2 else 0.75) * long)
		FoeKit.poly(e, [Vector2(x - r * 0.18, r * 0.2), Vector2(x + r * 0.18, r * 0.2), Vector2(x + r * 0.17, end), Vector2(x, end + r * 0.14), Vector2(x - r * 0.17, end)], col.darkened(0.12), 4.0)
		e.draw_circle(Vector2(x, end - r * 0.04), r * 0.1, tips)
	var side: float = -s  # thumbs on the inside
	FoeKit.poly(e, [Vector2(side * r * 0.6, -r * 0.5), Vector2(side * r * lerpf(1.25, 0.9, fist), r * 0.1), Vector2(side * r * lerpf(1.2, 0.55, fist), r * 0.5), Vector2(side * r * 0.6, r * 0.25)], col.darkened(0.12), 4.0)
	FoeKit.poly(e, [Vector2(-r * 0.7, -r * 0.9), Vector2(r * 0.7, -r * 0.9), Vector2(r * 0.88, r * 0.1), Vector2(r * 0.75, r * 0.45), Vector2(-r * 0.75, r * 0.45), Vector2(-r * 0.88, r * 0.1)], col, 5.0)
	FoeKit.disc(e, Vector2(0, -r * 0.2), r * 0.26, tips, 4.0)
