@tool
class_name Eye
extends Node2D
## An eyeball (plans/eyeballs.md), drawn from an EyeDef: the white (with its pattern), one or more
## irises each with its pupil, and the highlight (and, dying, the X) on top, each a layer with its
## own shader (fx/eye_white.gdshader, fx/eye_iris.gdshader). Each iris rolls toward its target
## through a damped spring, twitches now and then and goes round the side of the white; the pupils
## tighten as the target comes close, snap small on a hit and open wide while it winds up (`tell`).
## On its own (placed straight into an area as decor) it watches the player itself. A host (an
## enemy) sets `fed` and feeds `target`, `has_target` and `tell` each step, like a Rig, and calls
## hit(); a boss host calls set_left() as it's hurt (EY5) and pops retinas one at a time. Dying,
## EyeDeath drives set_dying(). In the editor it shows its rest pose, looking a little left.

const WHITE_SHADER: Shader = preload("res://fx/eye_white.gdshader")
const IRIS_SHADER: Shader = preload("res://fx/eye_iris.gdshader")
const RETINA_SHADER: Shader = preload("res://fx/eye_retinas.gdshader")
## A boss eye's retinas in one field (fx/eye_retinas.gdshader) holds this many.
const MAX_RETINAS: int = 8
## How long a twitch holds before the iris comes back (s).
const SACCADE_HOLD: Vector2 = Vector2(0.12, 0.35)
## A popping retina: it swells (pupil shut) for this long, then bursts into an ink splat.
const TEAR_TIME: float = 0.15
## Shy: the pupil's pinprick.
const SHY_PUPIL: float = 0.05

@export var def: EyeDef:
	set(v):
		def = v
		_restyle()

## Set by a host that feeds target / has_target / tell itself; off: it watches the player.
var fed: bool = false
var target: Vector2 = Vector2.ZERO
var has_target: bool = false
## 0 to 1 while the host winds up (the pupils open toward pupil_tell).
var tell: float = 0.0
## Stops looking (EyeDeath holds it still while it plays).
var frozen: bool = false

var _white: Node2D
var _top: Node2D
var _white_mat: ShaderMaterial
var _top_mat: ShaderMaterial
## A boss eye (several irises): the retinas melded in one field, the pupils over them (two layers
## instead of one per iris; the irises below have no node or mat then).
var _merged: bool = false
var _ret: Node2D
var _pup: Node2D
var _ret_mat: ShaderMaterial
var _pup_mat: ShaderMaterial
var _orbit: float = 0.0  ## how far the retinas have turned round the middle (radians)
## One per iris: { spec: EyeIris, node, mat, home (px, where it springs to sit), home_to (px),
## pos (px), vel, pupil, tell, alive, tear (s since it started popping; < 0 not popping) }.
var _irises: Array[Dictionary] = []
var _area: Area
var _hit_k: float = 0.0
var _shock: float = 0.0
var _jit: Vector2 = Vector2.ZERO  ## the twitch (a share of each iris's roll)
var _jit_left: float = 0.0
var _next_saccade: float = 1.0
var _t: float = 0.0
var _seed: float = 0.0
var _seen: bool = false
var _near_time: float = 0.0
var _want_left: int = -1
var _since_pop: float = 99.0
var _dying: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_seed = _rng.randf() * 100.0
	_build()
	_restyle()
	if Engine.is_editor_hint():
		return
	_next_saccade = _saccade_wait(_def())
	_area = Area.current(self)
	if _area != null:
		for m: ShaderMaterial in _materials():
			_area.track_look(m, self)


func _exit_tree() -> void:
	if _area != null:
		for m: ShaderMaterial in _materials():
			_area.untrack_look(m)
		_area = null


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		_restyle()  # defs don't say when a field changes in the inspector; a few eyes: cheap
		return
	_step(delta)


## The host was hit: the pupils snap small, then relax.
func hit() -> void:
	var d: EyeDef = _def()
	_hit_k = 1.0
	for ir: Dictionary in _irises:
		ir.pupil = d.pupil_hit * _pupil_scale(d, ir.spec)
	if not Engine.is_editor_hint():
		Sfx.play(&"eye_hit", global_position)


## How many irises it has left (popping ones don't count).
func left() -> int:
	var n: int = 0
	for ir: Dictionary in _irises:
		if ir.alive:
			n += 1
	return n


## How many it started with.
func count() -> int:
	return _irises.size()


## The boss host's hp says this many retinas should be left: it pops the extras one at a time,
## pop_gap apart, in the def's order.
func set_left(n: int) -> void:
	_want_left = clampi(n, 0, _irises.size())


## The i-th iris still in (0 = the first left in the def's order): its pupil's global position.
func pupil_global(i: int) -> Vector2:
	var ir: Dictionary = _alive_iris(i)
	return to_global(ir.pos) if not ir.is_empty() else global_position


## The i-th iris still in winds up (0–1; its pupil opens).
func iris_tell(i: int, k: float) -> void:
	var ir: Dictionary = _alive_iris(i)
	if not ir.is_empty():
		ir.tell = k


## EyeDeath (EY4): pupil_k shuts the pupils (1 open, 0 shut), iris_fade hides the irises, the X
## shows by x_amount at x_scale, and it all burns away by dissolve (0–1).
func set_dying(pupil_k: float, iris_fade: float, x_amount: float, x_scale: float, dissolve: float) -> void:
	frozen = true
	_dying = { "pupil": pupil_k, "fade": iris_fade, "x": x_amount, "x_scale": x_scale, "dissolve": dissolve }
	for m: ShaderMaterial in _materials():
		m.set_shader_parameter(&"dissolve", dissolve)
	_top_mat.set_shader_parameter(&"x_amount", x_amount)
	_top_mat.set_shader_parameter(&"x_scale", x_scale)
	if _merged:
		for m: ShaderMaterial in [_ret_mat, _pup_mat]:
			m.set_shader_parameter(&"fade", iris_fade)
			m.set_shader_parameter(&"pupil_k", pupil_k)
		return
	for ir: Dictionary in _irises:
		ir.mat.set_shader_parameter(&"fade", iris_fade)
		ir.mat.set_shader_parameter(&"pupil", ir.pupil * pupil_k)


# ---------------- the rules (static, tested in tests/test_eye.gd) ----------------

## Where the iris's middle wants to be (px from the white's middle) for a target at `to_target`:
## toward it, as far as `reach` × (white_r − iris_r) when the target is far off to the side, less
## when it's close to the middle (the eye looks out of the screen at it, from about two radii in
## front). Never outside the white.
static func look_offset(to_target: Vector2, white_r: float, iris_r: float, reach: float) -> Vector2:
	var max_len: float = maxf(white_r - iris_r, 0.0) * clampf(reach, 0.0, 1.0)
	var l: float = to_target.length()
	if l < 0.0001 or max_len <= 0.0:
		return Vector2.ZERO
	var depth: float = maxf(white_r * 2.0, 80.0)
	return to_target / l * max_len * l / sqrt(l * l + depth * depth)


## The iris's width along its look direction (1 round): 1 in the middle, 1 − squash at the edge
## (offset_len = max_len), easing in (t²) so the middle stays round.
static func squash_of(offset_len: float, max_len: float, squash: float) -> float:
	if max_len <= 0.0:
		return 1.0
	var t: float = clampf(offset_len / max_len, 0.0, 1.0)
	return 1.0 - squash * t * t


## The pupil's size (share of the iris) it wants: pupil_base, toward pupil_focus as the target
## comes within sight (dist: px, INF none), toward pupil_tell by `tell`, toward pupil_hit by hit_k
## (1 just after a hit, fading to 0).
static func pupil_size(d: EyeDef, dist: float, hit_k: float, tell_k: float) -> float:
	var near: float = 0.0
	if d.sight > 0.0 and dist < d.sight:
		near = 1.0 - clampf(dist / d.sight, 0.0, 1.0)
	var s: float = lerpf(d.pupil_base, d.pupil_focus, near)
	s = lerpf(s, d.pupil_tell, clampf(tell_k, 0.0, 1.0))
	return lerpf(s, d.pupil_hit, clampf(hit_k, 0.0, 1.0))


## Where the iris wants to be with no twitch (one iris, from the def's Iris group): look_offset
## when the target is within sight, else the middle, or a slow wander (`t`: seconds, `phase`: the
## eye's own) with idle_wander on.
static func want_offset(d: EyeDef, to_target: Vector2, seen: bool, t: float, phase: float) -> Vector2:
	var ir: float = d.radius * d.iris_size
	if seen and to_target.length() <= d.sight:
		return look_offset(to_target, d.radius, ir, d.look_reach)
	if not d.idle_wander:
		return Vector2.ZERO
	return wander(t, phase) * (d.radius - ir) * d.look_reach


## The idle wander as a share of the roll (length ≤ 0.7).
static func wander(t: float, phase: float) -> Vector2:
	var w: Vector2 = Vector2(sin(t * 0.37 + phase) + 0.4 * sin(t * 0.91 + phase * 2.0),
		0.6 * sin(t * 0.29 + phase * 3.0))
	return w.limit_length(1.0) * 0.7


## A retina's roaming path at time t (EyeDef.roam): two sines per axis at its own speeds and
## phases (k: 4 speeds then 4 phases), so each wanders its own way and the paths cross. Inside the
## unit disc.
static func roam_at(k: PackedFloat32Array, t: float) -> Vector2:
	var p: Vector2 = Vector2(sin(t * k[0] + k[4]) + 0.5 * sin(t * k[1] + k[5]),
		sin(t * k[2] + k[6]) + 0.5 * sin(t * k[3] + k[7])) / 1.5
	return p.limit_length(1.0)


## How many retinas are left at hp fraction hp_frac (EY5): one is lost at each threshold, in order.
## thresholds: the hp fractions where each goes (missing: evenly spaced, k / count); the last
## always goes at 0 (the death).
static func irises_left(hp_frac: float, n: int, thresholds: PackedFloat32Array) -> int:
	var out: int = 0
	for i: int in n:
		var lose_at: float = 0.0
		if i < n - 1:
			lose_at = thresholds[i] if i < thresholds.size() else float(n - 1 - i) / n
		if hp_frac > lose_at:
			out += 1
	return out


## Where n retinas sit when they spread out (shares of the radius): the middle for one, else
## evenly round a ring of radius `ring`, the first at the top.
static func spread_homes(n: int, ring: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if n == 1:
		out.append(Vector2.ZERO)
		return out
	for i: int in n:
		out.append(Vector2.from_angle(-PI / 2.0 + TAU * i / n) * ring)
	return out


## The irises a def draws: its `irises`, or one made from its Iris group.
static func specs_of(d: EyeDef) -> Array[EyeIris]:
	var out: Array[EyeIris] = []
	for s: EyeIris in d.irises:
		if s != null:
			out.append(s)
	if out.is_empty():
		var s: EyeIris = EyeIris.new()
		s.texture = d.iris_texture
		s.iris_dark = d.iris_dark
		s.iris_light = d.iris_light
		s.size = d.iris_size
		s.pupil_base = d.pupil_base
		s.look_reach = d.look_reach
		out.append(s)
	return out


static func _pupil_scale(d: EyeDef, s: EyeIris) -> float:
	return s.pupil_base / d.pupil_base if d.pupil_base > 0.0 else 1.0


# ---------------- each step ----------------

func _step(delta: float) -> void:
	var d: EyeDef = _def()
	_t += delta
	if frozen:
		return
	if not fed:
		var c: Combat = Combat.current
		has_target = c != null and c.player != null and is_instance_valid(c.player)
		if has_target:
			target = c.player.global_position
	var to_t: Vector2 = to_local(target) if has_target else Vector2.ZERO
	var dist: float = global_position.distance_to(target) if has_target else INF
	var seen: bool = has_target and dist <= d.sight
	if seen and not _seen:
		Sfx.play(&"eye_look", global_position)
	_seen = seen
	# Shy: you've hung about too close for too long.
	if d.shy and seen and dist < d.shy_near:
		_near_time += delta
	else:
		_near_time = 0.0
	var shy_now: bool = d.shy and _near_time > d.shy_after
	# Twitches: now and then the irises jump a little off, hold, and come back.
	if d.saccade_every > 0.0 and d.saccade_size > 0.0:
		_next_saccade -= delta
		if _next_saccade <= 0.0:
			_jit = Vector2.from_angle(_rng.randf() * TAU) * d.saccade_size * _rng.randf_range(0.5, 1.0)
			_jit_left = _rng.randf_range(SACCADE_HOLD.x, SACCADE_HOLD.y)
			_next_saccade = _saccade_wait(d)
	if _jit_left > 0.0:
		_jit_left -= delta
	if _hit_k > 0.0:
		_hit_k = maxf(_hit_k - delta / maxf(d.pupil_hit_time, 0.01), 0.0)
	_shock = maxf(_shock - delta * 1.6, 0.0)
	# Retinas popping (EY5): one at a time, pop_gap apart.
	_since_pop += delta
	if _want_left >= 0 and left() > _want_left and _since_pop >= d.pop_gap:
		pop_iris()
	if _merged:
		_orbit = wrapf(_orbit + d.orbit_speed * delta, -PI, PI)
	var w_seen: Vector2 = Eye.wander(_t, _seed) if not seen and d.idle_wander else Vector2.ZERO
	var r: float = d.radius
	for ir: Dictionary in _irises:
		var s: EyeIris = ir.spec
		var iris_r: float = r * s.size
		var roll: float = maxf(r - iris_r, 0.0)
		ir.home = (ir.home as Vector2).lerp(ir.home_to, 1.0 - exp(-6.0 * delta))
		if ir.tear >= 0.0:
			_tear_step(ir, delta, d)
			continue
		var look: Vector2
		if seen:
			look = look_offset(to_t, r, iris_r, s.look_reach)
		else:
			look = w_seen * roll * s.look_reach
		if shy_now:
			look = -look_offset(to_t, r, iris_r, maxf(s.look_reach, 0.6))
		if _jit_left > 0.0:
			look += _jit * roll * s.look_reach
		var home: Vector2 = (ir.home as Vector2).rotated(_orbit)
		if _merged:
			home *= 1.0 + d.breathe * sin(_t * d.breathe_speed + float(_irises.find(ir)) * 1.7)
			if d.roam > 0.0:  # each wanders its own path round the whole white, crossing the others
				home = home.lerp(roam_at(ir.roam, _t * d.roam_speed) * roll * 0.9, d.roam)
		var want: Vector2 = (home + look).limit_length(roll)
		# A damped spring (a touch under critical, so it settles with a hint of overshoot); slower
		# drifting home when it has nothing to look at, slower still for a lagging retina.
		var w: float = d.look_speed / (1.0 + s.lag) * (1.0 if seen or d.idle_wander else 0.3)
		ir.vel += ((want - ir.pos) * w * w - (ir.vel as Vector2) * 1.7 * w) * delta
		ir.pos = ((ir.pos as Vector2) + ir.vel * delta).limit_length(roll)
		var p_want: float = pupil_size(d, dist if seen else INF, _hit_k, maxf(maxf(tell, ir.tell), _shock)) \
			* _pupil_scale(d, s)
		if shy_now:
			p_want = SHY_PUPIL
		ir.pupil = lerpf(ir.pupil, p_want, 1.0 - exp(-d.pupil_speed * delta))
	_irises = _irises.filter(func(o: Dictionary) -> bool: return not o.gone)
	_apply(d)


## A popping retina: it swells (pupil shut) for TEAR_TIME, then bursts into an ink splat.
func _tear_step(ir: Dictionary, delta: float, _d: EyeDef) -> void:
	ir.tear += delta
	ir.pupil = lerpf(ir.pupil, 0.0, 1.0 - exp(-40.0 * delta))
	if ir.tear >= TEAR_TIME:
		_splat(ir)


func _saccade_wait(d: EyeDef) -> float:
	return d.saccade_every * _rng.randf_range(0.5, 1.5) if d.saccade_every > 0.0 else INF


## Pops the first retina still in (EY5): pupil shut, it swells and bursts into ink; the ones left
## spread to fill the gap with their pupils wide for a moment (shock). A big hit-stop and shake.
func pop_iris() -> void:
	var ir: Dictionary = _alive_iris(0)
	if ir.is_empty():
		return
	var d: EyeDef = _def()
	ir.alive = false
	ir.tear = 0.0
	_since_pop = 0.0
	_shock = 1.0
	if d.respread:
		var homes: Array[Vector2] = spread_homes(left(), d.spread_ring)
		var k: int = 0
		for o: Dictionary in _irises:
			if o.alive:
				o.home_to = homes[k] * d.radius
				k += 1
	if Engine.is_editor_hint():
		return
	Sfx.play(&"eye_pop", global_position)
	var c: Combat = Combat.current
	if c != null:
		c.stop = maxf(c.stop, 0.12 * Tune.hitstop)
		c.add_shake(9.0)


## The retina bursts: a splat of ink in its own colours, every way, sized to it.
func _splat(ir: Dictionary) -> void:
	var d: EyeDef = _def()
	var s: EyeIris = ir.spec
	var c: Combat = Combat.current
	if c != null and c.fx != null and is_inside_tree():
		var at: Vector2 = to_global(ir.pos)
		var k: float = d.radius * s.size * global_scale.x / 30.0
		c.fx.ink(at, Vector2.ZERO, Fx.INK, roundi(18 * k) + 10, 1.4 + 0.4 * k)
		c.fx.ink(at, Vector2.ZERO, s.iris_dark, roundi(10 * k) + 6, 1.2 + 0.3 * k)
		c.fx.ink(at, Vector2.ZERO, s.iris_light, roundi(6 * k) + 4, 1.0 + 0.3 * k)
	if _area != null and ir.mat != null:
		_area.untrack_look(ir.mat)
	if ir.node != null:
		(ir.node as Node).queue_free()
	ir.gone = true


func _alive_iris(i: int) -> Dictionary:
	var k: int = 0
	for ir: Dictionary in _irises:
		if ir.alive:
			if k == i:
				return ir
			k += 1
	return {}


## The live uniforms (where each iris is, how flat, its pupil; the look for the white's pattern).
func _apply(d: EyeDef) -> void:
	if _top_mat == null:
		return
	var r: float = d.radius
	if _merged:
		_apply_merged(d)
		return
	var look: Vector2 = Vector2.ZERO
	var n: int = 0
	for ir: Dictionary in _irises:
		var s: EyeIris = ir.spec
		var iris_r: float = r * s.size
		var p: Vector2 = ir.pos
		var l: float = p.length()
		var m: ShaderMaterial = ir.mat
		m.set_shader_parameter(&"iris_at", p / r)
		m.set_shader_parameter(&"squash_dir", p / l if l > 0.001 else Vector2.RIGHT)
		var k: float = squash_of(l, r - iris_r, d.squash)
		if ir.tear >= 0.0:  # about to burst: swells
			m.set_shader_parameter(&"iris_r", s.size * (1.0 + 0.3 * clampf(ir.tear / TEAR_TIME, 0.0, 1.0)))
		m.set_shader_parameter(&"squash_k", k)
		m.set_shader_parameter(&"pupil", ir.pupil)
		if ir.alive:
			look += (p - (ir.home as Vector2)) / r
			n += 1
	if n > 0:
		_white_mat.set_shader_parameter(&"look", look / n)


## A boss eye's field: every retina still drawn (a tearing one too, sliding out) as a ball.
func _apply_merged(d: EyeDef) -> void:
	var r: float = d.radius
	var balls: PackedVector4Array = PackedVector4Array()
	var dark: PackedVector4Array = PackedVector4Array()
	var light: PackedVector4Array = PackedVector4Array()
	var pupils: PackedFloat32Array = PackedFloat32Array()
	var look: Vector2 = Vector2.ZERO
	var n: int = 0
	for ir: Dictionary in _irises:
		if balls.size() >= MAX_RETINAS:
			break
		var s: EyeIris = ir.spec
		var p: Vector2 = ir.pos
		var w: float = 1.0
		if ir.tear >= 0.0:  # about to burst: it swells
			w = 1.0 + 0.6 * clampf(ir.tear / TEAR_TIME, 0.0, 1.0)
		balls.append(Vector4(p.x / r, p.y / r, s.size, w))
		dark.append(Vector4(s.iris_dark.r, s.iris_dark.g, s.iris_dark.b, 1.0))
		light.append(Vector4(s.iris_light.r, s.iris_light.g, s.iris_light.b, 1.0))
		pupils.append(ir.pupil)
		if ir.alive:
			look += (p - (ir.home as Vector2).rotated(_orbit)) / r
			n += 1
	for i: int in MAX_RETINAS - balls.size():  # (fixed-size arrays in the shader)
		balls.append(Vector4.ZERO)
		dark.append(Vector4.ZERO)
		light.append(Vector4.ZERO)
		pupils.append(0.0)
	for m: ShaderMaterial in [_ret_mat, _pup_mat]:
		m.set_shader_parameter(&"count", mini(_irises.size(), MAX_RETINAS))
		m.set_shader_parameter(&"balls", balls)
		m.set_shader_parameter(&"pupils", pupils)
		m.set_shader_parameter(&"spin", _orbit)
	_ret_mat.set_shader_parameter(&"dark", dark)
	_ret_mat.set_shader_parameter(&"light", light)
	if n > 0:
		_white_mat.set_shader_parameter(&"look", look / n)


# ---------------- building ----------------

func _def() -> EyeDef:
	if def == null:
		def = EyeDef.new()
	return def


func _materials() -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	if _white_mat == null:
		return out
	out.append(_white_mat)
	out.append(_top_mat)
	if _merged:
		out.append(_ret_mat)
		out.append(_pup_mat)
	for ir: Dictionary in _irises:
		if ir.mat != null:
			out.append(ir.mat)
	return out


func _build() -> void:
	if _white != null:
		return
	_white_mat = ShaderMaterial.new()
	_white_mat.shader = WHITE_SHADER
	_top_mat = ShaderMaterial.new()
	_top_mat.shader = WHITE_SHADER
	_top_mat.set_shader_parameter(&"part", 1)
	_white = _layer(_white_mat)
	_top = _layer(_top_mat)
	_build_irises()


## One layer per iris, between the white and the top (rebuilt when the def's iris count changes).
func _build_irises() -> void:
	for ir: Dictionary in _irises:
		if ir.node != null:
			(ir.node as Node).queue_free()
	_irises.clear()
	for n: Node2D in [_ret, _pup]:
		if n != null:
			n.queue_free()
	_ret = null
	_pup = null
	var d: EyeDef = _def()
	var specs: Array[EyeIris] = specs_of(d)
	_merged = specs.size() > 1
	if _merged:
		_ret_mat = ShaderMaterial.new()
		_ret_mat.shader = RETINA_SHADER
		_pup_mat = ShaderMaterial.new()
		_pup_mat.shader = RETINA_SHADER
		_pup_mat.set_shader_parameter(&"part", 1)
		_ret = _layer(_ret_mat)
		_pup = _layer(_pup_mat)
	for i: int in specs.size():
		var s: EyeIris = specs[i]
		var m: ShaderMaterial = null
		var n: Node2D = null
		if not _merged:
			m = ShaderMaterial.new()
			m.shader = IRIS_SHADER
			n = _layer(m)
		var home: Vector2 = s.at * d.radius
		var rest: Vector2 = home
		if Engine.is_editor_hint():
			rest = home + Vector2(-0.5 * (d.radius - d.radius * s.size) * s.look_reach, 0.0)
		_irises.append({ "spec": s, "node": n, "mat": m, "home": home, "home_to": home, "pos": rest,
			"vel": Vector2.ZERO, "pupil": s.pupil_base, "tell": 0.0, "alive": true, "tear": -1.0, "gone": false,
			"roam": PackedFloat32Array([_rng.randf_range(0.5, 1.1), _rng.randf_range(1.3, 2.1), _rng.randf_range(0.5, 1.1),
				_rng.randf_range(1.3, 2.1), _rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU]) })
	_want_left = -1
	if _top != null:  # the top stays over the irises
		remove_child(_top)
		add_child(_top, false, INTERNAL_MODE_FRONT)


func _layer(m: ShaderMaterial) -> Node2D:
	var n: Node2D = Node2D.new()
	n.material = m
	n.draw.connect(_draw_quad.bind(n))
	add_child(n, false, INTERNAL_MODE_FRONT)
	return n


## Each layer is one quad over the white (and a little past it, for the outline's edge); the
## shaders work in the white's space from its UV.
func _draw_quad(n: Node2D) -> void:
	var e: float = _def().radius * (_white_ext() if n == _white else _ext())
	n.draw_colored_polygon(
		PackedVector2Array([Vector2(-e, -e), Vector2(e, -e), Vector2(e, e), Vector2(-e, e)]),
		Color.WHITE,
		PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]))


func _ext() -> float:
	return 1.0 + 3.0 / maxf(_def().radius, 1.0)


func _white_ext() -> float:
	# Leave room for the black edge and the drops beyond it.
	return _ext() + 6.0 * _def().ink_border / maxf(_def().radius, 1.0)


## The def's look onto the materials (and a redraw: the radius may have changed).
func _restyle() -> void:
	if _white_mat == null:
		return
	var d: EyeDef = _def()
	var specs: Array[EyeIris] = specs_of(d)
	if Engine.is_editor_hint() and specs.size() != _irises.size():
		_build_irises()
	if d.irises.is_empty() and _irises.size() == 1:  # one iris: its spec is made from the def
		_irises[0].spec = specs[0]
	var ext: float = _ext()
	var ol: float = d.outline / d.radius
	for m: ShaderMaterial in [_white_mat, _top_mat]:
		m.set_shader_parameter(&"ext", ext)
		m.set_shader_parameter(&"radius", d.radius)
		m.set_shader_parameter(&"white_color", d.white_color)
		m.set_shader_parameter(&"rim", d.rim)
		m.set_shader_parameter(&"rim_color", d.rim_color)
		m.set_shader_parameter(&"outline", ol)
		m.set_shader_parameter(&"outline_color", d.outline_color)
		m.set_shader_parameter(&"highlight_at", d.highlight_at)
		m.set_shader_parameter(&"highlight_size", d.highlight_size)
		m.set_shader_parameter(&"highlight_color", d.highlight_color)
		m.set_shader_parameter(&"highlight2_at", d.highlight2_at)
		m.set_shader_parameter(&"highlight2_size", d.highlight2_size)
		m.set_shader_parameter(&"seed", _seed)
	_white_mat.set_shader_parameter(&"ext", _white_ext())
	_white_mat.set_shader_parameter(&"ink_width", d.ink_border / d.radius)
	_white_mat.set_shader_parameter(&"ink_interval", d.ink_shed_interval)
	_white_mat.set_shader_parameter(&"pattern_mode", d.pattern_mode)
	_white_mat.set_shader_parameter(&"pattern_space", d.pattern_space)
	_white_mat.set_shader_parameter(&"pattern_tex", d.pattern_texture)
	_white_mat.set_shader_parameter(&"pattern_color", d.pattern_color)
	_white_mat.set_shader_parameter(&"pattern_scale", d.pattern_scale)
	_white_mat.set_shader_parameter(&"pattern_scroll", d.pattern_scroll)
	_white_mat.set_shader_parameter(&"pattern_spin", d.pattern_spin)
	_white_mat.set_shader_parameter(&"veins_amount", d.veins_amount)
	_white_mat.set_shader_parameter(&"veins_count", float(d.veins_count))
	_white_mat.set_shader_parameter(&"pattern_follows", d.pattern_follows_look)
	_white_mat.set_shader_parameter(&"marble_style", d.marble_style)
	_white_mat.set_shader_parameter(&"marble_threshold", d.marble_threshold)
	_white_mat.set_shader_parameter(&"marble_dot", d.marble_dot)
	_white_mat.set_shader_parameter(&"marble_lines", d.marble_lines)
	_white_mat.set_shader_parameter(&"marble_line_width", d.marble_line_width)
	_white_mat.set_shader_parameter(&"topo_lines", d.topo_lines)
	_white_mat.set_shader_parameter(&"topo_width", d.topo_width)
	_white_mat.set_shader_parameter(&"topo_width_max", d.topo_width_max)
	_white_mat.set_shader_parameter(&"topo_weight", d.topo_weight)
	_white_mat.set_shader_parameter(&"topo_index", d.topo_index)
	_white_mat.set_shader_parameter(&"topo_drift", d.topo_drift)
	_top_mat.set_shader_parameter(&"x_color", d.x_color)
	_top_mat.set_shader_parameter(&"use_x_tex", d.x_texture != null)
	_top_mat.set_shader_parameter(&"x_tex", d.x_texture)
	var mats: Array[ShaderMaterial] = [_white_mat, _top_mat]
	if _merged:
		for m: ShaderMaterial in [_ret_mat, _pup_mat]:
			mats.append(m)
			m.set_shader_parameter(&"ext", ext)
			m.set_shader_parameter(&"clip_r", 1.0 - ol * 0.6)
			m.set_shader_parameter(&"pupil_color", d.pupil_color)
			m.set_shader_parameter(&"seed", _seed)
			m.set_shader_parameter(&"radius", d.radius)
		_ret_mat.set_shader_parameter(&"fill", d.retina_fill)
		_ret_mat.set_shader_parameter(&"edge_width", d.retina_outline / d.radius)
		_ret_mat.set_shader_parameter(&"edge_color", d.retina_outline_color)
		_pup_mat.set_shader_parameter(&"edge_width", d.pupil_outline / d.radius)
		_pup_mat.set_shader_parameter(&"edge_color", d.pupil_outline_color)
		_ret_mat.set_shader_parameter(&"fill_scale", d.retina_scale)
		_ret_mat.set_shader_parameter(&"shared_dark", d.retina_shared_dark)
		_ret_mat.set_shader_parameter(&"shared_light", d.retina_shared_light)
		_ret_mat.set_shader_parameter(&"marble_style", d.retina_marble)
		_ret_mat.set_shader_parameter(&"marble_threshold", d.marble_threshold)
		_ret_mat.set_shader_parameter(&"marble_dot", d.marble_dot)
		_ret_mat.set_shader_parameter(&"marble_lines", d.marble_lines)
		_ret_mat.set_shader_parameter(&"marble_line_width", d.marble_line_width)
	for ir: Dictionary in _irises:
		if ir.mat == null:
			continue
		mats.append(ir.mat)
		var s: EyeIris = ir.spec
		var m: ShaderMaterial = ir.mat
		m.set_shader_parameter(&"ext", ext)
		m.set_shader_parameter(&"clip_r", 1.0 - ol * 0.6)
		m.set_shader_parameter(&"iris_r", s.size)
		m.set_shader_parameter(&"use_tex", s.texture != null)
		m.set_shader_parameter(&"iris_tex", s.texture)
		m.set_shader_parameter(&"iris_dark", s.iris_dark)
		m.set_shader_parameter(&"iris_light", s.iris_light)
		var ramp: GradientTexture1D = d.iris_ramp if d.irises.is_empty() else null
		m.set_shader_parameter(&"use_ramp", ramp != null)
		m.set_shader_parameter(&"ramp", ramp)
		m.set_shader_parameter(&"pupil_color", d.pupil_color)
		m.set_shader_parameter(&"pupil_edge_width", d.pupil_outline / (d.radius * s.size))
		m.set_shader_parameter(&"pupil_edge_color", d.pupil_outline_color)
		m.set_shader_parameter(&"seed", _seed + float(_irises.find(ir)) * 13.0)
	for m: ShaderMaterial in mats:
		m.set_shader_parameter(&"pupil_shape", d.pupil_shape)
		m.set_shader_parameter(&"slit_length", d.slit_length)
		m.set_shader_parameter(&"dissolve_scale", d.dissolve_scale)
		m.set_shader_parameter(&"dissolve_edge", d.dissolve_edge)
		m.set_shader_parameter(&"dissolve_color", d.dissolve_color)
	if Engine.is_editor_hint():
		for ir: Dictionary in _irises:
			var s: EyeIris = ir.spec
			ir.home = s.at * d.radius
			ir.home_to = ir.home
			ir.pos = ir.home + Vector2(-0.5 * (d.radius - d.radius * s.size) * s.look_reach, 0.0)
			ir.pupil = s.pupil_base
	_apply(d)
	if not _dying.is_empty():
		set_dying(_dying.pupil, _dying.fade, _dying.x, _dying.x_scale, _dying.dissolve)
	_white.queue_redraw()
	_top.queue_redraw()
	for n: Node2D in [_ret, _pup]:
		if n != null:
			n.queue_redraw()
	for ir: Dictionary in _irises:
		if ir.node != null:
			(ir.node as Node2D).queue_redraw()
