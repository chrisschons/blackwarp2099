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
## (Each is made on first use, not by a static initialiser: Fx isn't @tool, so the editor never
## runs those, and @tool callers (the Workshop, ambient effects) got null textures and
## "rp_texture is null" errors.)
static var DOT: Texture2D:
	get:
		if _dot == null:
			_dot = _make_dot(64)
		return _dot
	set(v):
		_dot = v
static var _dot: Texture2D
## A white stroke tapering from a point (tail, left) to a round head (right): streaks draw as it,
## stretched and turned, so they batch like DOT.
static var STREAK: Texture2D:
	get:
		if _streak == null:
			_streak = _make_streak(128, 32)
		return _streak
	set(v):
		_streak = v
static var _streak: Texture2D
## A 4-point star (two crossed tapered strokes and a bright middle): glints and sequins.
static var GLINT: Texture2D:
	get:
		if _glint == null:
			_glint = _make_glint(64)
		return _glint
	set(v):
		_glint = v
static var _glint: Texture2D
## A soft teardrop curving a little toward its tail (left) from a round head (right), its edges
## feathered (so a metaball cut melts them into tendrils): wisps draw as it, like STREAK.
static var WISP: Texture2D:
	get:
		if _wisp == null:
			_wisp = _make_wisp(128, 48)
		return _wisp
	set(v):
		_wisp = v
static var _wisp: Texture2D
## Jagged white pieces with an ink edge (debris), one picked per shard particle.
static var SHARDS: Array[Texture2D]:
	get:
		if _shards.is_empty():
			_shards = _make_shards(6, 48)
		return _shards
	set(v):
		_shards = v
static var _shards: Array[Texture2D] = []
## A settled particle turns to ink over the first half of this, then fades out over the second.
const SETTLE_FADE: float = 0.6
## Shards that fall into water sink at this speed (px/s), turning to ink after SINK_HOLD seconds
## and fading over SETTLE_FADE.
const SINK_SPEED: float = 45.0
const SINK_HOLD: float = 0.5
## A bubble popping at a water surface leaves a ring this wide.
const POP_RING: float = 5.0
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
## Lit effects (EffectDef.lit): drawn with the play layer's light material, not glowing.
var _lit: Dictionary = { "parts": [], "shapes": [], "ribbons": [] }
var _lit_under: Dictionary = { "parts": [], "shapes": [], "ribbons": [] }
var _lit_node: Node2D
var _lit_under_node: Node2D
## Added effects (EffectDef.blend ADD): drawn with additive blending, glowing.
var _add: Dictionary = { "parts": [], "shapes": [], "ribbons": [] }
var _add_under: Dictionary = { "parts": [], "shapes": [], "ribbons": [] }
var _add_node: Node2D
var _add_under_node: Node2D
var _area: Area
var _landed: Array[Dictionary] = []  ## landing effects to play after this step
## The area's wind (Area.wind()); the effect lab sets its own.
var wind: Dictionary = {}
## The area's bodies of water (Area.waters): particles that `collide` stop at their surface.
var waters: Array[Water] = []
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
	add_to_group(Area.LOOP_SHIFT)
	_under_node = Node2D.new()
	_under_node.z_index = -1  # under the shots
	_under_node.draw.connect(func() -> void: draw_group(_under_node, _under))
	add_child(_under_node)
	_lit_under_node = Node2D.new()
	_lit_under_node.z_index = -1
	_lit_under_node.draw.connect(func() -> void: draw_group(_lit_under_node, _lit_under))
	add_child(_lit_under_node)
	_lit_node = Node2D.new()
	_lit_node.draw.connect(func() -> void: draw_group(_lit_node, _lit))
	add_child(_lit_node)
	var add_mat: CanvasItemMaterial = CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_add_under_node = Node2D.new()
	_add_under_node.z_index = -1
	_add_under_node.material = add_mat
	_add_under_node.draw.connect(func() -> void: draw_group(_add_under_node, _add_under))
	add_child(_add_under_node)
	_add_node = Node2D.new()
	_add_node.material = add_mat
	_add_node.draw.connect(func() -> void: draw_group(_add_node, _add))
	add_child(_add_node)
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
		streak(plain, at, 0.0, 1.0, 0.5, Color(1, 1, 1, WARM_ALPHA), WISP)
		for tex: Texture2D in SHARDS:
			plain.draw_texture_rect(tex, Rect2(Vector2.ZERO, Vector2.ONE), false, Color(1, 1, 1, WARM_ALPHA))
		plain.draw_set_transform(Vector2.ZERO))
	add_child(plain)
	held.append(plain)
	for id: StringName in [&"sparks", &"debris", &"dust-puff", &"land-splat", &"dust-cloud"]:  # (loaded now, not at the first hit)
		EffectDef.find(id)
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
	var rip: Node2D = Node2D.new()  # the Ripper's tears
	var rip_m: ShaderMaterial = ShaderMaterial.new()
	rip_m.shader = RipTear.SHADER
	rip.material = rip_m
	rip.draw.connect(func() -> void: dot(rip, at, 0.5, Color(1, 1, 1, WARM_ALPHA)))
	add_child(rip)
	held.append(rip)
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
	_outline_shapes(inst)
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


## Layers emitting from the host's outline get its silhouette (HostOutline, in the host's space,
## one EmitShape per layer for its edge facing) and the host's transform (`xf`, kept up to date).
static func _outline_shapes(inst: Dictionary) -> void:
	var host: Node2D = inst.host
	if host == null:
		return
	var polys: Array[PackedVector2Array] = []
	var traced: bool = false
	for L: EffectLayer in (inst.def as EffectDef).layers:
		var emits: bool = L.kind == EffectLayer.Kind.EMITTER and L.from == EffectLayer.From.OUTLINE
		var orbits: bool = L.kind == EffectLayer.Kind.RIBBON and L.tongues > 0 and L.orbit_outline
		if not emits and not orbits:
			continue
		if not traced:
			polys = HostOutline.of(host)
			traced = true
		if polys.is_empty():
			return
		inst.xf = host.global_transform
		if orbits:  # (every edge: the tongues go all the way round)
			if not inst.has("orbit"):
				inst.orbit = EmitShape.build(polys)
			continue
		var shapes: Dictionary = inst.get_or_add("shapes", {})
		shapes[L] = EmitShape.build(polys, L.edge_facing, L.edge_tolerance)


func _group(inst: Dictionary) -> Dictionary:
	if inst.has("own"):
		return inst.own
	var def: EffectDef = inst.def
	if def.blend == EffectDef.Blend.ADD:
		return _add_under if def.under else _add
	if def.lit:
		return _lit_under if def.under else _lit
	return _under if def.under else _over


## The play layer's light material (null outside an area, or before its light is set up).
func _lit_material() -> ShaderMaterial:
	return _area.play_material() if _area != null else null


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
	drawer.draw.connect(func() -> void: draw_group(drawer, inst.own))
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
		reach = maxf(reach, stage_into(group_mat, L))
		mats.append({ "mat": group_mat, "L": L, "stage": String(L.shader) })
	if def.lit and drawer.material == null:  # lit particles inside the group, the group's stages over them
		drawer.material = _lit_material()
	if group_mat != null:
		var g: CanvasGroup = CanvasGroup.new()
		g.material = group_mat
		g.fit_margin = 40.0 + reach * 3.0  # (room round the drawing for blurs and outlines)
		g.clear_margin = g.fit_margin
		g.add_child(drawer)
		top = g
	var parent: Node2D = (_lit_under_node if def.under else _lit_node) if def.lit else (_under_node if def.under else self)
	parent.add_child(top)
	inst.own_root = top
	inst.own_drawer = drawer
	inst.own_mats = mats
	_owned.append(inst)


## Switches on shader layer L's stage in a group material (fx/group_effect.gdshader) with its
## settings. Returns how far the stage reaches past the drawing (blur, softness, outline width).
static func stage_into(group_mat: ShaderMaterial, L: EffectLayer) -> float:
	var stage: String = String(L.shader)
	group_mat.set_shader_parameter(StringName("use_" + stage), true)
	for k: Variant in L.params:
		var v: Variant = L.params[k]
		if v is String and (v as String).begins_with("#"):
			v = Color(v)
		group_mat.set_shader_parameter(StringName(_param_name(stage, String(k))), v)
	return float(L.params.get("blur", L.params.get("soft", L.params.get("width", 0.0))))


## A CanvasGroup running def's own-drawing shader stages (none: null), with room round the
## drawing for its blurs and outlines. Its drawing goes in as a child.
static func shader_group(def: EffectDef) -> CanvasGroup:
	var m: ShaderMaterial = null
	var reach: float = 0.0
	for L: EffectLayer in def.layers:
		if L.kind != EffectLayer.Kind.SHADER or L.on_screen or L.shader == &"refract":
			continue
		if m == null:
			m = ShaderMaterial.new()
			m.shader = GROUP_SHADER
		reach = maxf(reach, stage_into(m, L))
	if m == null:
		return null
	var g: CanvasGroup = CanvasGroup.new()
	g.material = m
	g.fit_margin = 40.0 + reach * 3.0
	g.clear_margin = g.fit_margin
	return g


## Feeds a group material where the world is on screen (for its world-space patterns) and the time.
static func feed_group(m: ShaderMaterial, vp: Viewport, t: float) -> void:
	var ct: Transform2D = vp.get_canvas_transform()
	m.set_shader_parameter(&"shift", ct.origin)
	m.set_shader_parameter(&"zoom", ct.x.x)
	m.set_shader_parameter(&"view_size", vp.get_visible_rect().size)
	m.set_shader_parameter(&"time", t)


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


static func _spread(base: float, plus: float, scales: EffectLayer.Scales, power: float) -> float:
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
			var col: Color = L.color if L.has_color else inst.color
			if L.tongues <= 0:
				_group(inst).ribbons.append(new_ribbon(inst, L, col))
			for k: int in L.tongues:  # spread round, each a little faster or slower, its own wander
				_group(inst).ribbons.append(new_ribbon(inst, L, col, { "phase": (k + randf() * 0.3) / L.tongues,
					"seed": randf() * 100.0, "speed_k": 1.0 + L.orbit_noise * (randf() - 0.5) * 0.6 }))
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
	if not _near_view(inst.at):
		return
	var g: Dictionary = _group(inst)
	emit_into(g, inst, L, share(n, crowd_share(g.parts.size()), randf()))


## With this many particles about, each effect starts to bring fewer, down to CROWD_LEAST of its own
## at CAP_OVER. In a big fight nobody can tell, and it keeps the frame rate up.
const CROWD: int = 240
const CROWD_LEAST: float = 0.2


## Is p on screen, or within FAR_OFF of it? Nothing is thrown further out (a shot hitting a wall at the
## other end of a long room). Always yes in the editor.
const FAR_OFF: float = 700.0


func _near_view(p: Vector2) -> bool:
	if Engine.is_editor_hint() or not is_inside_tree():
		return true
	if _view_step != Engine.get_physics_frames():
		_view_step = Engine.get_physics_frames()
		_view_now = (get_viewport().get_canvas_transform().affine_inverse() * get_viewport().get_visible_rect()).grow(FAR_OFF)
	return _view_now.has_point(p)


var _view_step: int = -1
var _view_now: Rect2


static func crowd_share(particles: int) -> float:
	return lerpf(1.0, CROWD_LEAST, clampf(float(particles - CROWD) / (CAP_OVER - CROWD), 0.0, 1.0))


## Adds n of layer L's particles to group g (`parts`), for the playing instance `inst` (at, dir,
## color, power, set; `shapes`: an EmitShape per polygon layer). Static: AmbientEffect emits the same.
static func emit_into(g: Dictionary, inst: Dictionary, L: EffectLayer, n: int) -> void:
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
			EffectLayer.From.POLYGON, EffectLayer.From.OUTLINE:  # (the shape is in the emitter's own space)
				var at: Dictionary = EmitShape.sample((inst.get("shapes", {}) as Dictionary).get(L, {}), L.from_edge,
					randf(), randf(), randf())
				var off: float = (randf() - 0.5) * L.arc if L.arc < TAU else 0.0
				if at.is_empty() and L.from == EffectLayer.From.OUTLINE:  # (no outline: a circle round it)
					var fa: float = randf() * TAU
					at = { "p": Vector2.from_angle(fa) * L.from_radius * (1.0 if L.from_edge else sqrt(randf())),
						"n": Vector2.from_angle(fa), "t": Vector2.from_angle(fa + PI / 2.0) }
					p = inst.at + at.p
				elif at.is_empty():  # (no shape, or no edges facing that way)
					return
				elif L.from == EffectLayer.From.OUTLINE:  # the host's space → the world
					var xf: Transform2D = inst.get("xf", Transform2D(0.0, inst.at))
					p = xf * (at.p as Vector2)
					for k: String in ["n", "t"]:
						if at.has(k):
							at[k] = xf.basis_xform(at[k]).normalized()
				else:
					p = at.p
				if L.aim == EffectLayer.Aim.NORMAL and at.has("n"):
					a = (at.n as Vector2).angle() + L.angle + off
				elif L.aim == EffectLayer.Aim.ALONG and at.has("t"):
					a = (at.t as Vector2).angle() + L.angle + off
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
		if L.particle == EffectLayer.Particle.SHARD:
			q.shard = randi() % SHARDS.size()
		if L.particle == EffectLayer.Particle.GLINT:
			q.rot = randf() * TAU
		if L.hang > 0.0 or L.hang_plus > 0.0:
			q.hang = L.hang + randf() * L.hang_plus
		if L.wave_amplitude > 0.0 or L.wave_grow > 0.0:  # (across its first way; its own phase)
			var way: Vector2 = Vector2.from_angle(a)
			q.wave_axis = way.orthogonal()
			q.wave_phase = randf() * TAU
			q.wave_was = 0.0
			q.age = 0.0
		if L.on_land != null:  # (one counter per layer per play: on_land_max)
			var lands: Dictionary = inst.get_or_add("lands", {})
			q.land = lands.get_or_add(L, { "left": L.on_land_max })
		if (L.particle == EffectLayer.Particle.SPRITE or L.particle == EffectLayer.Particle.SHARD) \
				and L.turn == EffectLayer.Turn.SPIN:  # tumbles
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

## (Untyped: a freed node can't be put in a typed variable, and the error would stop every effect.)
static func _gone(h: Variant) -> bool:
	if not is_instance_valid(h) or not (h as Node2D).is_inside_tree():
		return true
	return h is Enemy and not (h as Enemy).alive()


## Effects move once per drawn frame, not once per physics tick. Nobody sees the ticks in between, and in
## a slow frame the engine runs up to 8 ticks to catch up: stepping them all then made it slower still.
## A long frame goes in pieces of STEP_MAX, so nothing skips through a wall; past STEPS_MAX of them the
## effects just run late.
const STEP_MAX: float = 1.0 / 30.0
const STEPS_MAX: int = 2


func _process(delta: float) -> void:
	var n: int = clampi(ceili(delta / STEP_MAX - 0.01), 1, STEPS_MAX)
	for i: int in n:
		step(minf(delta / n, STEP_MAX))


func step(delta: float) -> void:
	_t += delta
	if not _solids_looked and not Engine.is_editor_hint():
		_solids_looked = true
		_area = Area.current(self)
		if _area != null and solids == null:
			solids = _area.solids
		if _area != null:
			waters = _area.waters
	if _area != null:  # (it can be changed while playing)
		wind = _area.wind()
		if not wind.is_empty():
			wind.t = Area.wind_clock()
	var lm: ShaderMaterial = _lit_material()
	if _lit_node.material != lm:  # (the area can make a new one)
		_lit_node.material = lm
		_lit_under_node.material = lm
	for inst: Dictionary in _live:
		var def: EffectDef = inst.def
		if typeof(inst.host) == TYPE_OBJECT:  # (a freed one equals null, but still has to stop)
			if _gone(inst.host):
				inst.stopped = true
				inst.host = null
			else:
				var h: Node2D = inst.host
				var now: Vector2 = h.global_position
				if inst.prev != null:
					var v: Vector2 = (now - (inst.prev as Vector2)) / maxf(delta, 0.0001)
					inst.speed = v.length()
					if v.length() > 1.0:
						inst.dir = v.normalized()
				inst.prev = now
				inst.at = now
				if inst.has("xf"):
					inst.xf = h.global_transform
		for i: int in def.layers.size():
			var L: EffectLayer = def.layers[i]
			if not inst.fired[i] and inst.t >= L.at and not inst.stopped:
				_fire(inst, L)
				inst.fired[i] = true
			if L.kind == EffectLayer.Kind.EMITTER and (L.rate > 0.0 or L.rate_by_speed) and inst.t >= L.at \
					and not inst.stopped and (def.loop or inst.t < L.at + L.duration):
				var n: int = rate_count(inst, i, L, delta)
				if n > 0:
					_emit(inst, L, n)
		inst.t += delta
		inst.over = inst.stopped or (not def.loop and inst.t >= _length(def) and not (inst.fired as Array).has(false))
	_live = _live.filter(func(i: Dictionary) -> bool: return not i.over)
	_step_group(_over, delta, CAP_OVER)
	_step_group(_under, delta, CAP_UNDER)
	_step_group(_lit, delta, CAP_OVER)
	_step_group(_lit_under, delta, CAP_UNDER)
	_step_group(_add, delta, CAP_OVER)
	_step_group(_add_under, delta, CAP_UNDER)
	_step_owned(delta)
	if not _landed.is_empty():
		var landed: Array[Dictionary] = _landed
		_landed = []
		for e: Dictionary in landed:
			if e.has("water"):  # reached a water surface
				(e.water as Water).particle_hit(e.at, e.v)
			elif e.has("pop"):  # a bubble reached the surface
				(e.pop as Water).pop(e.at)
			else:
				play(e.def, { "at": e.at, "dir": e.dir })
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
	_lit_node.queue_redraw()
	_lit_under_node.queue_redraw()
	_add_node.queue_redraw()
	_add_under_node.queue_redraw()


## A looping area wrapped the player by `step`: every world-space particle, shape, ribbon and
## playing effect's place shifts with it.
func loop_shift(step: Vector2) -> void:
	for g: Dictionary in [_over, _under, _lit, _lit_under, _add, _add_under]:
		_shift_group(g, step)
	for inst: Dictionary in _owned:
		_shift_group(inst.own, step)
	for inst: Dictionary in _live:
		inst.at = (inst.at as Vector2) + step
		if inst.get("prev") != null:
			inst.prev = (inst.prev as Vector2) + step
		if inst.has("xf"):
			var xf: Transform2D = inst.xf
			xf.origin += step
			inst.xf = xf


static func _shift_group(g: Dictionary, step: Vector2) -> void:
	for q: Dictionary in g.parts:
		q.p = (q.p as Vector2) + step
		if q.has("trail"):
			var tr: PackedVector2Array = q.trail
			for k: int in tr.size():
				tr[k] += step
			q.trail = tr
	for s: Dictionary in g.shapes:
		s.at = (s.at as Vector2) + step
	for r: Dictionary in g.ribbons:
		var rp: PackedVector2Array = r.p
		for k: int in rp.size():
			rp[k] += step
		r.p = rp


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


## How many of a rated layer's particles are due this step (its `rate`, or by the host's speed);
## the fractions carry over in inst.acc[i].
static func rate_count(inst: Dictionary, i: int, L: EffectLayer, delta: float) -> int:
	var r: float = L.rate
	if L.rate_by_speed:
		var k: float = clampf((inst.speed - L.rate_range.x) / maxf(1.0, L.rate_range.y - L.rate_range.x), 0.0, 1.0)
		r = lerpf(L.rate, L.rate_max, k)
	inst.acc[i] += r * delta
	var n: int = int(inst.acc[i])
	inst.acc[i] -= n
	return n


static func _length(def: EffectDef) -> float:
	var end: float = 0.0
	for L: EffectLayer in def.layers:
		var rated: bool = L.kind == EffectLayer.Kind.EMITTER and (L.rate > 0.0 or L.rate_by_speed)
		end = maxf(end, L.at + (L.duration if rated else (L.duration if L.duration > 0.0 else 1.0) if L.kind == EffectLayer.Kind.SHADER else 0.0))
	return end


func _step_group(g: Dictionary, delta: float, cap: int) -> void:
	for q: Dictionary in g.parts:
		step_particle(q, q.L, delta, _t, solids, _landed, wind, waters)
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
		step_ribbon(r, delta)
	g.ribbons = g.ribbons.filter(func(r: Dictionary) -> bool: return not (r.p as PackedVector2Array).is_empty() or not r.inst.get("over", false))


## A ribbon of layer L for the playing instance `inst`: its trail is `p` (where each point was
## left, newest first) and `born` (when, on its own clock `now`); a point's place now is p + drift ×
## its age (worked out when drawn, so stepping doesn't touch every point). `tongue`: it follows a
## tongue's point (tongue_point) instead of the host.
static func new_ribbon(inst: Dictionary, L: EffectLayer, col: Color, tongue: Dictionary = {}) -> Dictionary:
	var r: Dictionary = { "inst": inst, "L": L, "p": PackedVector2Array(), "born": PackedFloat32Array(),
		"now": 0.0, "color": col }
	if not tongue.is_empty():
		r.tongue = tongue
	return r


## One step of a ribbon: a new point where its head is (once it has moved far enough: 2 px, a
## tongue 0.4 of its width), points older than its life dropped.
static func step_ribbon(r: Dictionary, delta: float) -> void:
	var inst: Dictionary = r.inst
	var L: EffectLayer = r.L
	r.now += delta
	var now: float = r.now
	var pp: PackedVector2Array = r.p
	var born: PackedFloat32Array = r.born
	var head: Vector2 = inst.at
	var gap: float = 2.0
	if r.has("tongue"):
		head = tongue_point(inst.at, inst.get("xf"), inst.get("orbit", {}), L, r.tongue, inst.t)
		gap = maxf(2.0, L.width * 0.4)
	if not inst.stopped and (pp.is_empty() or (pp[0] + L.drift * (now - born[0])).distance_to(head) > gap):
		pp.insert(0, head)
		born.insert(0, now)
	var keep: int = born.size()
	while keep > 0 and now - born[keep - 1] > L.life:
		keep -= 1
	if keep < born.size():
		pp.resize(keep)
		born.resize(keep)
	r.p = pp  # (packed arrays are copied on write)
	r.born = born


## Where a tongue's point is at time t: circling `at` (or, with `orbit_outline` and an outline,
## going round the outline `orbit` in the host's space, `xf` → the world) at `orbit_radius` out,
## its place and distance wandering by `orbit_noise`. Never further out than
## orbit_radius × (1 + orbit_noise / 2).
static func tongue_point(at: Vector2, xf: Variant, orbit: Dictionary, L: EffectLayer, tg: Dictionary, t: float) -> Vector2:
	var seed: float = tg.seed
	var turn: float = tg.phase + L.orbit_speed * float(tg.speed_k) * t + L.orbit_noise * (wander(t * 0.9, seed) - 0.5) * 0.5
	var out: float = L.orbit_radius * (1.0 + L.orbit_noise * (wander(t * 1.3, seed + 17.0) - 0.5))
	if L.orbit_outline and xf != null and not EmitShape.is_empty(orbit, true):
		var cum: PackedFloat32Array = orbit.edge_cum
		var dist: float = fposmod(turn, 1.0) * cum[cum.size() - 1]
		var i: int = EmitShape.pick(cum, dist)
		var e: Dictionary = orbit.edges[i]
		var a: Vector2 = e.a
		var b: Vector2 = e.b
		var len: float = a.distance_to(b)
		var p: Vector2 = a.lerp(b, clampf((dist - (cum[i] - len)) / maxf(len, 0.0001), 0.0, 1.0))
		var x: Transform2D = xf
		return x * p + x.basis_xform(e.n).normalized() * out
	return at + Vector2.from_angle(turn * TAU) * out


## A smooth wander in 0–1 (two slow waves; `seed` gives each its own).
static func wander(t: float, seed: float) -> float:
	return 0.5 + 0.25 * (sin(t * 1.7 + seed) + sin(t * 2.9 + seed * 1.3))


## One particle's step: forces, ghosts, moving (and hitting `solids` if its layer collides), growing,
## turning. Static, so other emitters can step particles the same way.
## Landings (for `on_land`) are added to `landed` as { def, at, dir }. `wind`: the area's wind
## (Area.wind()), plus `xf` (this space → the world) and `inv` (its inverse) when not in world space.
## `waters` (world space only): colliding particles stop at their surface, adding { water, at, v }
## to `landed`; shards sink, the rest end there.
static func step_particle(q: Dictionary, L: EffectLayer, delta: float, t: float, solids: Solids,
		landed: Array[Dictionary], wind: Dictionary = {}, waters: Array[Water] = []) -> void:
	q.life -= delta
	if q.has("sink_age"):
		_sink(q, delta)
		return
	if q.rest:
		if q.has("rest_age"):
			q.rest_age += delta
		return
	if q.get("hang", 0.0) > 0.0:  # gathering: still, growing
		q.hang -= delta
		if q.grow != 0.0:
			q.r += q.grow * delta
		return
	var v: Vector2 = q.v
	if L.gravity != 0.0:  # (the area's pull: Area.gravity; straight down at the normal strength by default)
		v += Area.pull_at(L.gravity, q.p) * delta
	if L.flow_strength > 0.0:  # drift along a slowly changing field
		var fp: Vector2 = q.p
		var a: float = Rig._noise(fp.x * L.flow_scale + t * L.flow_speed, fp.y * L.flow_scale) * TAU * 2.0
		var k: float = L.flow_over.sample(clampf(1.0 - q.life / q.max, 0.0, 1.0)) if L.flow_over != null else 1.0
		v += Vector2.from_angle(a) * L.flow_strength * k * delta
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
	var push: Vector2 = wind_push(from, L.wind, t, wind) if L.wind > 0.0 else Vector2.ZERO
	var to: Vector2 = from + (v + L.drift + push) * delta
	if q.has("wave_axis"):  # the sway: moved by how much the offset changed this step
		q.age += delta
		var off: float = wave_offset(q.age, L.wave_amplitude, L.wave_grow, L.wave_frequency, q.wave_phase)
		to += (q.wave_axis as Vector2) * (off - (q.wave_was as float))
		q.wave_was = off
	if L.collide and solids != null:
		to = _collide(q, L, from, to, solids, landed)
	if L.collide and not waters.is_empty() and not q.rest and not q.has("wet"):
		to = _water_contact(q, L, to, waters, landed)
	if L.in_water and not waters.is_empty():
		_pop_at_surface(q, to, waters, landed)
	q.p = to
	if q.grow != 0.0:
		q.r += q.grow * delta
	if q.spin != 0.0:
		q.rot += q.spin * delta


## The sideways sway at `age`: 0 at age 0 whatever the phase, swinging wider as it ages.
static func wave_offset(age: float, amplitude: float, grow: float, frequency: float, phase: float) -> float:
	return (amplitude + grow * age) * (sin(TAU * frequency * age + phase) - sin(phase))


## The wind's push on a particle at p (in its own space) for a layer taking `share` of it.
static func wind_push(p: Vector2, share: float, t: float, wind: Dictionary) -> Vector2:
	if share <= 0.0 or wind.is_empty():
		return Vector2.ZERO
	t = wind.get("t", t)  # (one clock for every effect, so a gust is in the same place for all)
	if not wind.has("xf"):
		return Area.wind_from(wind, p, t) * share
	var xf: Transform2D = wind.xf
	var inv: Transform2D = wind.inv
	return inv.basis_xform(Area.wind_from(wind, xf * p, t)) * share


## Moves along from → to in steps of a solid cell; at the first solid point it bounces (or, its
## bounces used up or slower than `rest_speed`, settles) at the last clear point. Returns where it
## ends up.
static func _collide(q: Dictionary, L: EffectLayer, from: Vector2, to: Vector2, solids: Solids,
		landed: Array[Dictionary]) -> Vector2:
	var n_steps: int = clampi(ceili(from.distance_to(to) / Solids.CELL), 1, 6)
	var last: Vector2 = from
	for i: int in n_steps:
		var p: Vector2 = from.lerp(to, float(i + 1) / n_steps)
		if solids.has_point_fast(p):
			q.hits += 1
			var v: Vector2 = q.v
			var n: Vector2 = solids.normal_at(p, 48.0, -v.normalized() if v != Vector2.ZERO else Vector2.UP)
			if q.hits == 1 and q.has("land") and q.land.left > 0:
				q.land.left -= 1
				landed.append({ "def": L.on_land, "at": last, "dir": n })
			if q.hits > L.bounces:
				_settle(q, L)
			else:
				q.v = bounce_velocity(v, n, L.bounce, L.friction)
				if L.rest_speed > 0.0 and (q.v as Vector2).length() < L.rest_speed:
					_settle(q, L)
			return last
		last = p
	return to


## A colliding particle at `to` under a water surface: noted in `landed` for a splash and a push;
## a shard starts sinking (slowed), anything else ends. Returns where it is.
static func _water_contact(q: Dictionary, L: EffectLayer, to: Vector2, waters: Array[Water],
		landed: Array[Dictionary]) -> Vector2:
	for w: Water in waters:
		var s: float = w.surface_global(to.x)
		if is_nan(s) or to.y <= s:
			continue
		q.wet = true
		landed.append({ "water": w, "at": Vector2(to.x, s), "v": q.v })
		if L.particle == EffectLayer.Particle.SHARD:
			q.frozen_u = clampf(1.0 - q.life / q.max, 0.0, 1.0)
			q.sink_age = 0.0
			q.life = SINK_HOLD + SETTLE_FADE
			q.v = (q.v as Vector2) * 0.2
		else:
			q.life = 0.0
		return to
	return to


## An under-water-only particle (a bubble) that's no longer under any water ends; over a water,
## it pops: { pop, at } on the surface goes into `landed`.
static func _pop_at_surface(q: Dictionary, to: Vector2, waters: Array[Water], landed: Array[Dictionary]) -> void:
	for w: Water in waters:
		var s: float = w.surface_global(to.x)
		if is_nan(s):
			continue
		if to.y > s:
			return
		q.life = 0.0
		landed.append({ "pop": w, "at": Vector2(to.x, s) })
		return
	q.life = 0.0


## A sinking shard: slows to SINK_SPEED downward, turning gently; its look comes from sink_age.
static func _sink(q: Dictionary, delta: float) -> void:
	q.sink_age += delta
	var v: Vector2 = q.v
	var k: float = exp(-delta * 3.0)
	v = Vector2(v.x * k, lerpf(SINK_SPEED, v.y, k))
	q.v = v
	q.p = (q.p as Vector2) + v * delta
	q.rot += q.spin * 0.3 * delta


## Stops it where it is. With `rest_time`: its curves hold where they are, it lies there that long,
## then turns to ink and fades (SETTLE_FADE); without, it lives out its life.
static func _settle(q: Dictionary, L: EffectLayer) -> void:
	q.v = Vector2.ZERO
	q.rest = true
	if L.rest_time > 0.0:
		q.frozen_u = clampf(1.0 - q.life / q.max, 0.0, 1.0)
		q.rest_age = 0.0
		q.life = L.rest_time + SETTLE_FADE


## A settled particle's look after lying `age` seconds: x how far to ink, y its alpha.
static func settle_look(age: float, rest_time: float) -> Vector2:
	var k: float = clampf((age - rest_time) / SETTLE_FADE, 0.0, 1.0)
	return Vector2(minf(1.0, k * 2.0), clampf(2.0 - k * 2.0, 0.0, 1.0))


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


## The wisp: along x from a pointed tail (left) to a round head (right), its middle line bending
## (a quarter of its height) toward the tail; alpha falls off softly across it.
static func _make_wisp(w: int, h: int) -> Texture2D:
	var img: Image = Image.create(w, h, true, Image.FORMAT_RGBA8)
	var mid: float = (h - 1) / 2.0
	var cap: float = h * 0.4 / w  # (the head's round end, as a share of the length)
	for x: int in w:
		var u: float = (x + 0.5) / w
		var k: float = pow(u / (1.0 - cap), 1.4) if u < 1.0 - cap else sqrt(maxf(0.0, 1.0 - pow((u - 1.0 + cap) / cap, 2.0)))
		var half: float = k * h * 0.4
		var bend: float = pow(1.0 - u, 2.0) * h * 0.25
		for y: int in h:
			var d: float = absf(y - mid - bend)
			var a: float = 1.0 - smoothstep(half * 0.35, half + 1.0, d) if half > 0.0 else 0.0
			img.set_pixel(x, y, Color(1, 1, 1, a * clampf(u * 4.0, 0.0, 1.0)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _make_glint(px: int) -> Texture2D:
	var img: Image = Image.create(px, px, true, Image.FORMAT_RGBA8)
	var mid: float = (px - 1) / 2.0
	for y: int in px:
		for x: int in px:
			var dx: float = absf(x - mid) / mid
			var dy: float = absf(y - mid) / mid
			# each arm: thin, tapering to a point at the edge; plus a small round core
			var arm: float = maxf(clampf((1.0 - dy) * px * 0.06 - dx * mid, 0.0, 1.0),
				clampf((1.0 - dx) * px * 0.06 - dy * mid, 0.0, 1.0))
			var core: float = clampf(px * 0.09 - Vector2(x - mid, y - mid).length(), 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, maxf(arm, core)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## `count` jagged pieces, `px` square: 4–6 corners at uneven angles and radii, white with an ink
## edge (so a tint leaves the edge dark). Seeded, so they're the same every run.
static func _make_shards(count: int, px: int) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7171
	var mid: Vector2 = Vector2(px, px) / 2.0
	var edge: float = px / 14.0
	for i: int in count:
		var n: int = rng.randi_range(4, 6)
		var poly: PackedVector2Array = []
		for k: int in n:
			var a: float = TAU * (k + rng.randf_range(-0.3, 0.3)) / n
			poly.append(mid + Vector2.from_angle(a) * px * 0.5 * rng.randf_range(0.5, 0.97))
		var img: Image = Image.create(px, px, true, Image.FORMAT_RGBA8)
		for y: int in px:
			for x: int in px:
				var p: Vector2 = Vector2(x + 0.5, y + 0.5)
				var d: float = INF
				for k: int in n:
					d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, poly[k], poly[(k + 1) % n])))
				var inside: bool = Geometry2D.is_point_in_polygon(p, poly)
				var a: float = 1.0 if inside else clampf(1.0 - d, 0.0, 1.0)
				var c: Color = INK if d < edge else Color.WHITE
				c.a = a
				img.set_pixel(x, y, c)
		img.generate_mipmaps()
		out.append(ImageTexture.create_from_image(img))
	return out


## A filled circle, drawn as the DOT texture (cheap; see DOT).
static func dot(n: CanvasItem, p: Vector2, radius: float, c: Color) -> void:
	n.draw_texture_rect(DOT, Rect2(p.x - radius, p.y - radius, radius * 2.0, radius * 2.0), false, c)


static func _curve(c: Curve, u: float) -> float:
	return c.sample(u) if c != null else 1.0


func _draw() -> void:
	draw_group(self, _over)


## A streak along `angle`, its head at p: half as wide as `size`'s diameter, `length` long behind.
## (`tex`: another stroke texture drawn the same way: WISP.)
static func streak(n: CanvasItem, p: Vector2, angle: float, length: float, size: float, c: Color,
		tex: Texture2D = null) -> void:
	n.draw_set_transform(p, angle)
	n.draw_texture_rect(tex if tex != null else STREAK, Rect2(-length, -size, length + size, size * 2.0), false, c)


## The texture a particle is drawn as (one textured quad each, so they batch); null for those
## drawn as polygons (splats).
static func particle_texture(L: EffectLayer, q: Dictionary = {}) -> Texture2D:
	match L.particle:
		EffectLayer.Particle.STREAK:
			return STREAK
		EffectLayer.Particle.WISP:
			return WISP
		EffectLayer.Particle.GLINT:
			return GLINT
		EffectLayer.Particle.SHARD:
			return SHARDS[q.get("shard", 0)]
		EffectLayer.Particle.SPRITE:
			return L.texture
		EffectLayer.Particle.SPLAT:
			return null
	return DOT


static func draw_group(n: CanvasItem, g: Dictionary) -> void:
	for r: Dictionary in g.ribbons:
		_draw_ribbon(n, r)
	for s: Dictionary in g.shapes:
		var L: EffectLayer = s.L
		var u: float = s.t / s.life
		var rad: float = maxf(0.0, s.radius * _curve(L.radius_over, u))
		var c: Color = s.color
		c.a *= maxf(0.0, L.alpha * _curve(L.alpha_over, u))
		var at: Vector2 = s.at
		if L.flatten > 0.0:  # squashed: drawn round about its centre, scaled down in y
			n.draw_set_transform(at, 0.0, Vector2(1.0, 1.0 - L.flatten))
			at = Vector2.ZERO
		if L.shape == EffectLayer.Shape.DISC:
			n.draw_circle(at, rad, c)
		elif rad > 0.0:
			n.draw_arc(at, rad, 0.0, TAU, 48, c, maxf(0.5, L.width * _curve(L.width_over, u)))
		if L.flatten > 0.0:
			n.draw_set_transform(Vector2.ZERO)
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
		var angle: float = PI * 0.5 if L.streak_upright else q.rot
		streak(n, q.p + Vector2.from_angle(angle) * o * 0.5, angle, streak_length(v.length(), L.streak, size) + o * 1.5,
			size + o, Color(INK, alpha))
	n.draw_set_transform(Vector2.ZERO)
	for q: Dictionary in g.parts:
		var L: EffectLayer = q.L
		var u: float = q.frozen_u if q.has("frozen_u") else clampf(1.0 - q.life / q.max, 0.0, 1.0)
		var alpha: float = L.alpha * _curve(L.alpha_over, u)
		var ink: float = 0.0
		if q.has("rest_age") or q.has("sink_age"):
			var look: Vector2 = settle_look(q.rest_age, L.rest_time) if q.has("rest_age") else settle_look(q.sink_age, SINK_HOLD)
			ink = look.x
			alpha *= look.y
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
		if ink > 0.0:
			c = c.lerp(Color(INK, c.a), ink)
		c.a *= minf(1.0, alpha)
		_draw_particle(n, q, L, size, c)
	n.draw_set_transform(Vector2.ZERO)


static func _draw_particle(n: CanvasItem, q: Dictionary, L: EffectLayer, size: float, c: Color) -> void:
	var p: Vector2 = q.p
	var v: Vector2 = q.v
	match L.particle:
		EffectLayer.Particle.STREAK:  # along its way (its last way once it stops); a dot as it slows
			if v.length_squared() > 1.0:
				q.rot = v.angle()
			var angle: float = PI * 0.5 if L.streak_upright else q.rot
			streak(n, p, angle, streak_length(v.length(), L.streak, size), size, c)
			n.draw_set_transform(Vector2.ZERO)
		EffectLayer.Particle.WISP:  # a soft teardrop along its way, never shorter than twice its size
			if v.length_squared() > 1.0:
				q.rot = v.angle()
			streak(n, p, q.rot, streak_length(v.length(), L.streak, size * 2.0), size, c, WISP)
			n.draw_set_transform(Vector2.ZERO)
		EffectLayer.Particle.GLINT:  # a star whose size pulses in and out over its life
			var u: float = clampf(1.0 - q.life / q.max, 0.0, 1.0)
			var k: float = sin(PI * u)
			n.draw_set_transform(p, q.rot)
			n.draw_texture_rect(GLINT, Rect2(-size * k, -size * k, size * k * 2.0, size * k * 2.0), false, c)
			n.draw_set_transform(Vector2.ZERO)
		EffectLayer.Particle.SHARD:  # `size` is half its width
			n.draw_set_transform(p, q.rot)
			n.draw_texture_rect(SHARDS[q.shard], Rect2(-size, -size, size * 2.0, size * 2.0), false, c)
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
			n.draw_set_transform(p, v.angle() if v.length_squared() > 1.0 else PI / 2.0, Vector2(k, 1.0 / sqrt(k)))
			if L.outline > 0.0:  # an ink edge under it
				dot(n, Vector2.ZERO, size + L.outline, Color(INK, c.a))
			dot(n, Vector2.ZERO, size, c)
			n.draw_set_transform(Vector2.ZERO)
		EffectLayer.Particle.SPLAT:
			if size < 0.3:  # (gone: too small to fill)
				return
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


## A tapering strip through where the host (or a tongue) has been, and its lighter core over it:
## one triangle array per ribbon (no polygons to triangulate, so tight curls still draw).
static func _draw_ribbon(n: CanvasItem, r: Dictionary) -> void:
	var strip: Dictionary = ribbon_strip(r)
	if strip.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), strip.indices, strip.points, strip.colors)


## A ribbon's triangles: { points, colors, indices, half (each strip's half-widths) }. Two points
## (left, right) per trail point, coloured by `colors` (head to tail) or its colour, faded by
## `alpha_over`; with `core`, a narrower strip in `core_color` after (so over) it. Empty when it has
## fewer than two points. (Every number per point is worked out once for both strips: this runs
## for every ribbon every step.)
static func ribbon_strip(r: Dictionary) -> Dictionary:
	var L: EffectLayer = r.L
	var pp: PackedVector2Array = r.p
	var born: PackedFloat32Array = r.born
	var n: int = pp.size()
	if n < 2:
		return {}
	var now: float = r.now
	var life: float = maxf(L.life, 0.0001)
	var at: PackedVector2Array = PackedVector2Array()
	at.resize(n)
	var u: PackedFloat32Array = PackedFloat32Array()
	u.resize(n)
	for i: int in n:
		var age: float = now - born[i]
		at[i] = pp[i] + L.drift * age
		u[i] = minf(1.0, age / life)
	var passes: int = 2 if L.core > 0.0 else 1
	var points: PackedVector2Array = PackedVector2Array()
	points.resize(n * 2 * passes)
	var colors: PackedColorArray = PackedColorArray()
	colors.resize(n * 2 * passes)
	var half: PackedFloat32Array = PackedFloat32Array()
	half.resize(n)
	var half_core: PackedFloat32Array = PackedFloat32Array()
	half_core.resize(n if passes == 2 else 0)
	var base: Color = r.color
	for i: int in n:
		var side: Vector2 = (at[mini(n - 1, i + 1)] - at[maxi(0, i - 1)]).normalized().orthogonal()
		var w: float = L.width * 0.5 * (L.width_over.sample(u[i]) if L.width_over != null else 1.0)
		var fade: float = maxf(0.0, L.alpha * (L.alpha_over.sample(u[i]) if L.alpha_over != null else 1.0))
		var c: Color = L.colors.sample(u[i]) if L.colors != null else base
		c.a *= fade
		var k: int = i * 2
		points[k] = at[i] + side * w
		points[k + 1] = at[i] - side * w
		colors[k] = c
		colors[k + 1] = c
		half[i] = w
		if passes == 2:
			var wc: float = w * L.core
			var cc: Color = L.core_color
			cc.a *= fade
			k += n * 2
			points[k] = at[i] + side * wc
			points[k + 1] = at[i] - side * wc
			colors[k] = cc
			colors[k + 1] = cc
			half_core[i] = wc
	var indices: PackedInt32Array = PackedInt32Array()
	indices.resize((n - 1) * 6 * passes)
	var j: int = 0
	for pass_: int in passes:
		for i: int in n - 1:
			var k: int = pass_ * n * 2 + i * 2
			indices[j] = k
			indices[j + 1] = k + 1
			indices[j + 2] = k + 2
			indices[j + 3] = k + 1
			indices[j + 4] = k + 3
			indices[j + 5] = k + 2
			j += 6
	var halves: Array[PackedFloat32Array] = [half]
	if passes == 2:
		halves.append(half_core)
	return { "points": points, "colors": colors, "indices": indices, "half": halves }
