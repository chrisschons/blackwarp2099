@tool
class_name Eye
extends Node2D
## An eyeball (plans/eyeballs.md EY1), drawn from an EyeDef: the white, the iris and its pupil,
## and the highlight on top, each a layer with its own shader (fx/eye_white.gdshader,
## fx/eye_iris.gdshader). The iris rolls toward its target through a damped spring, flattens near
## the edge, twitches now and then; the pupil tightens as the target comes close, snaps small on a
## hit and opens wide while it winds up (`tell`).
## On its own (placed straight into an area as decor) it watches the player itself. A host (an
## enemy) sets `fed` and feeds `target`, `has_target` and `tell` each step, like a Rig, and calls
## hit(). In the editor it shows its rest pose, looking a little left.

const WHITE_SHADER: Shader = preload("res://fx/eye_white.gdshader")
const IRIS_SHADER: Shader = preload("res://fx/eye_iris.gdshader")
## How long a twitch holds before the iris comes back (s).
const SACCADE_HOLD: Vector2 = Vector2(0.12, 0.35)

@export var def: EyeDef:
	set(v):
		def = v
		_restyle()

## Set by a host that feeds target / has_target / tell itself; off: it watches the player.
var fed: bool = false
var target: Vector2 = Vector2.ZERO
var has_target: bool = false
## 0 to 1 while the host winds up (the pupil opens toward pupil_tell).
var tell: float = 0.0

var _white: Node2D
var _iris: Node2D
var _top: Node2D
var _white_mat: ShaderMaterial
var _iris_mat: ShaderMaterial
var _top_mat: ShaderMaterial
var _area: Area
var _off: Vector2 = Vector2.ZERO  ## the iris's offset from the middle (px)
var _off_v: Vector2 = Vector2.ZERO
var _pupil: float = 0.4
var _hit_k: float = 0.0
var _jit: Vector2 = Vector2.ZERO  ## the twitch's offset (px)
var _jit_left: float = 0.0
var _next_saccade: float = 1.0
var _t: float = 0.0
var _seed: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_seed = _rng.randf() * 100.0
	_build()
	_restyle()
	var d: EyeDef = _def()
	_pupil = d.pupil_base
	if Engine.is_editor_hint():
		_off = Vector2(-0.5 * (d.radius - _iris_r(d)), 0.0)
		_apply(d)
		return
	_next_saccade = _saccade_wait(d)
	_area = Area.current(self)
	if _area != null:
		for m: ShaderMaterial in [_white_mat, _iris_mat, _top_mat]:
			_area.track_look(m, self)


func _exit_tree() -> void:
	if _area != null:
		for m: ShaderMaterial in [_white_mat, _iris_mat, _top_mat]:
			_area.untrack_look(m)
		_area = null


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		_restyle()  # defs don't say when a field changes in the inspector; a few eyes: cheap
		return
	_step(delta)


## The host was hit: the pupil snaps small, then relaxes.
func hit() -> void:
	var d: EyeDef = _def()
	_hit_k = 1.0
	_pupil = d.pupil_hit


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


## Where the iris wants to be with no twitch: look_offset when the target is within sight, else
## the middle, or a slow wander (`t`: seconds, `phase`: the eye's own) with idle_wander on.
static func want_offset(d: EyeDef, to_target: Vector2, seen: bool, t: float, phase: float) -> Vector2:
	var ir: float = _iris_r(d)
	if seen and to_target.length() <= d.sight:
		return look_offset(to_target, d.radius, ir, d.look_reach)
	if not d.idle_wander:
		return Vector2.ZERO
	var max_len: float = (d.radius - ir) * d.look_reach
	var w: Vector2 = Vector2(sin(t * 0.37 + phase) + 0.4 * sin(t * 0.91 + phase * 2.0),
		0.6 * sin(t * 0.29 + phase * 3.0))
	return w.limit_length(1.0) * max_len * 0.7


static func _iris_r(d: EyeDef) -> float:
	return d.radius * d.iris_size


# ---------------- each step ----------------

func _step(delta: float) -> void:
	var d: EyeDef = _def()
	_t += delta
	if not fed:
		var c: Combat = Combat.current
		has_target = c != null and c.player != null and is_instance_valid(c.player)
		if has_target:
			target = c.player.global_position
	var to_t: Vector2 = to_local(target) if has_target else Vector2.ZERO
	var seen: bool = has_target and to_t.length() <= d.sight
	var want: Vector2 = want_offset(d, to_t, has_target, _t, _seed)
	# Twitches: now and then the iris jumps a little off, holds, and comes back.
	var max_len: float = (d.radius - _iris_r(d)) * d.look_reach
	if d.saccade_every > 0.0 and d.saccade_size > 0.0:
		_next_saccade -= delta
		if _next_saccade <= 0.0:
			_jit = Vector2.from_angle(_rng.randf() * TAU) * max_len * d.saccade_size * _rng.randf_range(0.5, 1.0)
			_jit_left = _rng.randf_range(SACCADE_HOLD.x, SACCADE_HOLD.y)
			_next_saccade = _saccade_wait(d)
	if _jit_left > 0.0:
		_jit_left -= delta
		want += _jit
	want = want.limit_length(max_len)
	# A damped spring (a touch under critical, so it settles with a hint of overshoot); slower
	# drifting home when it has nothing to look at.
	var w: float = d.look_speed * (1.0 if seen or d.idle_wander else 0.3)
	_off_v += ((want - _off) * w * w - _off_v * 1.7 * w) * delta
	_off += _off_v * delta
	_off = _off.limit_length(d.radius - _iris_r(d))
	# The pupil.
	if _hit_k > 0.0:
		_hit_k = maxf(_hit_k - delta / maxf(d.pupil_hit_time, 0.01), 0.0)
	var dist: float = to_t.length() if seen else INF
	var p_want: float = pupil_size(d, dist, _hit_k, tell)
	_pupil = lerpf(_pupil, p_want, 1.0 - exp(-d.pupil_speed * delta))
	_apply(d)


func _saccade_wait(d: EyeDef) -> float:
	return d.saccade_every * _rng.randf_range(0.5, 1.5) if d.saccade_every > 0.0 else INF


## The live uniforms (where the iris is, how flat, the pupil).
func _apply(d: EyeDef) -> void:
	if _iris_mat == null:
		return
	var ir: float = _iris_r(d)
	var l: float = _off.length()
	_iris_mat.set_shader_parameter(&"iris_at", _off / d.radius)
	_iris_mat.set_shader_parameter(&"squash_dir", _off / l if l > 0.001 else Vector2.RIGHT)
	_iris_mat.set_shader_parameter(&"squash_k", squash_of(l, d.radius - ir, d.squash))
	_iris_mat.set_shader_parameter(&"pupil", _pupil)


# ---------------- building ----------------

func _def() -> EyeDef:
	if def == null:
		def = EyeDef.new()
	return def


func _build() -> void:
	if _white != null:
		return
	_white_mat = ShaderMaterial.new()
	_white_mat.shader = WHITE_SHADER
	_iris_mat = ShaderMaterial.new()
	_iris_mat.shader = IRIS_SHADER
	_top_mat = ShaderMaterial.new()
	_top_mat.shader = WHITE_SHADER
	_top_mat.set_shader_parameter(&"part", 1)
	_white = _layer(_white_mat)
	_iris = _layer(_iris_mat)
	_top = _layer(_top_mat)


func _layer(m: ShaderMaterial) -> Node2D:
	var n: Node2D = Node2D.new()
	n.material = m
	n.draw.connect(_draw_quad.bind(n))
	add_child(n, false, INTERNAL_MODE_FRONT)
	return n


## Each layer is one quad over the white (and a little past it, for the outline's edge); the
## shaders work in the white's space from its UV.
func _draw_quad(n: Node2D) -> void:
	var e: float = _def().radius * _ext()
	n.draw_colored_polygon(
		PackedVector2Array([Vector2(-e, -e), Vector2(e, -e), Vector2(e, e), Vector2(-e, e)]),
		Color.WHITE,
		PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]))


func _ext() -> float:
	return 1.0 + 3.0 / maxf(_def().radius, 1.0)


## The def's look onto the materials (and a redraw: the radius may have changed).
func _restyle() -> void:
	if _white_mat == null:
		return
	var d: EyeDef = _def()
	var ext: float = _ext()
	var ol: float = d.outline / d.radius
	for m: ShaderMaterial in [_white_mat, _top_mat]:
		m.set_shader_parameter(&"ext", ext)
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
	_iris_mat.set_shader_parameter(&"ext", ext)
	_iris_mat.set_shader_parameter(&"clip_r", 1.0 - ol * 0.6)
	_iris_mat.set_shader_parameter(&"iris_r", d.iris_size)
	_iris_mat.set_shader_parameter(&"use_tex", d.iris_texture != null)
	_iris_mat.set_shader_parameter(&"iris_tex", d.iris_texture)
	_iris_mat.set_shader_parameter(&"iris_dark", d.iris_dark)
	_iris_mat.set_shader_parameter(&"iris_light", d.iris_light)
	_iris_mat.set_shader_parameter(&"use_ramp", d.iris_ramp != null)
	_iris_mat.set_shader_parameter(&"ramp", d.iris_ramp)
	_iris_mat.set_shader_parameter(&"pupil_color", d.pupil_color)
	_iris_mat.set_shader_parameter(&"seed", _seed)
	if Engine.is_editor_hint():
		_pupil = d.pupil_base
		_off = Vector2(-0.5 * (d.radius - _iris_r(d)), 0.0)
	_apply(d)
	for n: Node2D in [_white, _iris, _top]:
		n.queue_redraw()
