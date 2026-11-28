@tool
class_name Rig
extends Node2D
## A rig: a tree of parts, plus chains, sockets, aim constraints, procedural motion, poses and
## swappable sets (port of game/rig/rig.js). It rides on its own position (the host): set `flip`,
## `target` (what "player" means), `tell` and `rig_color` from outside; call hit() when the host is
## hit. Each step, as in the JS: the pose, aim constraints, motion on top, then each part chases
## its target through a damped spring (looseness, so children trail their parents), then chains,
## then sockets. Parts are flat children (`RigPart`) so `order` is just their z_index; their parent
## is by id. In the editor it shows its rest pose.

const GRAVITY: float = 900.0
const FLASH_TIME: float = 0.15
const FLASH_COLOR: Color = Color(2.0, 0.6, 0.6)  # "lighten" toward red (the JS default flash)

@export var rig_color: Color = Color("#ece4d0"):
	set(v):
		rig_color = v
		_paint()
## Swappable sets (parts marked "<set>:<option>" show only while it's picked).
@export var sets: Array[RigSet] = []
## Procedural motion on top of the pose (sine or noise on a part's channel).
@export var motions: Array[RigMotion] = []
## Aim constraints (a part turns toward the player, the heading, or up).
@export var aims: Array[RigAim] = []
## Poses the rig can blend into (set_pose(name)).
@export var poses: Array[RigPose] = []

## -1 mirrors the rig.
var flip: float = 1.0
## World point a "player" aim looks at.
var target: Vector2 = Vector2.ZERO
var has_target: bool = false
## 0 to 1 while the host winds up (parts that blink flash white).
var tell: float = 0.0
## The host's velocity (a "heading" aim).
var heading: Vector2 = Vector2.ZERO

var _parts: Array[RigPart] = []
var _by_id: Dictionary = {}
var _sockets: Array[RigSocket] = []
var _chains: Array[RigChain] = []
var _options: Dictionary = {}
var _poses: Dictionary = {}  ## name → RigPose
var _t: float = 0.0
var _pose: Dictionary = { "name": &"", "from": &"", "k": 1.0, "time": 0.15 }
var _flash: float = 0.0
var _fresh: bool = true


func _ready() -> void:
	add_to_group(Area.LOOP_SHIFT)
	_collect()
	for s: RigSet in sets:
		if s != null:
			_options[s.name] = s.default
	_paint()
	_step(0.0, true)
	if not Engine.is_editor_hint() and Combat.current != null:  # effects that live on sockets
		for s: RigSocket in _sockets:
			if s.effect != null:
				Combat.current.fx.play.call_deferred(s.effect, { "host": s, "color": rig_color })


func _collect() -> void:
	_parts.clear()
	_by_id.clear()
	_sockets.clear()
	_chains.clear()
	for n: Node in get_children():
		if n is RigPart:
			_parts.append(n)
			_by_id[n.part_id] = n
		elif n is RigSocket:
			_sockets.append(n)
		elif n is RigChain:
			_chains.append(n)
	_poses.clear()
	for pose: RigPose in poses:
		if pose != null:
			_poses[pose.name] = pose
	# Parents before children.
	var ordered: Array[RigPart] = []
	var left: Array[RigPart] = _parts.duplicate()
	while not left.is_empty():
		var picked: int = 0
		for i: int in left.size():
			var p: RigPart = left[i]
			if p.parent_id == &"" or not _by_id.has(p.parent_id) or ordered.has(_by_id[p.parent_id]):
				picked = i
				break
		ordered.append(left.pop_at(picked))
	_parts = ordered


func _paint() -> void:
	for p: RigPart in _parts:
		p.paint(rig_color)


# ---------------- what the host can do ----------------

## Switch a swappable set: set_option(&"boost", &"on").
func set_option(set_name: StringName, option: StringName) -> void:
	_options[set_name] = option


## Change pose; it blends in over the pose's time (or `time`).
func set_pose(name: StringName, time: float = -1.0) -> void:
	if _pose.name == name:
		return
	var pose: RigPose = _poses.get(name)
	var t: float = time if time >= 0.0 else (pose.time if pose != null else 0.15)
	_pose = { "name": name, "from": _pose.name, "k": 0.0, "time": t }


## The host was hit: the rig flashes.
func hit() -> void:
	_flash = FLASH_TIME


func socket(id: StringName) -> RigSocket:
	for s: RigSocket in _sockets:
		if s.socket_id == id:
			return s
	return null


func _physics_process(delta: float) -> void:
	if not Engine.is_editor_hint():
		_step(delta, false)


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		_collect()
		_step(0.0, true)


# ---------------- one step ----------------

func _step(delta: float, snap: bool) -> void:
	_t += delta
	snap = snap or _fresh
	if _pose.k < 1.0:
		_pose.k = minf(1.0, _pose.k + delta / _pose.time) if _pose.time > 0.0 else 1.0
	var blend: float = _pose.k * _pose.k * (3.0 - 2.0 * _pose.k)
	var pose_now: RigPose = _poses.get(_pose.name)
	var pose_was: RigPose = _poses.get(_pose.from)
	var host: Vector2 = global_position
	var hrot: float = global_rotation
	_flash = maxf(0.0, _flash - delta)
	var blink: bool = tell > 0.0 and int(tell * 8.0) % 2 == 1
	for p: RigPart in _parts:
		p.visible = _shown(p)
		var was: RigPartPose = pose_was.of(p.part_id) if pose_was != null else null
		var now: RigPartPose = pose_now.of(p.part_id) if pose_now != null else null
		var ch: Callable = func(k: String, base: float) -> float:
			var a: float = was.value(k, base) if was != null else base
			var b: float = now.value(k, base) if now != null else base
			return a + (b - a) * blend
		var lx: float = ch.call("x", p.rest.x)
		var ly: float = ch.call("y", p.rest.y)
		var lrot: float = ch.call("rot", p.rest_rot)
		var lscale: float = ch.call("scale", p.rest_scale)
		var mrot: float = 0.0
		for m: RigMotion in motions:  # procedural motion
			if m == null or m.part != p.part_id:
				continue
			var val: float
			if m.type == RigMotion.Type.NOISE:
				val = (_noise(_t * m.freq, String(m.part).length() * 7.3 + m.channel_name().unicode_at(0)) - 0.5) * 2.0 * m.amp
			else:
				val = m.amp * sin(TAU * m.freq * _t + m.phase)
			match m.channel:
				RigMotion.Channel.X: lx += val
				RigMotion.Channel.Y: ly += val
				RigMotion.Channel.ROT: mrot += val
				_: lscale += val
		var par: RigPart = _by_id.get(p.parent_id)
		var px: float = par.wx if par != null else host.x
		var py: float = par.wy if par != null else host.y
		var prot: float = par.wrot if par != null else hrot
		var psx: float = par.wsx if par != null else (-1.0 if flip < 0.0 else 1.0)
		var ps: float = par.wscale if par != null else 1.0
		var co: float = cos(prot)
		var si: float = sin(prot)
		var tx: float = px + (co * psx * lx - si * ly) * ps
		var ty: float = py + (si * psx * lx + co * ly) * ps
		for a: RigAim in aims:  # aim constraints
			if a == null or a.part != p.part_id:
				continue
			var A: float = NAN
			if a.target == RigAim.Target.PLAYER and has_target:
				A = atan2(target.y - ty, target.x - tx)
			elif a.target == RigAim.Target.HEADING and heading != Vector2.ZERO:
				A = heading.angle()
			elif a.target == RigAim.Target.UP:
				A = -PI / 2.0
			var want: float = 0.0
			if not is_nan(A):
				var o: float = a.offset
				want = wrapf((A - atan2(sin(o), psx * cos(o)) - prot) * psx - lrot, -PI, PI)
				if a.has_limits:
					want = clampf(want, a.limits.x, a.limits.y)
				elif p.has_limits:
					want = clampf(want, p.limits.x, p.limits.y)
			p.aim += wrapf(want - p.aim, -PI, PI) * (1.0 if snap else 1.0 - exp(-a.speed * delta))
			lrot += p.aim
		lrot += mrot
		if p.has_limits:
			lrot = clampf(lrot, p.limits.x, p.limits.y)
		var grot: float = prot + psx * lrot
		# Looseness: chase the target through a damped spring.
		if (p.follow_pos <= 0.0 and p.follow_rot <= 0.0) or snap or not p.placed:
			p.wx = tx
			p.wy = ty
			p.wrot = grot
			p.vx = 0.0
			p.vy = 0.0
			p.vr = 0.0
			p.placed = true
		else:
			var zeta: float = p.damping
			if p.follow_pos > 0.0:
				var w: float = TAU * _hz(p.follow_pos)
				p.vx += (-w * w * (p.wx - tx) - 2.0 * zeta * w * p.vx) * delta
				p.vy += (-w * w * (p.wy - ty) - 2.0 * zeta * w * p.vy) * delta
				p.wx += p.vx * delta
				p.wy += p.vy * delta
				if p.leash >= 0.0:  # never further than the leash from where it should be
					var off: Vector2 = Vector2(p.wx - tx, p.wy - ty)
					if off.length() > p.leash:
						off = off.normalized() * p.leash
						p.wx = tx + off.x
						p.wy = ty + off.y
			else:
				p.wx = tx
				p.wy = ty
			if p.follow_rot > 0.0:
				var w: float = TAU * _hz(p.follow_rot)
				p.vr += (-w * w * wrapf(p.wrot - grot, -PI, PI) - 2.0 * zeta * w * p.vr) * delta
				p.wrot += p.vr * delta
			else:
				p.wrot = grot
		p.wsx = psx
		p.wscale = ps * lscale
		p.global_transform = Transform2D(p.wrot, Vector2(p.wsx * p.wscale, p.wscale), 0.0, Vector2(p.wx, p.wy))
		# The look: flash when hit; blink white while winding up.
		var k: float = _flash / FLASH_TIME
		p.modulate = Color.WHITE.lerp(FLASH_COLOR, k) if k > 0.0 else Color.WHITE
		if blink and p.blinks:
			p.modulate = Color(3, 3, 3)
	for c: RigChain in _chains:
		_hang(c, delta, snap)
	for s: RigSocket in _sockets:
		_place_socket(s)
	_fresh = false


static func _hz(loose: float) -> float:
	return 1.2 + 24.0 * (1.0 - loose) * (1.0 - loose)


func _shown(p: RigPart) -> bool:
	if p.set_option == "":
		return true
	var bits: PackedStringArray = p.set_option.split(":")
	return bits.size() == 2 and _options.get(StringName(bits[0]), &"") == StringName(bits[1])


## A point on a part (its local `at`), in the world.
func _part_point(id: StringName, at: Vector2) -> Dictionary:
	var p: RigPart = _by_id.get(id)
	if p == null:
		return { "p": global_position + at, "rot": global_rotation }
	var co: float = cos(p.wrot)
	var si: float = sin(p.wrot)
	return { "p": Vector2(p.wx + (co * p.wsx * at.x - si * at.y) * p.wscale, p.wy + (si * p.wsx * at.x + co * at.y) * p.wscale),
		"rot": p.wrot, "sx": p.wsx }


func _place_socket(s: RigSocket) -> void:
	if s.chain_id != &"":
		for c: RigChain in _chains:
			if c.chain_id == s.chain_id and c.pts.size() > 1:
				var f: float = clampf(s.along, 0.0, 1.0) * (c.pts.size() - 1)
				var i: int = mini(c.pts.size() - 2, int(f))
				var a: Vector2 = c.pts[i]
				var b: Vector2 = c.pts[i + 1]
				s.global_position = a.lerp(b, f - i)
				s.global_rotation = (b - a).angle() + s.rot
		return
	var q: Dictionary = _part_point(s.part_id, s.at)
	s.global_position = q.p
	s.global_rotation = q.rot + q.get("sx", 1.0) * s.rot


## A looping area wrapped the player by `step`: chains (world-space points) shift with it.
func loop_shift(step: Vector2) -> void:
	for c: RigChain in _chains:
		for i: int in c.pts.size():
			c.pts[i] += step
			c.prev[i] += step


## A hanging chain (rig.js hangingChain): verlet points, pinned, gravity, stiffness rounds.
func _hang(c: RigChain, delta: float, snap: bool) -> void:
	var n: int = c.segments
	var seg: float = c.length / n
	var a: Vector2 = _part_point(c.from_part, c.from_at).p
	var has_b: bool = c.to_part != &""
	var b: Vector2 = _part_point(c.to_part, c.to_at).p if has_b else Vector2.ZERO
	if c.pts.size() != n + 1 or snap:
		c.pts.resize(n + 1)
		c.prev.resize(n + 1)
		for i: int in n + 1:
			var p: Vector2 = a.lerp(b, float(i) / n) if has_b else a + Vector2(0, seg * i * (1.0 if c.gravity >= 0.0 else -1.0))
			c.pts[i] = p
			c.prev[i] = p
	if delta > 0.0:
		var keep: float = 1.0 - c.damping
		var acc: Vector2 = Area.pull_at(GRAVITY * c.gravity, global_position)
		for i: int in range(1, n + 1):
			if has_b and i == n:
				continue
			var v: Vector2 = (c.pts[i] - c.prev[i]) * keep
			c.prev[i] = c.pts[i]
			c.pts[i] += v + acc * delta * delta
		var rounds: int = 2 + roundi(c.stiffness * 10.0)
		for r: int in rounds:
			c.pts[0] = a
			if has_b:
				c.pts[n] = b
			for i: int in n:
				var d: Vector2 = c.pts[i + 1] - c.pts[i]
				var len: float = maxf(d.length(), 0.0001)
				var off: float = (len - seg) / len
				var pin_p: bool = i == 0
				var pin_q: bool = has_b and i + 1 == n
				if pin_p and pin_q:
					continue
				var kp: float = 0.0 if pin_p else (1.0 if pin_q else 0.5)
				var kq: float = 0.0 if pin_q else (1.0 if pin_p else 0.5)
				c.pts[i] += d * off * kp
				c.pts[i + 1] -= d * off * kq
		if c.collide_ground and Combat.current != null:
			var room: Area = Area.current(Combat.current)
			if room != null:
				for i: int in range(1, n + 1):
					var up: float = 0.0
					while up < 60.0 and room.solids.has_point_fast(c.pts[i] - Vector2(0, up)):
						up += 1.5
					if up > 0.0:  # lands: no bounce, and drags a little
						var q: Vector2 = c.pts[i] - Vector2(0, up)
						c.pts[i] = q
						c.prev[i] = Vector2(q.x - (q.x - c.prev[i].x) * 0.6, q.y)
	var local: PackedVector2Array = []
	for p: Vector2 in c.pts:
		local.append(c.to_local(p))
	c.points = local


## Smooth value noise (curves.js noise): 0 to 1.
static func _noise(x: float, y: float) -> float:
	var xi: float = floorf(x)
	var yi: float = floorf(y)
	var fx: float = _smooth(x - xi)
	var fy: float = _smooth(y - yi)
	var a: float = _hash(xi, yi)
	var b: float = _hash(xi + 1.0, yi)
	var c: float = _hash(xi, yi + 1.0)
	var d: float = _hash(xi + 1.0, yi + 1.0)
	return a + (b - a) * fx + (c - a) * fy + (a - b - c + d) * fx * fy


static func _smooth(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)


static func _hash(x: float, y: float) -> float:
	var h: float = sin(x * 127.1 + y * 311.7) * 43758.5453
	return h - floorf(h)
