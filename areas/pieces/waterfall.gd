@tool
class_name Waterfall
extends Node2D
## A waterfall (plans/waterfall.md): flat colour, cel shaded. The piece's position is the middle of
## the lip; the sheet leaves it `width` wide, arcs `lip_push` px out (+x; flip the piece with a
## negative x scale to fall the other way) in a short curve, then falls straight, `spread` px wider
## by the bottom. It ends at the water or terrain under it (with `find_bottom`), else `length` px
## down. Drawn as one strip with fx/fall.gdshader in its own space (it doesn't swim when the camera
## moves) and lit with its layer's look (Area.track_look) unless the look glows. Shows in the editor
## (ending at water there; terrain is found in play).
## Where it lands (WF2): its look's foam, mist and spray effects loop at the bottom (and a landing
## splash on terrain); on water, a foam band of flat patches spreads out on the surface and the water
## gets drawn-only ripples there (Water.stir: the springs are never pushed, so it stays calm).
## WF3: bodies in the fall block the water (a gap below them: their path in the flow's own space,
## one smooth curve that falls away with the flow; never in its top `cut_from` px), it splashes off them all the while (`body_entered` /
## `body_exited` for a hazard later), shots crossing it splash, the bottom sways
## with the wind, it runs wider and faster while the area is wet, and it roars by distance. On a back
## layer (`detail` AUTO) it's far: the shader alone, its mist drawn in the shader, no particles.
## `occlude` FADE or OUTLINE keeps the player readable behind a fall on a front layer.

signal body_entered(body: Node2D)
signal body_exited(body: Node2D)

enum Detail { AUTO, FULL, FAR }

const SHADER: Shader = preload("res://fx/fall.gdshader")
const SHADER_REFRACT: Shader = preload("res://fx/fall_refract.gdshader")
const WATER_LOOK: FallDef = preload("res://content/falls/water.tres")
## How far below it to look for water or terrain (px).
const FIND_RANGE: float = 3000.0
## The sheet runs this far under the water's surface, so its end hides under the water.
const SINK: float = 10.0
## The arc's drop: this many times lip_push, plus ARC_MIN.
const ARC_DROP_K: float = 2.5
const ARC_MIN: float = 12.0
const ARC_ROWS: int = 8
## Rows below the arc are about this far apart (px).
const ROW_STEP: float = 40.0

@export_range(2, 2000, 1, "suffix:px") var width: float = 60.0:
	set(v):
		width = v
		_reshape()
## How far it falls when nothing is found under it (or `find_bottom` is off).
@export_range(10, 4000, 1, "suffix:px") var length: float = 300.0:
	set(v):
		length = v
		_reshape()
## Ends at the water or terrain under it (water in the editor too; terrain once playing).
@export var find_bottom: bool = true:
	set(v):
		find_bottom = v
		_reshape()
## How much wider it is at the bottom (px).
@export_range(0, 1000, 1, "suffix:px") var spread: float = 20.0:
	set(v):
		spread = v
		_reshape()
## How far it arcs out from the lip before falling straight (px).
@export_range(0, 400, 1, "suffix:px") var lip_push: float = 18.0:
	set(v):
		lip_push = v
		_reshape()
## FULL: particles at the bottom; FAR: the shader alone (a distant fall); AUTO: far on back layers.
@export var detail: Detail = Detail.AUTO:
	set(v):
		detail = v
		_restyle()
## In front of the player (a front layer): FADE or OUTLINE (Occluder); NONE: nothing.
@export var occlude: Occluder.Mode = Occluder.Mode.NONE
## Oil (OS2's hook): how polluted it is, 0..1. Moves the film's creep up the fall and the oily pool's
## film together (0: none on either; 1: the look's creep and the pool's own film). set_pollution;
## tween that to make it climb or recede.
@export_range(0, 1, 0.01) var pollution: float = 1.0:
	set(v):
		pollution = clampf(v, 0.0, 1.0)
		_apply_pollution()
## Its look: content/falls/water.tres (the default), content/falls/oil.tres, lava later.
@export var look: FallDef:
	set(v):
		if look != null and look.changed.is_connected(_restyle):
			look.changed.disconnect(_restyle)
		look = v
		if look != null:
			look.changed.connect(_restyle)
		_restyle()

var _sheet: Node2D
var _copy: BackBufferCopy  ## a fresh screen copy before the sheet when it refracts
var _mat: ShaderMaterial
var _area: Area
var _t: float = 0.0
## How far it falls as drawn (length, or to what's under it), and what it ends on.
var fall_length: float = 300.0
var lands_in: Water
var _followed_x: float = NAN  ## global x of the bottom when it last followed the water
var _ground_y: float = NAN  ## global y of the terrain under it (NAN: none found yet)
## The bottom (playing only): slot ("foam", "mist", "spray", "landing") → AmbientEffect.
var bottom: Dictionary = {}
var patches: Array[Dictionary] = []  ## the foam band on the water
var _band: Node2D
var _band_mat: ShaderMaterial
var _band_acc: float = 0.0
var _band_side: float = 1.0
var _stir_water: Water
var _stir_id: int = 0
var _churned: Water  ## the oily pool it churns (OS2)
var _pool_film_full: float = NAN  ## the pool's own film_amount, before any pollution
var _built: bool = false
## Most foam band patches at once.
const MAX_PATCHES: int = 48
## The bottom's effects (and their rates) are for a fall this wide; wider ones get more.
const BOTTOM_WIDTH: float = 60.0
## Most particles each bottom effect keeps at once (for a BOTTOM_WIDTH fall; wider: more).
const BOTTOM_CAPS: Dictionary = { "foam": 80, "mist": 24, "spray": 40, "landing": 40 }
## Gaps (plans/waterfall-gap.md): up to this many bodies' trails at once (the player first), each
## up to MAX_SAMPLES samples (the shader's array is both), one added when the body has moved
## SAMPLE_MOVE px or SAMPLE_EVERY s has passed.
const MAX_TRAILS: int = 2
const MAX_SAMPLES: int = 24
const SAMPLE_MOVE: float = 1.0
const SAMPLE_EVERY: float = 1.0 / 30.0
## A medium fall (for the roar's size): this wide × this long.
const ROAR_SIZE: float = 60.0 * 250.0
const ROAR_UNDER: float = 0.35  ## the roar's gain with the player under water
## Oil: the churn on the pool reaches this many times the bottom's width.
const CHURN_K: float = 3.0

## The bodies' paths through the sheet: body instance id → { samples (oldest first: { x, y (the
## sheet's UV space), t (the clock), s (its phase: travel(y) − t) }; the newest is the body now,
## frozen when it leaves), r (the gap's half width), open (still in it) }. The gap is the water that
## passed the body's height while it was there (FallDef.gap_distance). In order: the player first.
var trails: Dictionary = {}
var _trail_order: Array[int] = []
var _inside: Dictionary = {}  ## body instance id → { body, splash (s since its last splash) }
var _sway: float = 0.0  ## the bottom's sway now (px)
var _wet: float = 0.0  ## the area's wetness, eased
var _wet_t: float = 0.0
var shot_fx: FxBudget = FxBudget.new(8.0, 4.0)
var _setup: bool = false
var _roaring: bool = false


func _ready() -> void:
	fold_scale()
	_mat = ShaderMaterial.new()
	# The sheet is an internal child (never saved; the area's light leaves it alone, so it keeps
	# its own shader).
	# With refract on, the sheet reads the screen; a copy made right before it keeps that the scene
	# behind (the back buffer may hold an effect group's own drawing otherwise).
	_copy = BackBufferCopy.new()
	_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(_copy, false, INTERNAL_MODE_FRONT)
	_sheet = Node2D.new()
	_sheet.material = _mat
	_sheet.draw.connect(_draw_sheet)
	add_child(_sheet, false, INTERNAL_MODE_FRONT)
	_restyle()
	if Engine.is_editor_hint():
		set_physics_process(false)
		set_notify_transform(true)
		return
	_area = Area.current(self)
	if _area != null:
		_area.track_look(_mat, self)
		if not _area.falls.has(self):
			_area.falls.append(self)
	if occlude == Occluder.Mode.FADE or occlude == Occluder.Mode.OUTLINE:
		var o: Occluder = Occluder.new()
		o.mode = occlude
		o.targets = [self]
		add_child(o, false, INTERNAL_MODE_BACK)
	elif occlude != Occluder.Mode.NONE:
		push_warning("Waterfall: occlude %s isn't supported (only FADE or OUTLINE)" % Occluder.Mode.keys()[occlude])


func _exit_tree() -> void:
	if _area != null and _mat != null:
		_area.untrack_look(_mat)
		_area.falls.erase(self)
	_clear_bottom()
	for st: Dictionary in _inside.values():
		_end_foam(st)
	_inside.clear()
	if _roaring:
		Sfx.hold(_roar_key(), L().roar, false)
		_roaring = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_reshape()
		if Engine.is_editor_hint():
			fold_scale.call_deferred()


## Resizing (the select box): the box r in its own space (from edit_rect) sets `width` (by how
## much wider it got), `length` (by how much longer) and moves the lip with the box's top and
## middle. Scale is never used, see fold_scale.
func resize_to(r: Rect2) -> void:
	r = r.abs()
	var was: Rect2 = edit_rect()
	width = maxf(width + r.size.x - was.size.x, 2.0)
	length = maxf(length + r.size.y - was.size.y, 10.0)
	position = transform * Vector2(r.get_center().x - was.get_center().x, r.position.y - was.position.y)


## The fields resize_to changes (the select box keeps them for undo).
func resize_fields() -> Array[StringName]:
	return [&"width", &"length"]


## A scale (an old scene, Godot's scale tool, the inspector) goes into the fields and back to 1, so
## the sheet's look (foam, brush, rows) stays in real px.
func fold_scale() -> void:
	var k: Vector2 = scale.abs()  # a flip (-1) stays: only the size goes into the fields
	if k.is_equal_approx(Vector2.ONE) or is_zero_approx(k.x) or is_zero_approx(k.y):
		return
	var flip: Vector2 = scale.sign()
	scale = flip
	width = width * k.x
	spread = spread * k.x
	lip_push = lip_push * k.x
	length = length * k.y


func L() -> FallDef:
	return look if look != null else WATER_LOOK


func _process(delta: float) -> void:
	var l: FallDef = L()
	# Wet: it runs faster by running its clock faster (changing the speed would jump the pattern).
	_t += delta * (l.wet_speed_k(_wet) if not Engine.is_editor_hint() else 1.0)
	_mat.set_shader_parameter(&"time", _t)
	if Engine.is_editor_hint():
		return
	_follow_water()
	if _band != null:
		_step_band(delta)
	if not trails.is_empty():
		step_trails()
	_follow_wind(delta)
	_follow_wet(delta)
	_roar()


func _physics_process(delta: float) -> void:
	shot_fx.refill(delta)
	if not _setup:
		# Terrain is found once the physics space is ready (the first physics frame).
		_setup = true
		if find_bottom:
			_ground_y = _find_ground()
			_reshape()
		_build_bottom()
	if not is_far():
		_watch_bodies(delta)


## Far: the shader alone (no particles, no parting, no roar): set, or AUTO on a back layer.
func is_far() -> bool:
	if detail != Detail.AUTO:
		return detail == Detail.FAR
	return is_inside_tree() and Area._depth_above(self) < 0.0


## The fall's width at the lip now (wider while wet).
func width_now() -> float:
	return width * L().wet_width_k(_wet)


## Own space → the sheet's UV space (across from the centre line, the arc and sway taken off; down).
func to_sheet(local: Vector2) -> Vector2:
	var y: float = local.y
	return Vector2(local.x - arc_x(y, lip_push, arc_drop(lip_push)) - FallDef.sway_at(y, fall_length, _sway), y)


## True when a point in the sheet's UV space is on the sheet (`grow` px past its sides).
func on_sheet(uv: Vector2, grow: float = 0.0) -> bool:
	return uv.y >= 0.0 and uv.y <= fall_length and absf(uv.x) <= half_width(uv.y, width_now(), spread, fall_length) + grow


## True when global p is on the sheet.
func covers_global(gp: Vector2) -> bool:
	return on_sheet(to_sheet(to_local(gp)))


## The bodies near it: going in or out splashes (and signals); inside, they splash and block the water.
func _watch_bodies(delta: float) -> void:
	var c: Combat = Combat.current
	if c == null:
		return
	var seen: Dictionary = {}
	if c.player != null and not c.player.dead:
		_watch_one(c.player, c.player.radius(), delta, seen)
	for e: Enemy in c.enemies:
		if e.alive():
			_watch_one(e, e.def.radius, delta, seen)
	for id: int in _inside.keys():
		if not seen.has(id):
			leave(id)


## The body `id` left the fall: a splash, its gap's top falls away, its foam stops.
func leave(id: int) -> void:
	if not _inside.has(id):
		return
	var st: Dictionary = _inside[id]
	_inside.erase(id)
	end_trail(id)
	_end_foam(st)
	var b: Variant = st.body
	if is_instance_valid(b):
		_splash_at((b as Node2D).global_position, 0.6)
		body_exited.emit(b)


## The body foam stops making new foam and goes once what's there has faded.
func _end_foam(st: Dictionary) -> void:
	var ae: Variant = st.get("foam")
	if ae == null or not is_instance_valid(ae):
		return
	(ae as AmbientEffect).playing = false
	if is_inside_tree():
		get_tree().create_timer(1.2).timeout.connect((ae as AmbientEffect).queue_free)
	else:
		(ae as AmbientEffect).queue_free()


## Foam churning on top of a body in the fall, drawn just over it.
func _start_foam(b: Node2D, r: float) -> AmbientEffect:
	var e: EffectDef = L().body_foam_effect
	if e == null or is_far():
		return null
	var ae: AmbientEffect = AmbientEffect.new()
	ae.name = "BodyFoam"
	ae.effect = FallDef.fit_effect(e, r * 4.0)
	ae.rate_scale = clampf(r / 10.0, 0.8, 1.5)
	ae.cap = 40
	add_child(ae, false, INTERNAL_MODE_BACK)
	_follow(ae, b, r)
	return ae


## Keeps the body foam on the body's top and over it: above the highest z of anything drawn in it
## (a rig's parts have their own z), looked up again now and then.
func _follow(ae: AmbientEffect, b: Node2D, r: float) -> void:
	ae.global_position = b.global_position + Vector2(0.0, -r * 0.6)
	ae.z_as_relative = false
	var t: float = float(ae.get_meta(&"z_t", -1.0))
	if t < 0.0 or _t - t > 0.5 or t > _t:
		ae.set_meta(&"z_t", _t)
		ae.z_index = mini(top_z(b) + 1, RenderingServer.CANVAS_ITEM_Z_MAX)


## The highest z anything drawn in `n` (itself and every visible canvas item under it) draws at.
static func top_z(n: Node) -> int:
	var z: int = Occlusion.effective_z(n) if n is CanvasItem else RenderingServer.CANVAS_ITEM_Z_MIN
	for c: Node in n.get_children():
		if c is CanvasItem and (c as CanvasItem).visible:
			z = maxi(z, top_z(c))
	return z


func _watch_one(b: Node2D, r: float, delta: float, seen: Dictionary) -> void:
	var uv: Vector2 = to_sheet(to_local(b.global_position))
	if not on_sheet(uv, r * 0.5):
		return
	var id: int = b.get_instance_id()
	seen[id] = true
	var l: FallDef = L()
	if not _inside.has(id):
		# no foam churning on the player's top (enemies keep theirs)
		var foam: AmbientEffect = null if b is Player else _start_foam(b, r)
		_inside[id] = { "body": b, "splash": l.splash_every, "foam": foam }
		_splash_at(b.global_position, 0.6)
		body_entered.emit(b)
	var st: Dictionary = _inside[id]
	if st.foam != null and is_instance_valid(st.foam):
		_follow(st.foam, b, r)
	# The water keeps splashing off its top while it's in the fall.
	st.splash += delta
	if st.splash >= l.splash_every:
		st.splash = 0.0
		_splash_at(b.global_position + Vector2(0.0, -r), 0.35)
	# It blocks the water: its path is the gap below it.
	track(id, uv - Vector2(0.0, r * l.gap_lift), r * l.gap_size)


func _splash_at(gp: Vector2, power: float) -> void:
	var e: EffectDef = L().enter_effect
	if e != null and Combat.current != null:
		Combat.current.fx.play(e, { "at": gp, "dir": Vector2.UP, "power": power })


## A shot moved from global `from` to `to`: crossing the sheet's edge (either way) splashes a
## little; the shot carries on. Bullets call this for every fall in the area. True when it splashed.
func shot_through(from: Vector2, to: Vector2) -> bool:
	if is_far() or covers_global(from) == covers_global(to):
		return false
	if not shot_fx.take():
		return false
	var e: EffectDef = L().shot_effect
	if e != null and Combat.current != null:
		Combat.current.fx.play(e, { "at": to, "dir": Vector2.UP, "power": 0.3 })
	return true


## The body `id` is at uv (the sheet's UV space) now: its trail's newest sample follows it, and a
## new one is kept when it has moved SAMPLE_MOVE px or SAMPLE_EVERY s has passed. `half_w`: the gap's
## half width. Nothing is cut above `cut_from` (a body up there ends its trail).
func track(id: int, uv: Vector2, half_w: float) -> void:
	var l: FallDef = L()
	if uv.y < l.cut_from:
		end_trail(id)
		return
	var now: Dictionary = { "x": uv.x, "y": uv.y, "t": _t, "s": FallDef.travel_time(uv.y, l.speed, l.accel) - _t }
	var tr: Dictionary = trails.get(id, {})
	if tr.is_empty() or not tr.open:
		if not tr.is_empty():
			_drop_trail(id)  # (back in: a new path)
		elif trails.size() >= MAX_TRAILS and not _drop_a_closed_trail():
			return
		tr = { "samples": [now, now.duplicate()], "r": half_w, "open": true }
		trails[id] = tr
		_trail_order.append(id)
	var sm: Array = tr.samples
	tr.r = half_w
	sm[-1] = now
	var prev: Dictionary = sm[-2]
	if Vector2(now.x - prev.x, now.y - prev.y).length() > SAMPLE_MOVE or now.t - prev.t > SAMPLE_EVERY:
		sm.append(now.duplicate())
	FallDef.clamp_phases(sm)
	_trim(sm)
	_send_trails()


## The body left (or rose above cut_from): its newest sample stays where it was, so the water after
## falls again and the gap's top falls away with the flow.
func end_trail(id: int) -> void:
	if trails.has(id):
		trails[id].open = false


## Old samples whose water has gone past the bottom go; a full trail drops every other one of its
## older half (so long trails stay smooth) rather than its oldest.
func _trim(sm: Array) -> void:
	var gone: float = _phase_gone()
	while sm.size() > 3 and float(sm[1].s) > gone:
		sm.pop_front()
	while sm.size() > MAX_SAMPLES:
		var half: int = (sm.size() - 2) / 2
		for k: int in range(half - 1, 0, -2):
			sm.remove_at(k)
		if sm.size() > MAX_SAMPLES:
			sm.remove_at(1)


## A phase above this is water that has gone past the bottom (and its taper).
func _phase_gone() -> float:
	var l: FallDef = L()
	return FallDef.travel_time(fall_length + 20.0, l.speed, l.accel) - _t


func _drop_trail(id: int) -> void:
	trails.erase(id)
	_trail_order.erase(id)


func _drop_a_closed_trail() -> bool:
	for id: int in _trail_order:
		if not trails[id].open:
			_drop_trail(id)
			return true
	return false


## Drops trails whose gap has fallen off the bottom.
func step_trails() -> void:
	var gone: float = _phase_gone()
	for id: int in _trail_order.duplicate():
		var tr: Dictionary = trails[id]
		if not tr.open and float(tr.samples[-1].s) > gone:
			_drop_trail(id)
		else:
			_trim(tr.samples)
	_send_trails()


## The gap's distance at uv (the sheet's UV space; px, negative inside), nearest body.
func gap_distance(uv: Vector2) -> float:
	var l: FallDef = L()
	var tr: float = FallDef.travel_time(uv.y, l.speed, l.accel)
	var v: float = FallDef.speed_at(uv.y, l.speed, l.accel)
	var d: float = INF
	for id: int in _trail_order:
		var t: Dictionary = trails[id]
		d = minf(d, FallDef.gap_distance(t.samples, t.r, uv.x, uv.y, tr, _t, v, l.gap_reach, l.gap_round))
	return d


## True when uv (the sheet's UV space) is in a gap: water a body blocked, below it.
func gap_at(uv: Vector2) -> bool:
	return gap_distance(uv) < 0.0


func _send_trails() -> void:
	if _mat == null:
		return
	var arr: PackedVector4Array = PackedVector4Array()
	arr.resize(MAX_TRAILS * MAX_SAMPLES)
	var starts: PackedInt32Array = PackedInt32Array([0, 0])
	var counts: PackedInt32Array = PackedInt32Array([0, 0])
	var k: int = 0
	for slot: int in mini(_trail_order.size(), MAX_TRAILS):
		var t: Dictionary = trails[_trail_order[slot]]
		starts[slot] = k
		for smp: Dictionary in t.samples:
			arr[k] = Vector4(smp.x, smp.y, smp.s, t.r)
			k += 1
		counts[slot] = t.samples.size()
	_mat.set_shader_parameter(&"trail", arr)
	_mat.set_shader_parameter(&"trail_start", starts)
	_mat.set_shader_parameter(&"trail_count", counts)


## The bottom leans with the area's wind there (eased; the sheet is redrawn when it moves).
func _follow_wind(delta: float) -> void:
	var target: float = 0.0
	if _area != null and L().sway > 0.0:
		var w: Dictionary = _area.wind()
		if not w.is_empty():
			target = L().sway_for(Area.wind_from(w, to_global(bottom_point()), Area.wind_clock()).x)
	var next: float = lerpf(_sway, target, 1.0 - exp(-delta * 2.0))
	if absf(next - _sway) > 0.02 or (absf(next) < 0.02 and _sway != 0.0):
		_sway = next if absf(next) >= 0.02 else 0.0
		_sheet.queue_redraw()


## The area's wetness, eased; the width follows it.
func _follow_wet(delta: float) -> void:
	_wet_t -= delta
	if _wet_t > 0.0 or _area == null:
		return
	_wet_t = 0.5
	var w: float = _area.wet_now()
	if absf(w - _wet) > 0.01:
		_wet = lerpf(_wet, w, 0.5) if absf(w - _wet) > 0.02 else w
		_reshape()


func _roar_key() -> String:
	return "fall:%d" % get_instance_id()


## The roar by the player's distance to the sheet (bigger falls louder and heard further; muffled
## while the player's under water). Far falls don't roar.
func _roar() -> void:
	var l: FallDef = L()
	var c: Combat = Combat.current
	var gain: float = 0.0
	if l.roar != &"" and not is_far() and c != null and c.player != null:
		var pp: Vector2 = c.player.global_position
		gain = l.roar_gain(distance_to_sheet(pp), fall_size())
		if gain > 0.0 and Water.submerged_in(_area, pp, 20.0) > 0.5:
			gain *= ROAR_UNDER
	if gain > 0.0:
		Sfx.hold(_roar_key(), l.roar, true)
		Sfx.hold_gain(_roar_key(), gain)
		_roaring = true
	elif _roaring:
		Sfx.hold(_roar_key(), l.roar, false)
		_roaring = false


## How big it is next to a medium fall (60 × 250).
func fall_size() -> float:
	return (width_now() + spread * 0.5) * fall_length / ROAR_SIZE


## Global distance from gp to the sheet's box (0 on it).
func distance_to_sheet(gp: Vector2) -> float:
	var r: Rect2 = global_transform * occlusion_rect()
	var q: Vector2 = Vector2(clampf(gp.x, r.position.x, r.end.x), clampf(gp.y, r.position.y, r.end.y))
	return gp.distance_to(q)


## The sheet's box in its own space (the Occluder counts by it; the roar measures to it).
## Its box in its own space for the select box (the sheet is an internal child).
func edit_rect() -> Rect2:
	return occlusion_rect().grow(L().edge_foam * 0.5 + L().brush_out)


func occlusion_rect() -> Rect2:
	var hb: float = half_width(fall_length, width_now(), spread, fall_length)
	var x0: float = minf(0.0, lip_push + _sway) - hb
	var x1: float = maxf(0.0, lip_push + _sway) + hb
	return Rect2(x0, 0.0, x1 - x0, fall_length)


## What it lands on: "water", "ground" or "" (nothing found: it ends in the air).
func lands() -> String:
	if lands_in != null:
		return "water"
	if find_bottom and not is_nan(_ground_y) and not is_nan(fall_to(global_position.y, NAN, _ground_y, NAN)):
		return "ground"
	return ""


## Where the bottom's effects sit (own space): at the water's surface or the ground under the end.
func bottom_point() -> Vector2:
	return Vector2(lip_push, fall_length - (SINK if lands_in != null else 0.0))


## The sheet's width at the bottom (px).
func bottom_width() -> float:
	return half_width(fall_length, width_now(), spread, fall_length) * 2.0


func _clear_bottom() -> void:
	for ae: Node in bottom.values():
		if is_instance_valid(ae):
			ae.queue_free()
	bottom.clear()
	if is_instance_valid(_stir_water):
		_stir_water.unstir(_stir_id)
	_stir_water = null
	if is_instance_valid(_churned):
		_churned.set_churn(0.0, 0.0, 0.0)
	_churned = null
	if _band != null:
		if _area != null and _band_mat != null:
			_area.untrack_look(_band_mat)
		_band.queue_free()
		_band = null
	patches.clear()


## Starts the bottom's effects for where it lands (again, when the look changes).
func _build_bottom() -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	_clear_bottom()
	_built = true
	if is_far():
		return
	var l: FallDef = L()
	var where: String = lands()
	var bw: float = bottom_width()
	var at: Vector2 = bottom_point()
	var effects: Dictionary = l.bottom_effects(where)
	for slot: String in effects:
		var ae: AmbientEffect = AmbientEffect.new()
		ae.name = "Bottom_" + slot
		ae.effect = FallDef.fit_effect(effects[slot], bw)
		ae.position = at
		ae.rate_scale = maxf(bw / BOTTOM_WIDTH, 0.3)
		ae.margin = 200.0 + bw
		ae.cap = int(BOTTOM_CAPS.get(slot, 60) * maxf(bw / BOTTOM_WIDTH, 1.0))
		if slot == "mist":
			ae.modulate.a = l.mist_alpha
		if slot != "spray":  # (spray falls back behind the water and is gone)
			_over_water(ae)
		add_child(ae, false, INTERNAL_MODE_BACK)
		bottom[slot] = ae
	if where == "water":
		_stir_water = lands_in
		_stir_id = lands_in.stir(to_global(at).x, bw * 2.5, l.stir)
		if l.film != null and lands_in.film != null:
			_churned = lands_in
			lands_in.set_churn(to_global(at).x, bw * CHURN_K, 1.0)
			_feed_pool()
		_band = Node2D.new()
		_band.name = "FoamBand"
		_over_water(_band)
		if l.takes_light() and _area != null:
			_band_mat = ShaderMaterial.new()
			_band_mat.shader = load("res://fx/depth.gdshader")
			_band.material = _band_mat
			_area.track_look(_band_mat, self)
		_band.draw.connect(_draw_band)
		add_child(_band, false, INTERNAL_MODE_BACK)


## Draws `n` over the water it lands in.
func _over_water(n: CanvasItem) -> void:
	if lands_in == null:
		return
	n.z_as_relative = lands_in.z_as_relative
	n.z_index = lands_in.z_index + 1


func _step_band(delta: float) -> void:
	var l: FallDef = L()
	var bw: float = bottom_width()
	_band_acc += l.band_rate * bw / 100.0 * delta
	while _band_acc >= 1.0:
		_band_acc -= 1.0
		_band_side = -_band_side
		if patches.size() < MAX_PATCHES:
			patches.append(FallDef.new_patch(_band_side, l.band_speed * randf_range(0.6, 1.2), l.band_life * randf_range(0.7, 1.2),
				l.band_size * randf_range(0.6, 1.3), bw * 0.5 * randf_range(0.3, 1.0)))
	patches = patches.filter(func(p: Dictionary) -> bool: return FallDef.step_patch(p, delta))
	_band.queue_redraw()


## The foam band: flat ellipses riding the water's surface.
func _draw_band() -> void:
	if not is_instance_valid(lands_in):
		return
	var at: Vector2 = bottom_point()
	var c: Color = L().foam
	var pts: PackedVector2Array = PackedVector2Array()
	pts.resize(10)
	for p: Dictionary in patches:
		var r: float = FallDef.patch_size(p)
		if r < 0.5:
			continue
		var gx: float = to_global(Vector2(at.x + p.x, at.y)).x
		var sy: float = lands_in.surface_global(gx)
		if is_nan(sy):
			continue
		var centre: Vector2 = to_local(Vector2(gx, sy))
		for i: int in 10:
			var a: float = TAU * i / 10.0
			pts[i] = centre + Vector2(cos(a) * r, sin(a) * r * 0.35)
		_band.draw_colored_polygon(pts, c)


## The sheet's centre line's x offset `y` px below the lip: starts moving out (level), ends
## `push` px out and falling straight at `drop`, straight below that. 0 when push is 0.
static func arc_x(y: float, push: float, drop: float) -> float:
	if push == 0.0 or drop <= 0.0:
		return 0.0
	var u: float = clampf(y / drop, 0.0, 1.0)
	return push * (2.0 * sqrt(u) - u)


## How far the arc drops for a lip_push.
static func arc_drop(push: float) -> float:
	return absf(push) * ARC_DROP_K + ARC_MIN


## Half the sheet's width `y` px below the lip (no wobble): `w` at the lip, `spread` wider at `len`.
static func half_width(y: float, w: float, spread_px: float, len: float) -> float:
	return w * 0.5 + spread_px * 0.5 * clampf(y / maxf(len, 1.0), 0.0, 1.0)


## How far it falls from global lip_y: to the nearest of the water's surface and the ground below it
## (global y's; NAN: not there), else `fallback`.
static func fall_to(lip_y: float, water_y: float, ground_y: float, fallback: float) -> float:
	var best: float = INF
	for y: float in [water_y, ground_y]:
		if not is_nan(y) and y > lip_y and y - lip_y < best:
			best = y - lip_y
	return best if best < INF else fallback


## The water under global x below global lip_y, or null.
func water_under(gx: float, lip_y: float) -> Water:
	if not is_inside_tree():
		return null
	var best: Water = null
	var best_y: float = INF
	for n: Node in get_tree().get_nodes_in_group(Water.GROUP):
		var w: Water = n as Water
		if w == null or not w.spans(gx):
			continue
		var s: float = w.surface_global(gx)
		if s > lip_y and s - lip_y < FIND_RANGE and s < best_y:
			best = w
			best_y = s
	return best


func _bottom_x_global() -> Vector2:
	return global_transform * Vector2(lip_push, 0.0)


func _find_ground() -> float:
	var from: Vector2 = global_transform * Vector2(lip_push, arc_drop(lip_push) * 0.5)
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, FIND_RANGE))
	var hit: Dictionary = get_world_2d().direct_space_state.intersect_ray(q)
	return (hit.position as Vector2).y if not hit.is_empty() else NAN


## Parallax scales its layer and the water's about the camera every frame (DepthLayer.place), so
## a fall on a back layer would end above or below the line the water is drawn at. Each frame it
## reaches to where the water's resting line is now, and its foam and stir follow.
func _follow_water() -> void:
	if not is_instance_valid(lands_in) or not find_bottom:
		return
	var bx: float = _bottom_x_global().x
	var to: float = lands_in.rest_global(bx) - global_position.y
	if is_nan(to) or to <= 0.0:
		return
	var fl: float = reach(to, global_scale.y)
	if absf(fl - fall_length) < 0.25 and absf(bx - _followed_x) < 0.5:
		return
	fall_length = fl
	_followed_x = bx
	_mat.set_shader_parameter(&"fall_length", fall_length)
	var at: Vector2 = bottom_point()
	for ae: Node in bottom.values():
		if is_instance_valid(ae):
			(ae as Node2D).position = at
	if is_instance_valid(_stir_water):
		_stir_water.unstir(_stir_id)
		_stir_id = _stir_water.stir(to_global(at).x, bottom_width() * 2.5, L().stir)
	if is_instance_valid(_churned):
		_churned.set_churn(to_global(at).x, bottom_width() * CHURN_K, 1.0)
	_sheet.queue_redraw()


## The fall_length (own space) that reaches `to` px down (global) at global scale `scale_y`, sunk
## SINK under the surface.
static func reach(to: float, scale_y: float) -> float:
	return to / maxf(absf(scale_y), 0.0001) + SINK


## Works out how far it falls and redraws.
func _reshape() -> void:
	if not is_node_ready():
		return
	lands_in = null
	var lip_y: float = global_position.y
	var water_y: float = NAN
	var scale_y: float = maxf(absf(global_scale.y), 0.0001)
	if find_bottom:
		var bx: float = _bottom_x_global().x
		var w: Water = water_under(bx, lip_y)
		if w != null:
			water_y = w.surface_global(bx)
		var to: float = fall_to(lip_y, water_y, _ground_y, NAN)
		if is_nan(to):
			fall_length = length
		else:
			fall_length = to / scale_y
			if w != null and is_equal_approx(to, water_y - lip_y):
				lands_in = w
				fall_length = reach(to, scale_y)
	else:
		fall_length = length
	_mat.set_shader_parameter(&"width", width_now())
	_mat.set_shader_parameter(&"far_mist", L().far_mist if is_far() else 0.0)
	_mat.set_shader_parameter(&"spread", spread)
	_mat.set_shader_parameter(&"fall_length", fall_length)
	if _copy != null:
		_copy.visible = L().refract > 0.0
	_feed_pool()
	_sheet.queue_redraw()


## Oil (OS2): with an oil look over an oily pool, the shader blends its bottom into the pool's top
## (its colour, film share and churn). Use the same OilFilmDef on both so the seam matches.
func _feed_pool() -> void:
	if _mat == null:
		return
	var oily: bool = L().film != null and lands_in != null and lands_in.film != null
	_mat.set_shader_parameter(&"pool_on", oily)
	if oily:
		_mat.set_shader_parameter(&"pool_color", lands_in.surface_color)
		_mat.set_shader_parameter(&"pool_film", lands_in.film_amount)
		_mat.set_shader_parameter(&"pool_churn", lands_in.churn())


## Sets `pollution` (0..1): the creep on the fall is the look's × p, and the pool it lands in shows
## its own film_amount × p (remembered the first time).
func set_pollution(p: float) -> void:
	pollution = p


func _apply_pollution() -> void:
	if _mat == null:
		return
	_mat.set_shader_parameter(&"creep_height", L().creep_height * pollution)
	if lands_in != null and lands_in.film != null and L().film != null:
		if is_nan(_pool_film_full):
			_pool_film_full = lands_in.film_amount
		lands_in.film_amount = _pool_film_full * pollution
	_feed_pool()


func _restyle() -> void:
	if _mat == null:
		return
	var l: FallDef = L()
	_mat.shader = SHADER_REFRACT if l.refract > 0.0 else SHADER
	l.apply(_mat)
	_reshape()
	_apply_pollution()
	if _built:
		_build_bottom()


func _draw_sheet() -> void:
	var l: FallDef = L()
	var pad: float = l.edge_wobble + l.edge_foam * 0.5 + 2.0 + l.brush_out  # (the ragged silhouette and brush reach past the side)
	if is_far():
		pad += l.far_mist * 0.8  # (the far mist is wider than the sheet)
	var drop: float = arc_drop(lip_push)
	var end: float = fall_length + 8.0  # (the ragged bottom reaches a little past it)
	var ys: PackedFloat32Array = PackedFloat32Array()
	for i: int in ARC_ROWS + 1:
		var y: float = minf(drop * float(i) / ARC_ROWS, end)
		if ys.is_empty() or y > ys[ys.size() - 1]:
			ys.append(y)
	var rest: int = ceili(maxf(end - drop, 0.0) / ROW_STEP)
	for i: int in rest:
		ys.append(drop + (end - drop) * float(i + 1) / rest)
	var n: int = ys.size()
	if n < 2:
		return
	var pts: PackedVector2Array = PackedVector2Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var cols: PackedColorArray = PackedColorArray()
	pts.resize(n * 2)
	uvs.resize(n * 2)
	cols.resize(n * 2)
	cols.fill(Color.WHITE)
	for i: int in n:
		var y: float = ys[i]
		var c: float = arc_x(y, lip_push, drop) + FallDef.sway_at(y, fall_length, _sway)
		var h: float = half_width(y, width_now(), spread, fall_length) + pad
		pts[i * 2] = Vector2(c - h, y)
		pts[i * 2 + 1] = Vector2(c + h, y)
		uvs[i * 2] = Vector2(-h, y)
		uvs[i * 2 + 1] = Vector2(h, y)
	var idx: PackedInt32Array = PackedInt32Array()
	idx.resize((n - 1) * 6)
	for i: int in n - 1:
		var a: int = i * 2
		idx[i * 6] = a
		idx[i * 6 + 1] = a + 1
		idx[i * 6 + 2] = a + 2
		idx[i * 6 + 3] = a + 1
		idx[i * 6 + 4] = a + 3
		idx[i * 6 + 5] = a + 2
	RenderingServer.canvas_item_add_triangle_array(_sheet.get_canvas_item(), idx, pts, cols, uvs)
