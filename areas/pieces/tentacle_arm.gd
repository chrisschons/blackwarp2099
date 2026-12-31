@tool
class_name TentacleArm
extends Node2D
## A live tentacle: rooted where it's placed, growing out along its own +X (turn the node to aim the
## root), its tip going after something. Unlike InkTendril (a mesh built once, swayed by a shader),
## every joint is worked out each frame, so it can reach, coil, lunge and be shot.
##
## After Smitner Studio's Tentacle Arm showcase (MIT, see tools/tentacle_demo/), but solved by how much
## each joint turns instead of where it is: the turns are evened out along the arm and it reaches by
## bending a little everywhere, so it can't fold or kink. The solver runs at a fixed rate and the
## drawing eases between its steps, so it moves the same at any frame rate. The wave is laid over that.
##
## Everything in it is in the arm's own space. Eyes are the game's own (game/eye.gd).

## What it's after. PLAYER: sizes you up and lunges. MOUSE: the tip follows the cursor (the showcase).
## NOBODY: sways about. `target_node` beats all three.
enum After { PLAYER, MOUSE, NOBODY }
enum Mood { IDLE, REACH, WIND_UP, STRIKE, RECOIL, GONE }

const SHADER: Shader = preload("res://fx/tentacle.gdshader")
## Floats per bead in the MultiMesh: the 2D transform, colour, custom data.
const STRIDE: int = 16
## The bend limit at the root, as a share of max_bend (all of it from 45% along).
const ROOT_STIFF: float = 0.3
## Seconds per step of the solver, and the most steps one frame may take (a hitch slows it instead).
const TICK: float = 1.0 / 60.0
const MAX_TICKS: int = 3
## How much of the way to its neighbours' average each joint's turn goes, twice a solve.
const EVEN_OUT: float = 0.5
## The share of its bend an arm keeps each solve: it always wants to be straighter, so curls undo.
const KEEP_BEND: float = 0.94
## The most one pass may turn a joint, as a share of its limit: a big change is spread over steps.
const PASS_TURN: float = 0.35
## It straightens faster the further its tip is left behind (share of the length): an arm wound up in
## a loop opens instead of holding until it snaps. KEEP_LEAST: the most that can take off in a solve.
## (Much stronger, and it fights the reaching: the arm shakes.)
const UNCOIL: float = 0.2
const KEEP_LEAST: float = 0.9
## The furthest any joint may go in one solve, as a share of the length: a coil unrolls, never flicks
## open. (A lunge's top speed is under it.)
const MOST_STEP: float = 0.08
const GROW_TIME: float = 1.5
const SHRINK_TIME: float = 0.35

@export var def: TentacleDef:
	set(v):
		if def != null and def.changed.is_connected(_restyle):
			def.changed.disconnect(_restyle)
		def = v
		if def != null:
			def.changed.connect(_restyle)
		_restyle()
@export var after: After = After.PLAYER
## Follows this node instead (drag it about in the editor and the arm follows).
@export var target_node: Node2D
## Its own timing, so arms sharing a def don't move together.
@export var seed: int = 1

@export_group("Eyes")
## How many eyes it starts with; they fill in from the tip end down, on alternate sides.
@export_range(0, 12, 1) var eyes: int = 0:
	set(v):
		eyes = v
		if is_node_ready():
			_set_eyes(eyes)
@export var eye_def: EyeDef = preload("res://content/eyes/basic.tres")
## An eye's radius as a share of the arm's there, and how far it sits off the middle.
@export_range(0.2, 3, 0.05) var eye_size: float = 0.95
@export_range(0, 2, 0.05) var eye_out: float = 0.45
## Joints between two eyes.
@export_range(1, 20, 1) var eye_gap: int = 3
@export_tool_button("Add eye", "Add") var add_button: Callable = func() -> void: eyes += 1
@export_tool_button("Remove eye", "Remove") var remove_button: Callable = func() -> void: eyes = maxi(0, eyes - 1)

var mood: Mood = Mood.IDLE
## What the last step cost (µs), solving and drawing.
var cost_usec: int = 0

var _pose: PackedVector2Array = PackedVector2Array()  ## the solved joints
var _was: PackedVector2Array = PackedVector2Array()  ## last step's, for momentum and the drawing
var _left: float = 0.0  ## time not stepped yet
var _side: float = 1.0  ## the side its tip rears back or curls up on (1: +Y): the way it already bends
var _wave_k: float = 1.0  ## the wave's size in this mood, eased
var _shown: PackedVector2Array = PackedVector2Array()  ## the pose with the wave on
var _tip: Vector2 = Vector2.ZERO
var _tip_vel: Vector2 = Vector2.ZERO
var _seen: Variant = null  ## its target this frame (own space), or null
var _t: float = 0.0
var _wave_t: float = 0.0
var _mood_t: float = 0.0  ## seconds in this mood
var _watched: float = 0.0  ## seconds it's been interested
var _bored: float = 0.0
var _strike_in: float = 0.0
var _strike_at: Vector2 = Vector2.ZERO
var _struck: bool = false
var _hurt: float = 0.0
var _last_hp: float = 0.0
var _grow: float = 1.0
var _eyes: Array[Dictionary] = []  ## { node: Eye, joint: int, side: float }
var _mesh: MultiMesh
var _buffer: PackedFloat32Array = PackedFloat32Array()
var _body: MultiMeshInstance2D
var _shadow: MultiMeshInstance2D
var _mat: ShaderMaterial
var _shadow_mat: ShaderMaterial
var _hit: TentacleTarget
var _flash: float = 0.0
## The cursor (world), asked for once a frame for every arm: the system call isn't free.
static var _mouse_frame: int = -1
static var _mouse_at: Vector2 = Vector2.ZERO


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # (it moves in _process)
	_t = float(seed) * 7.31
	_wave_t = _t
	_build()
	_restyle()
	_set_eyes(eyes)
	if Engine.is_editor_hint() or def == null:
		return
	_strike_in = def.strike_every * (0.6 + 0.8 * fposmod(sin(float(seed) * 12.9) * 43758.5, 1.0))
	_make_target.call_deferred()


func _exit_tree() -> void:
	if _hit != null and is_instance_valid(_hit):
		_hit.queue_free()
	_hit = null


# ---------------- the solver (static, tested in tests/test_tentacle_arm.gd) ----------------

## A straight arm of `n` links out along +X.
static func straight(n: int, link: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for i: int in n + 1:
		out.append(Vector2(link * i, 0.0))
	return out


## The unit direction from a to b, `fallback` when they're on the same spot.
static func dir_to(a: Vector2, b: Vector2, fallback: Vector2) -> Vector2:
	var d: Vector2 = b - a
	var l: float = d.length()
	return d / l if l > 0.0001 else fallback


## The joints bent so the tip goes to `goal`, the root at the origin leaving along +X. First every
## joint's turn evens out with its neighbours' and eases a little straighter, then `iterations` + 1
## passes each add the smallest set of turns that brings the tip there (damped least squares). No joint
## turns more than max_bend (radians, less by the root, so it stands up out of its hole), and every link
## is `link` long. It may take a few calls to get there: it carries on from the last pose.
static func solve(joints: PackedVector2Array, goal: Vector2, link: float, iterations: int,
		max_bend: float) -> PackedVector2Array:
	var j: PackedVector2Array = joints.duplicate()
	var n: int = j.size() - 1
	goal = goal.limit_length(link * n * 0.995)
	var turns: PackedFloat32Array = PackedFloat32Array()
	var most: PackedFloat32Array = PackedFloat32Array()
	turns.resize(n)
	most.resize(n)
	var d: Vector2 = Vector2.RIGHT
	for i: int in n:
		most[i] = max_bend * lerpf(ROOT_STIFF, 1.0, smoothstep(0.0, 0.45, float(i + 1) / n))
		var to: Vector2 = dir_to(j[i], j[i + 1], d)
		turns[i] = clampf(d.angle_to(to), -most[i], most[i])
		d = to
	for _k: int in 2:
		var before: float = turns[0]
		for i: int in n:
			var here: float = turns[i]
			var next: float = turns[i + 1] if i + 1 < n else here
			turns[i] = lerpf(here, (before + next) * 0.5, EVEN_OUT)
			before = here
	var began: PackedFloat32Array = turns.duplicate()
	var keep: float = maxf(KEEP_LEAST, KEEP_BEND - UNCOIL * goal.distance_to(j[n]) / (link * n))
	for i: int in n:
		turns[i] = clampf(turns[i] * keep, -most[i], most[i])
	_lay_out(j, turns, link)
	for _k: int in iterations + 1:
		# Turning joint i moves the tip at right angles to the line between them. The turns wanted are
		# weights × those moves × one vector for the whole arm, so they change smoothly along it.
		var tip: Vector2 = j[n]
		var xx: float = link * link
		var yy: float = xx
		var xy: float = 0.0
		for i: int in n:
			var m: Vector2 = tip - j[i]
			var give: float = most[i] / max_bend
			xx += give * m.y * m.y
			yy += give * m.x * m.x
			xy -= give * m.x * m.y
		var err: Vector2 = goal - tip
		var det: float = xx * yy - xy * xy
		var pull: Vector2 = Vector2(yy * err.x - xy * err.y, xx * err.y - xy * err.x) / det
		var worst: float = 1.0
		for i: int in n:
			var m: Vector2 = tip - j[i]
			worst = maxf(worst, absf(pull.y * m.x - pull.x * m.y) / (max_bend * PASS_TURN))
		for i: int in n:
			var m: Vector2 = tip - j[i]
			turns[i] = clampf(turns[i] + (pull.y * m.x - pull.x * m.y) * most[i] / max_bend / worst, -most[i], most[i])
		_lay_out(j, turns, link)
	for _k: int in 3:  # (turning back a share of the way is only roughly that share of the distance)
		var furthest: float = 0.0
		for i: int in range(1, n + 1):
			furthest = maxf(furthest, j[i].distance_to(joints[i]))
		var share: float = link * n * MOST_STEP / maxf(furthest, 0.001)
		if share >= 1.0:
			break
		for i: int in n:
			turns[i] = lerpf(began[i], turns[i], share)
		_lay_out(j, turns, link)
	return j


## The joints from their turns, out from the root.
static func _lay_out(j: PackedVector2Array, turns: PackedFloat32Array, link: float) -> void:
	j[0] = Vector2.ZERO
	var a: float = 0.0
	for i: int in turns.size():
		a += turns[i]
		j[i + 1] = j[i] + Vector2.from_angle(a) * link


## The joints with a travelling wave laid across them: none at the root or the tip, most in the
## middle. Each link leans by the wave's slope there, so the lengths hold and a tight bend can't fold.
static func waved(joints: PackedVector2Array, size: float, count: float, phase: float, link: float) -> PackedVector2Array:
	if size <= 0.0:
		return joints
	var n: int = joints.size() - 1
	var moved: PackedVector2Array = joints.duplicate()
	var before: float = 0.0
	var d: Vector2 = Vector2.RIGHT
	for i: int in range(1, n + 1):
		var u: float = float(i) / n
		var off: float = sin(u * count * TAU - phase) * size * sin(PI * u)
		d = dir_to(joints[i - 1], joints[i], d)
		moved[i] = moved[i - 1] + d.rotated(-atan2(off - before, link)) * link
		before = off
	return moved


## The joints with the tip's own ripple on: each link leans up to `most` (radians) at the tip, less and
## less toward the root, so the end keeps changing direction.
static func wiggled(joints: PackedVector2Array, most: float, count: float, phase: float) -> PackedVector2Array:
	if most <= 0.0:
		return joints
	var n: int = joints.size() - 1
	var moved: PackedVector2Array = joints.duplicate()
	for i: int in range(1, n + 1):
		var u: float = float(i) / n
		var lean: float = most * pow(u, 1.3) * sin(u * count * TAU - phase)
		moved[i] = moved[i - 1] + (joints[i] - joints[i - 1]).rotated(lean)
	return moved


## The radius at u (0 root, 1 tip): the taper, and over it the arm's own swells and pinches.
static func radius_at(u: float, d: TentacleDef, arm_seed: int = 0) -> float:
	u = clampf(u, 0.0, 1.0)
	var r: float = lerpf(d.radius_tip, d.radius_root, pow(1.0 - u, d.taper))
	if d.vary > 0.0:
		r *= 1.0 + d.vary * swell_at(u * d.vary_count, arm_seed)
	return maxf(r, 1.0)


## Uneven width at x (in swells): −1 pinched to 1 swollen, smooth between. Swells and pinches take
## turns, each its own size, so it never evens out into a taper or repeats like a wave.
static func swell_at(x: float, arm_seed: int) -> float:
	var k: int = floori(x)
	return lerpf(_swell(k, arm_seed), _swell(k + 1, arm_seed), smoothstep(0.0, 1.0, x - k))


static func _swell(k: int, arm_seed: int) -> float:
	var size: float = 0.35 + 0.65 * fposmod(sin(k * 127.1 + arm_seed * 311.7) * 43758.5453, 1.0)
	return size if (k + arm_seed) % 2 == 0 else -size


## The first free joint for another eye, from the tip end down, `gap` from every one taken; -1: full.
static func free_joint(taken: PackedInt32Array, joints: int, gap: int) -> int:
	for at: int in range(joints - 3, 3, -1):
		var ok: bool = true
		for t: int in taken:
			if absi(at - t) < gap:
				ok = false
				break
		if ok:
			return at
	return -1


# ---------------- each frame ----------------

func _process(delta: float) -> void:
	if def == null or _mesh == null:
		return
	if not Engine.is_editor_hint() and Combat.frozen():
		return
	var t0: int = Time.get_ticks_usec()
	step(delta)
	_place_eyes()
	_fill()
	_feed_target()
	cost_usec = Time.get_ticks_usec() - t0


## Everything that moves, `delta` on: the solver in fixed steps, then the pose between its last two.
func step(delta: float) -> void:
	delta = minf(delta, TICK * MAX_TICKS)
	_take_hits(delta)
	_seen = _find_target()  # (once a frame: asking for the mouse isn't free)
	_left += delta
	if _pose.size() != def.joints + 1:
		_pose = straight(def.joints, _link())
		_was = _pose.duplicate()
		_tip = _pose[def.joints]
	while _left >= TICK:
		_left -= TICK
		_tick(_seen)
	var k: float = 1.0
	match mood:
		Mood.STRIKE:
			k = 0.25
		Mood.RECOIL:
			k = 1.6
	_wave_k = lerpf(_wave_k, k, 1.0 - exp(-12.0 * delta))
	_wave_t += delta * def.wave_speed * (2.5 if mood == Mood.RECOIL else 1.0)
	var between: PackedVector2Array = _was.duplicate()
	for i: int in between.size():
		between[i] = _was[i].lerp(_pose[i], _left / TICK)
	_shown = waved(between, def.wave_size * _wave_k * _grow, def.wave_count, _wave_t, _link())
	# (a lunge goes straight, so the wiggle eases off with the wave)
	_shown = wiggled(_shown, deg_to_rad(def.tip_wiggle) * minf(_wave_k, 1.0) * _grow, def.tip_waves, _wave_t * 1.3)


func _link() -> float:
	return def.length * maxf(_grow, 0.02) / def.joints


## One fixed step.
func _tick(seen: Variant) -> void:
	_t += TICK
	_mood_t += TICK
	_think(TICK, seen)
	var goal: Vector2 = _goal(seen)
	# The tip: a spring with a little overshoot.
	var w: float = _speed(seen)
	_tip_vel += ((goal - _tip) * w * w - _tip_vel * 1.6 * w) * TICK
	_tip += _tip_vel * TICK
	# Momentum, then the solver.
	for i: int in range(1, _pose.size()):
		var p: Vector2 = _pose[i]
		_pose[i] = p + (p - _was[i]) * def.momentum
		_was[i] = p
	_pose = solve(_pose, _tip, _link(), def.iterations, deg_to_rad(def.max_bend))


## Where its target is (own space), or null.
func _find_target() -> Variant:
	if target_node != null and is_instance_valid(target_node):
		return to_local(target_node.global_position)
	if Engine.is_editor_hint():
		return null
	match after:
		After.MOUSE:
			if _mouse_frame != Engine.get_process_frames():
				_mouse_frame = Engine.get_process_frames()
				_mouse_at = get_global_mouse_position()
			return to_local(_mouse_at)
		After.PLAYER:
			var c: Combat = Combat.current
			if c != null and c.player != null and not c.player.dead:
				return to_local(c.player.global_position)
	return null


## It only hunts the player; anything else it just follows.
func _hunting() -> bool:
	return after == After.PLAYER and target_node == null and not Engine.is_editor_hint()


func _set_mood(m: Mood) -> void:
	if (m == Mood.WIND_UP or m == Mood.RECOIL) and _pose.size() > 2:
		# The way it already bends, so it never turns inside out; if it's straight, its own way.
		var tip: Vector2 = _pose[_pose.size() - 1]
		var bow: float = tip.cross(_pose[_pose.size() / 2])
		if absf(bow) > def.length * def.length * 0.01:
			_side = -signf(bow)
		else:
			_side = 1.0 if seed % 2 == 0 else -1.0
	mood = m
	_mood_t = 0.0


func _think(delta: float, seen: Variant) -> void:
	_bored = maxf(0.0, _bored - delta)
	if mood == Mood.GONE:
		if _mood_t < SHRINK_TIME:
			_grow = 1.0 - _mood_t / SHRINK_TIME
		elif _mood_t < def.regrow_after:
			_grow = 0.0
		else:
			_grow = smoothstep(0.0, 1.0, (_mood_t - def.regrow_after) / GROW_TIME)
			if _grow >= 1.0:
				_set_mood(Mood.IDLE)
				if _hit != null:
					_hit.revive()
					_last_hp = _hit.hp
		return
	if mood == Mood.RECOIL:
		if _mood_t >= def.recoil_time:
			_set_mood(Mood.IDLE)
		return
	if not _hunting():
		mood = Mood.IDLE
		return
	var d: float = (seen as Vector2).length() if seen != null else INF
	match mood:
		Mood.IDLE:
			if d < def.length * 1.1 and _bored <= 0.0:
				_watched = 0.0
				_set_mood(Mood.REACH)
		Mood.REACH:
			_watched += delta
			if d > def.length * 1.3 or _watched > def.interest:
				_bored = def.bored_time
				_set_mood(Mood.IDLE)
				return
			_strike_in -= delta
			if def.strike_every > 0.0 and _strike_in <= 0.0 and d < def.length * 0.95:
				_set_mood(Mood.WIND_UP)
		Mood.WIND_UP:
			_strike_at = seen if seen != null else _tip  # (locked on as it lets go)
			if _mood_t >= def.wind_up:
				_struck = false
				_set_mood(Mood.STRIKE)
		Mood.STRIKE:
			_try_strike(seen)
			if _mood_t >= def.strike_time:
				_strike_in = def.strike_every * randf_range(0.7, 1.3)
				_set_mood(Mood.REACH)


## Where the tip wants to be.
func _goal(seen: Variant) -> Vector2:
	var reach: float = def.length * _grow
	var about: Vector2 = Vector2(sin(_t * 0.7) + 0.5 * sin(_t * 1.7 + 2.0), sin(_t * 0.53 + 1.0) + 0.5 * sin(_t * 1.3)) / 1.5
	var rest: Vector2 = Vector2(0.74, 0.0) * reach + Vector2(about.x * 0.12, about.y * 0.42) * reach
	if mood == Mood.GONE or seen == null:
		return rest
	var at: Vector2 = seen
	match mood:
		Mood.REACH:
			# (you can be nearer than its standoff: it holds off in front of its root, not behind it)
			var out: float = maxf(at.length() - def.standoff, reach * 0.3)
			return (dir_to(Vector2.ZERO, at, Vector2.RIGHT) * out + about * 40.0).limit_length(reach * 0.96)
		Mood.WIND_UP:  # rears back off to one side, like a snake
			var k: float = smoothstep(0.0, 0.7, _mood_t / def.wind_up)
			var side: Vector2 = at.normalized().orthogonal() * -_side
			return (at * lerpf(0.75, 0.42, k) + side * reach * 0.24 * k).limit_length(reach * 0.96)
		Mood.STRIKE:
			return (_strike_at + _strike_at.normalized() * 50.0).limit_length(reach)
		Mood.RECOIL:  # curled up by its root
			return Vector2(reach * 0.26, _side * reach * 0.2)
	if _hunting():
		return rest
	return at.limit_length(reach)  # the mouse, or a node


func _speed(seen: Variant) -> float:
	match mood:
		Mood.STRIKE:
			return 26.0
		Mood.RECOIL, Mood.GONE:
			return 14.0
		Mood.WIND_UP:
			return maxf(def.eagerness, 7.0)
		Mood.REACH:
			return def.eagerness
	return 12.0 if seen != null and not _hunting() else 2.2


## The lunge lands if the last stretch of the arm touches the player (once a lunge).
func _try_strike(seen: Variant) -> void:
	if _struck or seen == null or def.strike_damage <= 0.0:
		return
	var p: Player = Combat.current.player
	var n: int = _shown.size() - 1
	for i: int in range(roundi(n * 0.7), n + 1):
		var r: float = radius_at(float(i) / n, def, seed) + p.radius() + 6.0
		if _shown[i].distance_to(seen) <= r:
			_struck = true
			Combat.current.hurt_player((to_global(_strike_at) - global_position).normalized(), def.strike_damage)
			return


# ---------------- being shot ----------------

## Its Enemy (TentacleTarget) goes next to it in the area, at the origin: enemies work in the area's space.
func _make_target() -> void:
	var area: Area = Area.current(self)
	if area == null or Combat.current == null or not is_inside_tree():
		return
	_hit = TentacleTarget.new()
	_hit.name = "%s target" % name
	_hit.def = TentacleTarget.def_for(def)
	_hit.position = global_position
	area.add_child(_hit)
	_last_hp = _hit.hp
	_hit.broke.connect(_sever)


func _take_hits(delta: float) -> void:
	_hurt = maxf(0.0, _hurt - delta * def.flinch_at * 0.5)
	_flash = maxf(0.0, _flash - delta * 6.0)
	if _hit == null or mood == Mood.GONE or not _hit.alive():
		return
	var lost: float = _last_hp - _hit.hp
	_last_hp = _hit.hp
	if _hit.vel != Vector2.ZERO:  # knocked: the outer joints take it, and the solver passes it along
		var push: Vector2 = (_hit.vel * 0.035).limit_length(60.0).rotated(-global_rotation)
		_hit.vel = Vector2.ZERO
		for i: int in range(1, _pose.size()):
			_pose[i] += push * (float(i) / _pose.size())
		_tip_vel += push * 8.0
	if lost <= 0.0:
		return
	_hurt += lost
	# (a small hit glints, a big one goes white: the whole arm flashing at every shot strobes)
	_flash = maxf(_flash, clampf(lost / 10.0, 0.12, 0.8))
	for e: Dictionary in _eyes:
		(e.node as Eye).hit()
	if _hurt >= def.flinch_at and mood != Mood.RECOIL:
		_hurt = 0.0
		_strike_in = maxf(_strike_in, def.strike_every * 0.6)
		_set_mood(Mood.RECOIL)


## Out of health: ink all along it, and back into its hole.
func _sever() -> void:
	var c: Combat = Combat.current
	if c != null and c.fx != null:
		for i: int in range(2, _shown.size(), 3):
			var r: float = radius_at(float(i) / (_shown.size() - 1), def, seed)
			c.fx.ink(to_global(_shown[i]), Vector2.ZERO, def.fill if def.look != TentacleDef.Look.RINGS else Fx.INK,
				4 + roundi(r * 0.3), 1.0 + r / 40.0)
	_flash = 0.0
	_set_mood(Mood.GONE)


## The target's shape follows the joints drawn.
func _feed_target() -> void:
	if _hit == null:
		return
	var n: int = _shown.size() - 1
	if mood == Mood.GONE:
		_hit.parts = PackedVector2Array()
		_hit.part_radius = PackedFloat32Array()
		return
	var at: PackedVector2Array = PackedVector2Array()
	var rs: PackedFloat32Array = PackedFloat32Array()
	var xf: Transform2D = global_transform
	for i: int in range(2, n + 1, 2):
		at.append(xf * _shown[i])
		rs.append(maxf(radius_at(float(i) / n, def, seed), def.length / def.joints * 0.8))
	_hit.parts = at
	_hit.part_radius = rs
	_hit.position = xf * _shown[roundi(n * 0.7)]  # (what homing shots go for)


# ---------------- eyes ----------------

## Adds an eye at the first free spot; false if there's no room.
func add_eye() -> bool:
	if def == null:
		return false
	var taken: PackedInt32Array = PackedInt32Array()
	for e: Dictionary in _eyes:
		taken.append(e.joint)
	var at: int = free_joint(taken, def.joints, eye_gap)
	if at < 0:
		return false
	var eye: Eye = Eye.new()
	eye.def = eye_def
	eye.fed = true
	add_child(eye, false, Node.INTERNAL_MODE_BACK)
	_eyes.append({ "node": eye, "joint": at, "side": 1.0 if _eyes.size() % 2 == 0 else -1.0 })
	return true


## Takes off the last one added; false if there are none.
func remove_eye() -> bool:
	if _eyes.is_empty():
		return false
	var e: Dictionary = _eyes.pop_back()
	(e.node as Node).queue_free()
	return true


func eye_count() -> int:
	return _eyes.size()


func _set_eyes(n: int) -> void:
	while _eyes.size() > n:
		remove_eye()
	while _eyes.size() < n:
		if not add_eye():
			break


func _place_eyes() -> void:
	if _shown.size() < 4:
		return
	var seen: Variant = _seen
	var n: int = _shown.size() - 1
	for e: Dictionary in _eyes:
		var eye: Eye = e.node
		var i: int = clampi(e.joint, 1, n - 1)
		var r: float = radius_at(float(i) / n, def, seed) * _grow
		var across: Vector2 = dir_to(_shown[i - 1], _shown[i + 1], Vector2.RIGHT).orthogonal()
		eye.visible = r > 2.0
		eye.position = _shown[i] + across * r * eye_out * float(e.side)
		eye.rotation = -global_rotation  # (upright, so the highlights all catch the same light)
		eye.scale = Vector2.ONE * maxf(r * eye_size / maxf(eye.def.radius, 1.0), 0.001)
		eye.has_target = seen != null and _bored <= 0.0
		if seen != null:
			eye.target = to_global(seen)
		eye.tell = 1.0 if mood == Mood.WIND_UP else 0.0


# ---------------- drawing ----------------

func _build() -> void:
	var quad: ArrayMesh = ArrayMesh.new()
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)])
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_mesh = MultiMesh.new()
	_mesh.transform_format = MultiMesh.TRANSFORM_2D
	_mesh.use_colors = true
	_mesh.use_custom_data = true
	_mesh.mesh = quad
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_shadow_mat = ShaderMaterial.new()
	_shadow_mat.shader = SHADER
	_shadow_mat.set_shader_parameter(&"is_shadow", true)
	_shadow = MultiMeshInstance2D.new()
	_shadow.multimesh = _mesh
	_shadow.material = _shadow_mat
	_shadow.show_behind_parent = true
	add_child(_shadow, false, Node.INTERNAL_MODE_FRONT)
	_body = MultiMeshInstance2D.new()
	_body.multimesh = _mesh
	_body.material = _mat
	add_child(_body, false, Node.INTERNAL_MODE_FRONT)


func _restyle() -> void:
	if _mesh == null or def == null:
		return
	if _mesh.instance_count != def.beads:
		_mesh.instance_count = def.beads
		_buffer = PackedFloat32Array()
		_buffer.resize(def.beads * STRIDE)
		for i: int in def.beads:  # (only the place and the two data sets change each frame)
			_buffer[i * STRIDE] = 1.0
			_buffer[i * STRIDE + 5] = 1.0
	# The beads move in the buffer, so the renderer is told how far they can reach (else it culls them).
	var far: float = def.length + def.radius_root * 2.0 + 200.0
	for n: MultiMeshInstance2D in [_body, _shadow]:
		RenderingServer.canvas_item_set_custom_rect(n.get_canvas_item(), true, Rect2(-far, -far, far * 2.0, far * 2.0))
	for m: ShaderMaterial in [_mat, _shadow_mat]:
		m.set_shader_parameter(&"look", def.look)
		m.set_shader_parameter(&"beads", float(def.beads))
		m.set_shader_parameter(&"line_width", def.line_width)
		m.set_shader_parameter(&"dot_px", def.dot)
	_mat.set_shader_parameter(&"fill", def.fill)
	_mat.set_shader_parameter(&"shade", def.shade)
	_mat.set_shader_parameter(&"line", def.line)
	_mat.set_shader_parameter(&"shade_share", def.shade_share)
	_mat.set_shader_parameter(&"hot", def.hot)
	_shadow.visible = def.shadow.a > 0.0
	_shadow_mat.set_shader_parameter(&"shadow", def.shadow)
	_shadow_mat.set_shader_parameter(&"shadow_root", def.shadow_root)
	_shadow_mat.set_shader_parameter(&"shadow_tip", def.shadow_tip)


## The beads along a smooth curve through the joints, into the MultiMesh in one go.
func _fill() -> void:
	var n: int = _shown.size() - 1
	var count: int = _mesh.instance_count
	if n < 2 or count < 2 or _buffer.size() != count * STRIDE:
		return
	var pulse: float = -1.0
	if mood == Mood.WIND_UP:
		pulse = _mood_t / def.wind_up * 1.1
	var link: float = def.length * _grow / n
	var at: Vector2 = _shown[0]
	var r: float = radius_at(0.0, def, seed) * _grow
	var px: float = 0.0
	var wrap_px: float = def.dot * 64.0
	for i: int in count:
		var u: float = float(i + 1) / count
		var x: float = minf(u * n, n - 0.0001)
		var k: int = int(x)
		var a: Vector2 = _shown[k]
		var b: Vector2 = _shown[k + 1]
		var to: Vector2 = a.cubic_interpolate(b, _shown[k - 1] if k > 0 else a * 2.0 - b,
			_shown[k + 2] if k + 2 <= n else b * 2.0 - a, x - k)
		var r2: float = radius_at(u, def, seed) * _grow
		if pulse >= 0.0:
			var off: float = (u - pulse) / 0.07
			r2 *= 1.0 + def.pulse_swell * exp(-off * off)
		var gap: float = link * n / count
		var o: int = i * STRIDE
		_buffer[o + 3] = at.x
		_buffer[o + 7] = at.y
		_buffer[o + 8] = px
		_buffer[o + 9] = px + gap
		_buffer[o + 12] = to.x - at.x
		_buffer[o + 13] = to.y - at.y
		_buffer[o + 14] = r
		_buffer[o + 15] = r2
		at = to
		r = r2
		px = fposmod(px + gap, wrap_px)
	_mesh.buffer = _buffer
	_mat.set_shader_parameter(&"turn", global_rotation)
	_shadow_mat.set_shader_parameter(&"turn", global_rotation)
	_mat.set_shader_parameter(&"pulse", pulse)
	_mat.set_shader_parameter(&"flash", _flash)


## The joints as drawn, in the area's space (the debug view, tests).
func joints_global() -> PackedVector2Array:
	return global_transform * _shown
