@tool
class_name AnvilBrain
extends EnemyBrain
## A lump of iron. It flies up over you and drops; where it lands, spikes run out along the ground both
## ways. Then it's stuck for a moment with its eye open, and anything hurts it. The rest of the time
## only a Beast attack gets in, and that cracks it for good.

@export_range(0, 5, 0.1, "suffix:s") var stun: float = 1.8
## Flies this high over you.
@export_range(0, 1000, 10, "suffix:px") var above: float = 270.0
@export_group("Drop")
@export_range(0, 20, 0.1, "suffix:s") var every: float = 1.6
@export_range(0, 5, 0.05, "suffix:s") var wind_up: float = 0.6
@export_range(0, 4000, 10, "suffix:px/s") var drop_speed: float = 1350.0
## Gives up this far down if there's no ground.
@export_range(0, 3000, 10, "suffix:px") var farthest: float = 900.0
@export_range(0, 10, 0.1, "suffix:s") var stuck: float = 1.7
@export_group("Spikes")
@export_range(0, 2000, 10, "suffix:px/s") var run_speed: float = 460.0
@export_range(0, 2000, 10, "suffix:px") var run: float = 480.0
@export_range(1, 500, 5, "suffix:px") var height: float = 105.0
const STEP: float = 34.0  ## from one spike to the next
const STANDS: float = 0.55  ## how long each stays up


func guard(e: Enemy, dmg: float, n: Vector2, source: HitSource, _status: bool) -> float:
	if float(e.state.get("stuck", 0.0)) > 0.0 and (source == null or not source.breaks_shields):
		return dmg
	return FoeKit.shielded(e, dmg, n, source, stun)


func draw_reach() -> float:
	return maxf(run + 60.0, farthest)


## Where the next spike comes up, `way` (±1) along the ground from `at`. NAN: a wall or a drop.
static func next_spike(solids: Solids, at: Vector2, way: float) -> Vector2:
	var p: Vector2 = at + Vector2(way * STEP, 0)
	var y: float = FoeKit.floor_y(solids, p - Vector2(0, 2), 60.0)
	return Vector2(p.x, y)


func think(e: Enemy, combat: Combat, delta: float) -> void:
	_spikes(e, combat, delta)
	if FoeKit.stunned(e, delta):
		Motions.brake(e, 6.0, delta)
		e.tell = 0.0
		e.state.erase("from")
		e.state.stuck = 0.0
		e.fire = wind_up + 0.6
		return
	if float(e.state.get("stuck", 0.0)) > 0.0:
		e.state.stuck -= delta
		e.vel = Vector2.ZERO
		if e.state.stuck <= 0.0:
			e.fire = every
			e.vel = Vector2(0, -speed)
		return
	if e.state.has("from"):
		_fall(e, combat, delta)
		return
	var to: Vector2 = combat.player.position - e.position
	if (to.length() > sight or e.confused()) and e.tell <= 0.0:
		Motions.go_home(e, speed, 2.0, delta)
		Motions.cap(e, speed, 1.0)
		e.fire = maxf(e.fire, wind_up)
		return
	e.fire -= delta
	var over: bool = absf(to.x) < e.def.radius * 0.7 and to.y > e.def.radius * 1.5
	if e.fire < wind_up and (e.tell > 0.0 or over):
		if e.tell <= 0.0:
			e.fire = wind_up
			e.state.depth = _depth(e)
		e.tell = clampf(1.0 - e.fire / wind_up, 0.001, 1.0)
		Motions.brake(e, 8.0, delta)
		if e.fire <= 0.0:
			e.tell = 0.0
			e.state.from = e.position.y
		return
	e.fire = maxf(e.fire, wind_up * 0.5)
	# to over your head, round you rather than through you
	var spot: Vector2 = Vector2(combat.player.velocity.x * 0.25, -above)
	if to.y < e.def.radius * 2.0 and absf(to.x) < above * 0.7:
		spot.x = -signf(to.x + 0.01) * above * 0.9
	var way: Vector2 = to + spot
	e.vel += way.limit_length(120.0) / 120.0 * speed * 5.0 * delta
	Motions.separate(e, combat.enemies, e.def.radius * 5.0, 900.0, delta)
	Motions.cap(e, speed, 1.0)


## How far down its feet land.
func _depth(e: Enemy) -> float:
	var solids: Solids = FoeKit.solids_of(e)
	var d: float = farthest
	for x: float in [-0.6, 0.0, 0.6]:
		d = minf(d, FoeKit.beam_length(solids, e.position + Vector2(x * e.def.radius, e.def.radius * 0.5), Vector2.DOWN, farthest))
	return d


func _fall(e: Enemy, combat: Combat, delta: float) -> void:
	var solids: Solids = FoeKit.solids_of(e)
	e.vel = Vector2(0, drop_speed)
	var ground: float = NAN
	for x: float in [0.0, -0.6, 0.6]:
		var y: float = FoeKit.floor_y(solids, e.position + Vector2(x * e.def.radius, 0), e.def.radius + drop_speed * delta + 6.0) if solids != null else NAN
		if not is_nan(y) and (is_nan(ground) or y < ground):
			ground = y
	var room: Area = Area.current(e)
	var bottom: bool = room != null and e.position.y > room.size.y - e.def.radius * 1.2
	if is_nan(ground):
		if bottom or e.position.y - float(e.state.from) > farthest:  # nothing there: it only stops
			e.state.erase("from")
			e.state.stuck = stuck * 0.6
			e.vel = Vector2.ZERO
		return
	e.state.erase("from")
	e.state.stuck = stuck
	e.vel = Vector2.ZERO
	var at: Vector2 = Vector2(e.position.x, ground)
	var runs: Array = e.state.get("runs", [])
	for way: float in [-1.0, 1.0]:
		runs.append({ "at": at, "way": way, "gone": 0.0, "t": 0.0 })
	e.state.runs = runs
	combat.fx.sparks(at, e.def.color, 8, 1.4)
	FoeKit.dirt(combat, at, Vector2.UP, 14, 1.4)
	combat.add_shake(9.0)
	Sfx.play(&"beast_shockwave", at)


## The spikes that are up ([foot, seconds up]), and the two ends still running.
func _spikes(e: Enemy, combat: Combat, delta: float) -> void:
	var solids: Solids = FoeKit.solids_of(e)
	var spikes: Array = e.state.get("spikes", [])
	var runs: Array = e.state.get("runs", [])
	for i: int in range(runs.size() - 1, -1, -1):
		var w: Dictionary = runs[i]
		w.t += delta
		while w.t >= STEP / run_speed:
			w.t -= STEP / run_speed
			w.gone += STEP
			var p: Vector2 = next_spike(solids, w.at, w.way) if solids != null else Vector2(NAN, NAN)
			if is_nan(p.y) or w.gone > run:
				runs.remove_at(i)
				break
			w.at = p
			spikes.append([p, 0.0])
	for i: int in range(spikes.size() - 1, -1, -1):
		spikes[i][1] += delta
		if spikes[i][1] >= STANDS:
			spikes.remove_at(i)
		elif spikes[i][1] < STANDS * 0.7:
			FoeKit.hurt_line(combat, spikes[i][0], (spikes[i][0] as Vector2) - Vector2(0, height * _up(spikes[i][1]) * 0.85), 7.0)
	e.state.spikes = spikes


static func _up(t: float) -> float:
	return smoothstep(0.0, 0.08, t) * smoothstep(STANDS, STANDS * 0.7, t)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	for s: Array in e.state.get("spikes", []):
		var foot: Vector2 = (s[0] as Vector2) - e.position + Vector2(0, 6)
		var h: float = height * _up(s[1]) + 7.0
		var lean: float = 8.0 * sin((s[0] as Vector2).x)
		FoeKit.poly(e, [foot + Vector2(-15, 0), foot + Vector2(lean, -h), foot + Vector2(15, 0)], e.def.color.lightened(0.25), 4.0)
		e.draw_line(foot + Vector2(-5, -h * 0.12), foot + Vector2(lean, -h * 0.8), FoeKit.CREAM, 3.0)
	if e.tell > 0.0:  # where it'll fall
		var deep: float = e.state.get("depth", farthest)
		e.draw_rect(Rect2(-r * 0.9, 0, r * 1.8, deep + r * 0.5), Color(e.def.color, 0.08 + 0.2 * e.tell))
		for s: float in [-1.0, 1.0]:
			e.draw_line(Vector2(s * r * 0.9, 0), Vector2(s * r * 0.9, deep + r * 0.5), Color(FoeKit.CREAM, 0.3 + 0.5 * e.tell), 3.0)
	var hit: float = clampf(float(e.state.get("block", 0.0)) / 0.12, 0.0, 1.0)
	var open: bool = float(e.state.get("stuck", 0.0)) > 0.0
	var broken: bool = e.state.get("broken", false)
	var iron: Color = FoeKit.blink(col.lerp(Color.WHITE, hit), e.tell)
	var shake: Vector2 = Vector2(sin(t * 70.0) * 3.0 * e.tell, -e.tell * r * 0.25)
	if open and float(e.state.stuck) < 0.4:  # working itself loose
		shake.x = sin(t * 60.0) * 3.0
	e.draw_set_transform(shake)
	if e.state.has("from"):
		for i: int in 3:
			var x: float = (i - 1) * r * 0.7
			e.draw_line(Vector2(x, -r * 1.2), Vector2(x, -r * (2.2 + 0.5 * absf(sin(t * 40.0 + i)))), FoeKit.CREAM, 5.0)
	FoeKit.poly(e, [Vector2(-r * 0.42, -r * 0.3), Vector2(r * 0.42, -r * 0.3), Vector2(r * 0.36, r * 0.35), Vector2(r * 0.9, r * 0.62), Vector2(r * 0.9, r * 1.02), Vector2(-r * 0.9, r * 1.02), Vector2(-r * 0.9, r * 0.62), Vector2(-r * 0.36, r * 0.35)],
		iron.darkened(0.2), 4.0)  # waist and foot
	FoeKit.poly(e, [Vector2(-r * 1.45, -r * 0.82), Vector2(r * 1.1, -r * 0.95), Vector2(r * 1.1, -r * 0.35), Vector2(r * 0.55, -r * 0.05), Vector2(-r * 0.55, -r * 0.05), Vector2(-r * 0.85, -r * 0.45)],
		iron, 4.0)  # the top, with its horn
	e.draw_line(Vector2(-r * 1.1, -r * 0.7), Vector2(r * 0.98, -r * 0.8), col.lightened(0.45), 4.0)
	if broken:  # cracks
		for s: float in [-1.0, 1.0]:
			e.draw_polyline([Vector2(s * r * 0.8, -r * 0.88), Vector2(s * r * 0.55, -r * 0.55), Vector2(s * r * 0.75, -r * 0.35), Vector2(s * r * 0.4, -r * 0.08)], FoeKit.INK, 4.0)
	if open or broken:
		FoeKit.eye(e, Vector2(0, r * 0.08), r * 0.36, e.aim if broken else Vector2.UP)
	else:  # shut
		FoeKit.disc(e, Vector2(0, r * 0.08), r * 0.32, iron.darkened(0.35), 4.0)
		e.draw_line(Vector2(-r * 0.3, r * 0.1), Vector2(r * 0.3, r * 0.1), FoeKit.INK, 5.0)
	e.draw_set_transform(Vector2.ZERO)
	FoeKit.dizzy(e, r * 1.2, t)
	return true
