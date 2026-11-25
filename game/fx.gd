class_name Fx
extends Node2D
## The effects engine (port of game/vfx/vfx.js): plays EffectDefs. An effect's layers start
## together (or `at` seconds in): emitters (particles: bursts and steady rates), shapes (rings,
## discs), ribbons (tapering trails behind a host), feel (shake, hitstop, a camera punch, a screen
## flash) and shaders: over the whole screen for a while, or over the effect's own drawing (each
## such effect draws its particles inside one CanvasGroup running fx/group_effect.gdshader, its
## stages switched on in the JS order; nested groups don't work in this renderer; heat-haze's refract
## is a material on the particles that reads the screen behind). Effects marked `under` draw under
## the shots. Keeps running during hitstop.
##   play(EffectDef.find(&"ink"), { "at": p, "dir": n, "color": c, "count": 16, "power": 1.6 })
## Callers can pass: at, dir, color, count, power, radius, host (a Node2D to follow; a looping
## effect runs until it's gone or play()'s result gets "stopped" = true), set ({ size, grow, life }).

const INK: Color = Color("#0b0a12")
## Held for good, so they're not freed and reloaded (and recompiled: a hitch) between effects.
const GROUP_SHADER: Shader = preload("res://fx/group_effect.gdshader")
const REFRACT_SHADER: Shader = preload("res://fx/refract.gdshader")
const SCREEN_SHADERS: Dictionary = { &"posterize": preload("res://fx/posterize.gdshader"),
	&"halftone": preload("res://fx/halftone.gdshader") }
const CAP_OVER: int = 700
const CAP_UNDER: int = 900
## A white disc with a soft 1-texel edge: round particles draw as this, tinted. draw_circle
## builds a polygon per call and cost ~50 ms a frame with a few hundred particles; textured
## quads batch into one draw.
static var DOT: Texture2D = _make_dot(64)
## A white stroke tapering from a point (tail, left) to a round head (right): streaks draw as it,
## stretched and turned, so they batch like DOT.
static var STREAK: Texture2D = _make_streak(128, 32)
## A warm-up draw's alpha: drawn (so the shader compiles at load), too faint to see.
const WARM_ALPHA: float = 0.004

## The area's solids, for particles that `collide` (found at the first step; the effect lab sets
## its own ground).
var solids: Solids
var _solids_looked: bool = false

## A camera zoom kick (the camera reads it), dying away.
var punch: float = 0.0

var _live: Array[Dictionary] = []
var _over: Dictionary = { "parts": [], "shapes": [], "ribbons": [] }
var _under: Dictionary = { "parts": [], "shapes": [], "ribbons": [] }
var _under_node: Node2D
var _screen: CanvasLayer
var _flash: ColorRect
var _flash_t: float = 0.0
var _flash_time: float = 0.0
var _flash_alpha: float = 0.0
var _screen_fx: Array[Dictionary] = []  ## { rect, t, for }
var _t: float = 0.0
var _owned: Array[Dictionary] = []  ## instances with shaders over their own drawing

## JS shader setting names → ours.
const SHADER_PARAMS: Dictionary = { "edgeColor": "edge_color" }


func _ready() -> void:
	_under_node = Node2D.new()
	_under_node.z_index = -1  # under the shots
	_under_node.draw.connect(func() -> void: _draw_group(_under_node, _under))
	add_child(_under_node)
	_screen = CanvasLayer.new()
	_screen.layer = 2  # over the world and the halftone, under Surge and the HUD
	add_child(_screen)
	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.visible = false
	_screen.add_child(_flash)
	_warm_shaders.call_deferred()


## Draws each effect shader once, nearly invisible and a pixel big, so none compiles mid-fight
## (the first effect with its own shader was a hitch; the same idea as Afterimage._warm).
func _warm_shaders() -> void:
	if not is_inside_tree():
		return
	var held: Array[Node] = []
	var at: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * (get_viewport().get_visible_rect().size / 2.0)
	var drawer: Node2D = Node2D.new()
	drawer.draw.connect(func() -> void: dot(drawer, at, 0.5, Color(1, 1, 1, WARM_ALPHA)))
	var plain: Node2D = Node2D.new()  # the streak texture's first use, unshaded
	plain.draw.connect(func() -> void:
		streak(plain, at, 0.0, 1.0, 0.5, Color(1, 1, 1, WARM_ALPHA))
		plain.draw_set_transform(Vector2.ZERO))
	add_child(plain)
	held.append(plain)
	EffectDef.find(&"sparks")  # (loaded now, not at the first hit)
	var g: CanvasGroup = CanvasGroup.new()
	var gm: ShaderMaterial = ShaderMaterial.new()
	gm.shader = GROUP_SHADER
	g.material = gm
	g.fit_margin = 1.0
	g.clear_margin = 1.0
	g.add_child(drawer)
	add_child(g)
	held.append(g)
	var refr: Node2D = Node2D.new()
	var rm: ShaderMaterial = ShaderMaterial.new()
	rm.shader = REFRACT_SHADER
	refr.material = rm
	refr.draw.connect(func() -> void: dot(refr, at, 0.5, Color(1, 1, 1, WARM_ALPHA)))
	add_child(refr)
	held.append(refr)
	for k: StringName in SCREEN_SHADERS:
		var r: ColorRect = ColorRect.new()
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.size = Vector2.ONE
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = SCREEN_SHADERS[k]
		r.material = m
		_screen.add_child(r)
		held.append(r)
	for i: int in 3:  # a few frames, so they're surely drawn
		await get_tree().process_frame
	for n: Node in held:
		n.queue_free()


# ---------------- the old calls, now presets (as in the JS: ink() and sparks() play effects) ----------------

## A spray of droplets thrown along `dir`.
func ink(at: Vector2, dir: Vector2, color: Color, count: int, power: float = 1.0) -> void:
	play(EffectDef.find(&"ink"), { "at": at, "dir": dir, "color": color, "count": count, "power": power })


## A quick puff in every direction (muzzle flashes, small hits).
func sparks(at: Vector2, color: Color, count: int, power: float) -> void:
	play(EffectDef.find(&"sparks"), { "at": at, "color": color, "count": count, "power": power })


## The ring that opens out from a blast.
func ring(at: Vector2, radius: float, color: Color) -> void:
	play(EffectDef.find(&"blast-ring"), { "at": at, "radius": radius, "color": color })


# ---------------- playing ----------------

## Start an effect. Returns its running instance (set "stopped" = true on a looping one to end it).
func play(def: EffectDef, args: Dictionary = {}) -> Dictionary:
	if def == null:
		return {}
	HitchLog.note(&"fx", def.resource_path.get_file().get_basename())
	var host: Node2D = args.get("host")
	var d: Vector2 = args.get("dir", Vector2.RIGHT)
	var inst: Dictionary = { "def": def, "t": 0.0, "at": args.get("at", host.global_position if host != null else Vector2.ZERO),
		"dir": d.normalized() if d != Vector2.ZERO else Vector2.RIGHT,
		"color": args.get("color", def.color), "count": args.get("count", -1), "power": args.get("power", 1.0),
		"radius": args.get("radius", -1.0), "host": host, "set": args.get("set", {}), "speed": 0.0, "prev": null,
		"stopped": false, "fired": [], "acc": [] }
	var more: bool = def.loop
	for L: EffectLayer in def.layers:
		inst.fired.append(false)
		inst.acc.append(0.0)
	_own_layer(inst)
	for i: int in def.layers.size():
		var L: EffectLayer = def.layers[i]
		if L.at <= 0.0:
			_fire(inst, L)
			inst.fired[i] = true
		else:
			more = true
		if L.kind == EffectLayer.Kind.EMITTER and (L.rate > 0.0 or L.rate_by_speed):
			more = true
		if L.kind == EffectLayer.Kind.RIBBON or L.kind == EffectLayer.Kind.SHADER:
			more = true
	if more:
		_live.append(inst)
	return inst


func _group(inst: Dictionary) -> Dictionary:
	if inst.has("own"):
		return inst.own
	return _under if (inst.def as EffectDef).under else _over


## An effect with shaders over its own drawing gets its own particles, drawn inside a CanvasGroup
## whose one shader (fx/group_effect.gdshader) runs each shader layer's stage. Refract goes on the
## particles themselves (it reads the screen behind).
func _own_layer(inst: Dictionary) -> void:
	var def: EffectDef = inst.def
	var shaders: Array[EffectLayer] = []
	for L: EffectLayer in def.layers:
		if L.kind == EffectLayer.Kind.SHADER and not L.on_screen:
			shaders.append(L)
	if shaders.is_empty():
		return
	inst.own = { "parts": [], "shapes": [], "ribbons": [] }
	var drawer: Node2D = Node2D.new()
	drawer.draw.connect(func() -> void: _draw_group(drawer, inst.own))
	var top: Node2D = drawer
	var mats: Array[Dictionary] = []
	var group_mat: ShaderMaterial = null
	var reach: float = 0.0
	for L: EffectLayer in shaders:
		if L.shader == &"refract":
			var m: ShaderMaterial = ShaderMaterial.new()
			m.shader = REFRACT_SHADER
			for k: Variant in L.params:
				m.set_shader_parameter(StringName(k), L.params[k])
			drawer.material = m
			mats.append({ "mat": m, "L": L })
			continue
		if group_mat == null:
			group_mat = ShaderMaterial.new()
			group_mat.shader = GROUP_SHADER
		var stage: String = String(L.shader)
		group_mat.set_shader_parameter(StringName("use_" + stage), true)
		for k: Variant in L.params:
			var v: Variant = L.params[k]
			if v is String and (v as String).begins_with("#"):
				v = Color(v)
			group_mat.set_shader_parameter(StringName(_param_name(stage, String(k))), v)
		reach = maxf(reach, float(L.params.get("blur", L.params.get("soft", L.params.get("width", 0.0)))))
		mats.append({ "mat": group_mat, "L": L, "stage": stage })
	if group_mat != null:
		var g: CanvasGroup = CanvasGroup.new()
		g.material = group_mat
		g.fit_margin = 40.0 + reach * 3.0  # (room round the drawing for blurs and outlines)
		g.clear_margin = g.fit_margin
		g.add_child(drawer)
		top = g
	(_under_node if def.under else self).add_child(top)
	inst.own_root = top
	inst.own_drawer = drawer
	inst.own_mats = mats
	_owned.append(inst)


## A JS shader setting → its uniform in group_effect.gdshader (metaball's are bare: blur, threshold).
static func _param_name(stage: String, key: String) -> String:
	if stage == "metaball":
		return key
	var k: String = { "edgeColor": "color", "levels": "levels", "ink": "ink", "cut": "cut" }.get(key, key)
	return "%s_%s" % [stage, k]


## A layer's part of the caller's count: count × share, the fraction rounded up when roll < it.
static func share(count: int, part: float, roll: float) -> int:
	var x: float = count * part
	return int(x) + (1 if roll < x - floorf(x) else 0)


func _spread(base: float, plus: float, scales: EffectLayer.Scales, power: float) -> float:
	var all: float = power if scales == EffectLayer.Scales.ALL else 1.0
	var part: float = power if scales != EffectLayer.Scales.NONE else 1.0
	return base * all + (randf() * plus * part if plus > 0.0 else 0.0)


func _fire(inst: Dictionary, L: EffectLayer) -> void:
	match L.kind:
		EffectLayer.Kind.EMITTER:
			var n: int = share(inst.count, L.count_share, randf()) if inst.count >= 0 else L.burst
			if n > 0:
				_emit(inst, L, n)
		EffectLayer.Kind.SHAPE:
			_group(inst).shapes.append({ "at": inst.at, "t": 0.0, "life": L.life, "L": L, "fresh": true,
				"radius": inst.radius if inst.radius >= 0.0 else L.radius, "color": L.color if L.has_color else inst.color,
				"host": inst.host if L.follow else null })
		EffectLayer.Kind.RIBBON:
			_group(inst).ribbons.append({ "inst": inst, "L": L, "pts": [], "color": L.color if L.has_color else inst.color })
		EffectLayer.Kind.FEEL:
			var k: float = inst.power if L.feel_scales else 1.0
			# In the editor (the Workshop's @tool previews) there's no fight and no Tune autoload.
			var combat: Combat = null if Engine.is_editor_hint() else Combat.current
			if combat != null:
				if L.shake > 0.0:
					combat.add_shake(L.shake * k)
				if L.hitstop > 0.0:
					combat.stop = maxf(combat.stop, L.hitstop * Tune.hitstop)
			if L.punch > 0.0:
				punch = maxf(punch, L.punch * k)
			if L.flash_time > 0.0:
				_flash_time = L.flash_time
				_flash_t = 0.0
				_flash_alpha = L.flash_alpha
				_flash.color = Color(L.flash_color, L.flash_alpha)
				_flash.visible = true
		EffectLayer.Kind.SHADER:
			if L.on_screen:
				_screen_shader(L)


func _emit(inst: Dictionary, L: EffectLayer, n: int) -> void:
	var g: Dictionary = _group(inst)
	var power: float = inst.power
	var set_: Dictionary = inst.set
	var aim: float = 0.0 if L.aim == EffectLayer.Aim.FIXED else (inst.dir as Vector2).angle()
	for i: int in n:
		var a: float = randf() * TAU if L.arc >= TAU else aim + L.angle + ((randf() - 0.5) * L.arc if L.arc > 0.0 else 0.0)
		var sp: float = _spread(L.speed, L.speed_plus, L.speed_scales, power)
		var r: float = set_.get("size", _spread(L.size, L.size_plus, L.size_scales, power))
		var life: float = set_.get("life", L.life + randf() * L.life_plus)
		var p: Vector2 = inst.at
		match L.from:
			EffectLayer.From.CIRCLE:
				var fa: float = randf() * TAU
				p += Vector2.from_angle(fa) * L.from_radius * (1.0 if L.from_edge else sqrt(randf()))
				if L.aim == EffectLayer.Aim.OUT:
					a = fa + ((randf() - 0.5) * L.arc if L.arc < TAU and L.arc > 0.0 else 0.0)
			EffectLayer.From.LINE:
				p += Vector2.from_angle(aim + PI / 2.0) * (randf() - 0.5) * L.from_size.x
			EffectLayer.From.BOX:
				p += Vector2((randf() - 0.5) * L.from_size.x, (randf() - 0.5) * L.from_size.y)
		if L.jitter > 0.0:
			p += Vector2(randf() - 0.5, randf() - 0.5) * 2.0 * L.jitter
		var q: Dictionary = { "p": p, "v": Vector2.from_angle(a) * sp, "r": r, "life": life,
			"max": L.curves_over if L.curves_over > 0.0 else life, "grow": set_.get("grow", L.grow),
			"color": L.color if L.has_color else inst.color, "L": L, "rot": a, "spin": 0.0, "hits": 0, "rest": false }
		if L.particle == EffectLayer.Particle.SPLAT:  # a jagged blob: its own spikes and dips, and a turn
			q.rot = randf() * TAU
			var pts: PackedFloat32Array = []
			for k: int in L.splat_points:
				pts.append(1.0 - randf() * L.splat_rough)
			q.pts = pts
		if L.particle == EffectLayer.Particle.SPRITE and L.turn == EffectLayer.Turn.SPIN:  # tumbles
			q.rot = randf() * TAU
			q.spin = L.spin * (-1.0 if randf() < 0.5 else 1.0) * (0.5 + randf() * 0.5)
		if L.ghosts > 0:
			q.trail = PackedVector2Array()
			q.gap = 0.0
		g.parts.append(q)


func _screen_shader(L: EffectLayer) -> void:
	var shader: Shader = SCREEN_SHADERS.get(L.shader)
	if shader == null:
		return
	var rect: ColorRect = ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = shader
	for k: Variant in L.params:
		m.set_shader_parameter(StringName(k), L.params[k])
	rect.material = m
	_screen.add_child(rect)
	_screen_fx.append({ "rect": rect, "t": 0.0, "for": L.duration if L.duration > 0.0 else 1.0 })


# ---------------- every step ----------------

static func _gone(h: Node2D) -> bool:
	if not is_instance_valid(h) or not h.is_inside_tree():
		return true
	return h is Enemy and not (h as Enemy).alive()


func _physics_process(delta: float) -> void:
	_t += delta
	if not _solids_looked and not Engine.is_editor_hint():
		_solids_looked = true
		var area: Area = Area.current(self)
		if area != null and solids == null:
			solids = area.solids
	for inst: Dictionary in _live:
		var def: EffectDef = inst.def
		var h: Node2D = inst.host
		if h != null:
			if _gone(h):
				inst.stopped = true
				inst.host = null
			else:
				var now: Vector2 = h.global_position
				if inst.prev != null:
					var v: Vector2 = (now - (inst.prev as Vector2)) / maxf(delta, 0.0001)
					inst.speed = v.length()
					if v.length() > 1.0:
						inst.dir = v.normalized()
				inst.prev = now
				inst.at = now
		for i: int in def.layers.size():
			var L: EffectLayer = def.layers[i]
			if not inst.fired[i] and inst.t >= L.at and not inst.stopped:
				_fire(inst, L)
				inst.fired[i] = true
			if L.kind == EffectLayer.Kind.EMITTER and (L.rate > 0.0 or L.rate_by_speed) and inst.t >= L.at \
					and not inst.stopped and (def.loop or inst.t < L.at + L.duration):
				var r: float = L.rate
				if L.rate_by_speed:
					var k: float = clampf((inst.speed - L.rate_range.x) / maxf(1.0, L.rate_range.y - L.rate_range.x), 0.0, 1.0)
					r = lerpf(L.rate, L.rate_max, k)
				inst.acc[i] += r * delta
				var n: int = int(inst.acc[i])
				if n > 0:
					inst.acc[i] -= n
					_emit(inst, L, n)
		inst.t += delta
		inst.over = inst.stopped or (not def.loop and inst.t >= _length(def) and not (inst.fired as Array).has(false))
	_live = _live.filter(func(i: Dictionary) -> bool: return not i.over)
	_step_group(_over, delta, CAP_OVER)
	_step_group(_under, delta, CAP_UNDER)
	_step_owned(delta)
	if _flash.visible:
		_flash_t += delta
		_flash.color.a = _flash_alpha * maxf(0.0, 1.0 - _flash_t / _flash_time)
		_flash.visible = _flash_t < _flash_time
	for s: Dictionary in _screen_fx:
		s.t += delta
		if s.t >= s.for:
			(s.rect as ColorRect).queue_free()
	_screen_fx = _screen_fx.filter(func(s: Dictionary) -> bool: return s.t < s.for)
	punch = punch * exp(-delta * 14.0) if punch > 0.0005 else 0.0
	queue_redraw()
	_under_node.queue_redraw()


## Effects with their own shaders: step their particles, feed their shaders, free them when done.
func _step_owned(delta: float) -> void:
	var ct: Transform2D = get_viewport().get_canvas_transform()
	var view: Vector2 = get_viewport().get_visible_rect().size
	for inst: Dictionary in _owned:
		var g: Dictionary = inst.own
		_step_group(g, delta, CAP_OVER)
		for m: Dictionary in inst.own_mats:
			var L: EffectLayer = m.L
			var mat: ShaderMaterial = m.mat
			mat.set_shader_parameter(&"shift", ct.origin)
			mat.set_shader_parameter(&"zoom", ct.x.x)
			mat.set_shader_parameter(&"view_size", view)
			mat.set_shader_parameter(&"time", inst.t)
			var run: float = L.duration if L.duration > 0.0 else 1.0
			var k: float = clampf((inst.t - L.at) / run, 0.0, 1.0)
			mat.set_shader_parameter(&"progress", k)
			if m.has("stage"):  # (bleed and dissolve run start to finish over their layer)
				mat.set_shader_parameter(StringName(m.stage + "_progress"), k)
		(inst.own_drawer as Node2D).queue_redraw()
		inst.done = inst.get("over", false) and g.parts.is_empty() and g.shapes.is_empty() and g.ribbons.is_empty()
		if inst.done:
			(inst.own_root as Node).queue_free()
	_owned = _owned.filter(func(i: Dictionary) -> bool: return not i.get("done", false))


static func _length(def: EffectDef) -> float:
	var end: float = 0.0
	for L: EffectLayer in def.layers:
		var rated: bool = L.kind == EffectLayer.Kind.EMITTER and (L.rate > 0.0 or L.rate_by_speed)
		end = maxf(end, L.at + (L.duration if rated else (L.duration if L.duration > 0.0 else 1.0) if L.kind == EffectLayer.Kind.SHADER else 0.0))
	return end


func _step_group(g: Dictionary, delta: float, cap: int) -> void:
	for q: Dictionary in g.parts:
		step_particle(q, q.L, delta, _t, solids)
	if g.parts.size() > cap:  # the oldest go first
		g.parts = g.parts.slice(g.parts.size() - cap)
	g.parts = g.parts.filter(func(q: Dictionary) -> bool: return q.life > 0.0)
	for s: Dictionary in g.shapes:
		if s.fresh:
			s.fresh = false
			continue
		s.t += delta
		if s.host != null and not _gone(s.host):
			s.at = (s.host as Node2D).global_position
	g.shapes = g.shapes.filter(func(s: Dictionary) -> bool: return s.t < s.life)
	for r: Dictionary in g.ribbons:
		var inst: Dictionary = r.inst
		for p: Dictionary in r.pts:
			p.t += delta
		var last: Variant = r.pts[0] if not r.pts.is_empty() else null
		if not inst.stopped and (last == null or (last.p as Vector2).distance_to(inst.at) > 2.0):
			r.pts.insert(0, { "p": inst.at, "t": 0.0 })
		while not r.pts.is_empty() and r.pts[r.pts.size() - 1].t > (r.L as EffectLayer).life:
			r.pts.pop_back()
	g.ribbons = g.ribbons.filter(func(r: Dictionary) -> bool: return not r.pts.is_empty() or not r.inst.get("over", false))


## One particle's step: forces, ghosts, moving (and hitting `solids` if its layer collides), growing,
## turning. Static, so other emitters can step particles the same way.
static func step_particle(q: Dictionary, L: EffectLayer, delta: float, t: float, solids: Solids) -> void:
	q.life -= delta
	if q.rest:
		return
	var v: Vector2 = q.v
	if L.gravity != 0.0:
		v.y += L.gravity * delta
	if L.flow_strength > 0.0:  # drift along a slowly changing field
		var fp: Vector2 = q.p
		var a: float = Rig._noise(fp.x * L.flow_scale + t * L.flow_speed, fp.y * L.flow_scale) * TAU * 2.0
		v += Vector2.from_angle(a) * L.flow_strength * delta
	if L.drag > 0.0:
		v *= exp(-delta * L.drag)
	q.v = v
	if q.has("trail"):
		q.gap -= delta
		if q.gap <= 0.0:
			q.gap = L.ghost_gap
			var tr: PackedVector2Array = q.trail
			tr.insert(0, q.p)
			if tr.size() > L.ghosts:
				tr.resize(L.ghosts)
			q.trail = tr
	var from: Vector2 = q.p
	var to: Vector2 = from + (v + L.drift) * delta
	if L.collide and solids != null:
		to = _collide(q, L, from, to, solids)
	q.p = to
	if q.grow != 0.0:
		q.r += q.grow * delta
	if q.spin != 0.0:
		q.rot += q.spin * delta


## Moves along from → to in steps of a solid cell; at the first solid point it bounces (or, its
## bounces used up, stops) at the last clear point. Returns where it ends up.
static func _collide(q: Dictionary, L: EffectLayer, from: Vector2, to: Vector2, solids: Solids) -> Vector2:
	var n_steps: int = clampi(ceili(from.distance_to(to) / Solids.CELL), 1, 6)
	var last: Vector2 = from
	for i: int in n_steps:
		var p: Vector2 = from.lerp(to, float(i + 1) / n_steps)
		if solids.has_point_fast(p):
			q.hits += 1
			if q.hits > L.bounces:
				q.v = Vector2.ZERO
				q.rest = true
			else:
				var v: Vector2 = q.v
				q.v = bounce_velocity(v, solids.normal_at(p, 48.0, -v.normalized()), L.bounce, L.friction)
			return last
		last = p
	return to


## The velocity off a surface with outward normal n: `bounce` of the speed into it comes back out,
## `1 - friction` of the speed along it is kept.
static func bounce_velocity(v: Vector2, n: Vector2, bounce: float, friction: float) -> Vector2:
	var into: float = v.dot(n)
	if into >= 0.0:  # (already leaving)
		return v
	var vn: Vector2 = n * into
	var vt: Vector2 = v - vn
	return -vn * bounce + vt * (1.0 - friction)


## A streak's length: `streak` seconds of travel, at least its size.
static func streak_length(speed: float, streak: float, size: float) -> float:
	return maxf(size, speed * streak)


# ---------------- drawing ----------------

static func _make_dot(px: int) -> Texture2D:
	var img: Image = Image.create(px, px, true, Image.FORMAT_RGBA8)
	var mid: float = (px - 1) / 2.0
	for y: int in px:
		for x: int in px:
			var d: float = Vector2(x - mid, y - mid).length()
			img.set_pixel(x, y, Color(1, 1, 1, clampf(px / 2.0 - d, 0.0, 1.0)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _make_streak(w: int, h: int) -> Texture2D:
	var img: Image = Image.create(w, h, true, Image.FORMAT_RGBA8)
	var mid: float = (h - 1) / 2.0
	var cap: float = h / 2.0 / w  # (the head's round end, as a share of the length)
	for x: int in w:
		var u: float = (x + 0.5) / w
		var k: float = pow(u / (1.0 - cap), 0.7) if u < 1.0 - cap else sqrt(maxf(0.0, 1.0 - pow((u - 1.0 + cap) / cap, 2.0)))
		var half: float = k * h / 2.0
		for y: int in h:
			img.set_pixel(x, y, Color(1, 1, 1, clampf(half - absf(y - mid), 0.0, 1.0)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## A filled circle, drawn as the DOT texture (cheap; see DOT).
static func dot(n: CanvasItem, p: Vector2, radius: float, c: Color) -> void:
	n.draw_texture_rect(DOT, Rect2(p.x - radius, p.y - radius, radius * 2.0, radius * 2.0), false, c)


static func _curve(c: Curve, u: float) -> float:
	return c.sample(u) if c != null else 1.0


func _draw() -> void:
	_draw_group(self, _over)


## A streak along `angle`, its head at p: half as wide as `size`'s diameter, `length` long behind.
static func streak(n: CanvasItem, p: Vector2, angle: float, length: float, size: float, c: Color) -> void:
	n.draw_set_transform(p, angle)
	n.draw_texture_rect(STREAK, Rect2(-length, -size, length + size, size * 2.0), false, c)


func _draw_group(n: CanvasItem, g: Dictionary) -> void:
	for r: Dictionary in g.ribbons:
		_draw_ribbon(n, r)
	for s: Dictionary in g.shapes:
		var L: EffectLayer = s.L
		var u: float = s.t / s.life
		var rad: float = maxf(0.0, s.radius * _curve(L.radius_over, u))
		var c: Color = s.color
		c.a *= maxf(0.0, L.alpha * _curve(L.alpha_over, u))
		if L.shape == EffectLayer.Shape.DISC:
			n.draw_circle(s.at, rad, c)
		elif rad > 0.0:
			n.draw_arc(s.at, rad, 0.0, TAU, 48, c, maxf(0.5, L.width * _curve(L.width_over, u)))
	for q: Dictionary in g.parts:  # streaks' ink underlays first, so no spark's ink covers another's core
		var L: EffectLayer = q.L
		if L.particle != EffectLayer.Particle.STREAK or L.outline <= 0.0:
			continue
		var u: float = clampf(1.0 - q.life / q.max, 0.0, 1.0)
		var alpha: float = minf(1.0, L.alpha * _curve(L.alpha_over, u))
		var size: float = q.r * _curve(L.size_over, u)
		if alpha <= 0.0 or size <= 0.0:
			continue
		var o: float = L.outline
		var v: Vector2 = q.v
		streak(n, q.p + Vector2.from_angle(q.rot) * o * 0.5, q.rot, streak_length(v.length(), L.streak, size) + o * 1.5,
			size + o, Color(INK, alpha))
	n.draw_set_transform(Vector2.ZERO)
	for q: Dictionary in g.parts:
		var L: EffectLayer = q.L
		var u: float = clampf(1.0 - q.life / q.max, 0.0, 1.0)
		var alpha: float = L.alpha * _curve(L.alpha_over, u)
		var size: float = q.r * _curve(L.size_over, u)
		if alpha <= 0.0 or size <= 0.0:
			continue
		var c: Color = L.colors.sample(u) if L.colors != null else q.color
		if L.tint > 0.0 and L.colors != null:  # white → the caller's colour, ink stays ink
			var col: Color = q.color
			c = c.lerp(Color(c.r * col.r, c.g * col.g, c.b * col.b, c.a), L.tint)
		if q.has("trail"):  # ghosts: furthest back first, each fainter and smaller
			var tr: PackedVector2Array = q.trail
			for i: int in range(tr.size() - 1, -1, -1):
				var k: float = 1.0 - float(i + 1) / (tr.size() + 1)
				dot(n, tr[i], size * (0.5 + 0.5 * k), Color(c, minf(1.0, alpha) * k * 0.6))
		c.a *= minf(1.0, alpha)
		_draw_particle(n, q, L, size, c)
	n.draw_set_transform(Vector2.ZERO)


func _draw_particle(n: CanvasItem, q: Dictionary, L: EffectLayer, size: float, c: Color) -> void:
	var p: Vector2 = q.p
	var v: Vector2 = q.v
	match L.particle:
		EffectLayer.Particle.STREAK:  # along its way (its last way once it stops); a dot as it slows
			if v.length_squared() > 1.0:
				q.rot = v.angle()
			streak(n, p, q.rot, streak_length(v.length(), L.streak, size), size, c)
			n.draw_set_transform(Vector2.ZERO)
		EffectLayer.Particle.SPRITE:  # a picture: `size` is half its width
			if L.texture == null:
				return
			var ts: Vector2 = L.texture.get_size()
			var h: float = size * ts.y / ts.x
			n.draw_set_transform(p, v.angle() if L.turn == EffectLayer.Turn.ALONG else q.rot)
			n.draw_texture_rect(L.texture, Rect2(-size, -h, size * 2.0, h * 2.0), false, c)
			n.draw_set_transform(Vector2.ZERO)
		EffectLayer.Particle.DRIP:  # stretched along its way, more the faster it goes
			var k: float = 1.0 + L.drip_stretch * minf(1.0, v.length() / L.drip_full_at)
			n.draw_set_transform(p, v.angle(), Vector2(k, 1.0 / sqrt(k)))
			dot(n, Vector2.ZERO, size, c)
			n.draw_set_transform(Vector2.ZERO)
		EffectLayer.Particle.SPLAT:
			var pts: PackedFloat32Array = q.pts
			var poly: PackedVector2Array = []
			for i: int in pts.size():
				poly.append(p + Vector2.from_angle(q.rot + TAU * i / pts.size()) * size * pts[i])
			n.draw_colored_polygon(poly, c)
			if L.outline > 0.0:
				poly.append(poly[0])
				n.draw_polyline(poly, Color(0, 0, 0, c.a), L.outline)
		_:
			dot(n, p, size, c)
			if L.outline > 0.0:
				n.draw_circle(p, size, Color(0, 0, 0, c.a), false, L.outline)


## A tapering strip through where the host has been.
func _draw_ribbon(n: CanvasItem, r: Dictionary) -> void:
	var L: EffectLayer = r.L
	var pts: Array = r.pts
	if pts.size() < 2:
		return
	var side: Callable = func(i: int) -> Vector2:
		var a: Vector2 = pts[maxi(0, i - 1)].p
		var b: Vector2 = pts[mini(pts.size() - 1, i + 1)].p
		var w: float = L.width / 2.0 * _curve(L.width_over, minf(1.0, pts[i].t / L.life))
		return (b - a).normalized().orthogonal() * w
	var s0: Vector2 = side.call(0)
	for i: int in pts.size() - 1:
		var a: Vector2 = pts[i].p
		var b: Vector2 = pts[i + 1].p
		var s1: Vector2 = side.call(i + 1)
		var c: Color = r.color
		c.a *= maxf(0.0, L.alpha * _curve(L.alpha_over, minf(1.0, (pts[i].t + pts[i + 1].t) / 2.0 / L.life)))
		n.draw_colored_polygon([a + s0, b + s1, b - s1, a - s0], c)
		s0 = s1
