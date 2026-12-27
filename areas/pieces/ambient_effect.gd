@tool
class_name AmbientEffect
extends Node2D
## Loops an effect in place, as scenery (plans/complete/particles.md P3): drips under an overhang, glints on a
## dress, motes in a sunbeam. Place it anywhere: in a depth layer, the play layer, or on a moving
## thing. Its particles live and draw in its own space, so they move, scale and parallax with it, and
## take its layer's light and haze (a lit effect); an unlit effect glows (it joins the glow group).
## Steps and draws with Fx's own functions. ActiveWhen on it (or a parent) limits it to a time.
##
## Polygon emitters (From = Polygon) use a Polygon2D child (or `shape`), hidden while playing; with
## `from_solids` they use the area's solid outlines in view instead (drips under every overhang).
## Layers that `collide` hit the area's solids with `hit_solids` on (for the play layer; a depth
## layer's solids aren't the area's). `on_land` caps count per second here (it plays forever).

## The effect to loop.
@export var effect: EffectDef:
	set(v):
		effect = v
		update_configuration_warnings()
@export var playing: bool = true
## Most particles at once (the oldest go first).
@export_range(1, 3000, 1) var cap: int = 300
## Stops stepping (and emitting) while its shape is off screen by more than `margin`.
@export var sleep_off_screen: bool = true
@export_range(0, 2000, 10, "suffix:px") var margin: float = 200.0
## A Polygon2D for polygon emitters (empty: the first Polygon2D child).
@export var shape: NodePath
## Polygon emitters use the area's solid outlines in view instead of a polygon.
@export var from_solids: bool = false
## Colliding layers hit the area's solids (only right in the play layer).
@export var hit_solids: bool = true
## × every emitter's rate (the rain sets it each frame for its splashes and drips; 0: none).
@export_range(0, 1000, 0.01) var rate_scale: float = 1.0
## How it changes in the rain (smoke: content/effects/smoke-rain.tres). Empty: it doesn't.
@export var rain_response: RainResponse

## The rain this emitter shows now, eased toward the area's (rain_response).
var rain: float = 0.0
var _rain_applied: float = 0.0
var _original: EffectDef  ## the effect as picked (rain_response works on a copy of it)

## How often the solids in view are looked up again.
const VIEW_EVERY: float = 0.25

var _g: Dictionary = { "parts": [], "shapes": [], "ribbons": [] }
var _inst: Dictionary = {}
var _t: float = 0.0
var _landed: Array[Dictionary] = []
var _local_rect: Rect2 = Rect2()  ## its shape's bounds in its own space (for sleeping)
var _solids: Solids  ## nearby solids in its own space (for colliding layers)
var _area: Area
var _view_t: float = 0.0
var _asleep: bool = false
var _lands_t: float = 0.0
## With shader stages (metaball, halftone, posterize): its particles draw in here, the group's
## shader runs the stages and (lit) its layer's look, fed by the area (Area.track_look).
var _group: CanvasGroup
var _drawer: Node2D
var _refract: ShaderMaterial  ## heat haze (an effect with a refract layer and no group stages)


func _enter_tree() -> void:
	if effect != null and not effect.lit:
		add_to_group(AtmosphereDef.GLOW)


func _get_configuration_warnings() -> PackedStringArray:
	return PackedStringArray() if effect != null else PackedStringArray(["Pick an effect to loop."])


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_area = Area.current(self)
	if rain_response != null and effect != null:
		_original = effect
		effect = effect.duplicate(true)
	var poly: Polygon2D = _shape_node()
	if poly != null:
		poly.visible = false
	_restart()
	_group = Fx.shader_group(effect) if effect != null else null
	if _group != null:
		_drawer = Node2D.new()
		_drawer.draw.connect(func() -> void: Fx.draw_group(_drawer, _g))
		_group.add_child(_drawer)
		add_child(_group)
		if effect.lit and _area != null:
			_area.track_look(_group.material, self)
	elif effect != null:
		_refract = refract_material(effect)
		if _refract != null:
			material = _refract


func _exit_tree() -> void:
	if _group != null and _area != null:
		_area.untrack_look(_group.material)


## A heat-haze material for an effect with a refract layer (its particles show what's behind them
## bent, as Fx does for played effects), else null.
static func refract_material(e: EffectDef) -> ShaderMaterial:
	for L: EffectLayer in e.layers:
		if L.kind == EffectLayer.Kind.SHADER and L.shader == &"refract":
			var m: ShaderMaterial = ShaderMaterial.new()
			m.shader = Fx.REFRACT_SHADER
			for k: Variant in L.params:
				m.set_shader_parameter(StringName(k), L.params[k])
			return m
	return null


## (Tests.) The shader group's material, or null.
func group_material() -> ShaderMaterial:
	return _group.material if _group != null else null


## Starts the effect over: bursts fire, rates begin, shapes are built.
func _restart() -> void:
	_g = { "parts": [], "shapes": [], "ribbons": [] }
	_landed = []
	if effect == null:
		return
	_inst = { "def": effect, "at": Vector2.ZERO, "dir": Vector2.RIGHT, "color": effect.color, "power": 1.0,
		"set": {}, "count": -1, "speed": 0.0, "acc": [], "shapes": {} }
	var poly: Polygon2D = _shape_node()
	var local: Array[PackedVector2Array] = []
	if poly != null:
		local.append((global_transform.affine_inverse() * poly.global_transform) * poly.polygon)
	_local_rect = bounds(local) if not local.is_empty() else Rect2(-margin, -margin, margin * 2.0, margin * 2.0)
	for L: EffectLayer in effect.layers:
		_inst.acc.append(0.0)
		if L.kind == EffectLayer.Kind.EMITTER and L.from == EffectLayer.From.POLYGON and not from_solids:
			_inst.shapes[L] = EmitShape.build(local, L.edge_facing, L.edge_tolerance)
	_view_t = VIEW_EVERY  # (solids in view: on the first step)
	for L: EffectLayer in effect.layers:
		if L.kind == EffectLayer.Kind.EMITTER and L.burst > 0 and L.at <= 0.0 and not from_solids:
			Fx.emit_into(_g, _inst, L, L.burst)


func _shape_node() -> Polygon2D:
	if not shape.is_empty():
		return get_node_or_null(shape) as Polygon2D
	for c: Node in get_children():
		if c is Polygon2D:
			return c
	return null


## The box round some polygons.
static func bounds(polys: Array[PackedVector2Array]) -> Rect2:
	var r: Rect2 = Rect2()
	var first: bool = true
	for poly: PackedVector2Array in polys:
		for p: Vector2 in poly:
			r = Rect2(p, Vector2.ZERO) if first else r.expand(p)
			first = false
	return r


## Whether something at `screen_rect` (screen pixels) is within `margin` of a `view`-sized screen.
static func awake(screen_rect: Rect2, view: Vector2, margin_px: float) -> bool:
	return Rect2(Vector2.ZERO, view).grow(margin_px).intersects(screen_rect, true)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or effect == null or _inst.is_empty():
		return
	if sleep_off_screen and not from_solids:
		var screen: Rect2 = get_global_transform_with_canvas() * _local_rect
		_asleep = not awake(screen, get_viewport_rect().size, margin)
		if _asleep:
			return
	_t += delta
	_view_t += delta
	if _original != null:
		_follow_rain(delta)
	_lands_t += delta
	if _lands_t >= 1.0:  # (on_land_max: per second)
		_lands_t = 0.0
		_inst.erase("lands")
	if _view_t >= VIEW_EVERY:
		_view_t = 0.0
		_look_at_solids()
	if playing:
		for i: int in effect.layers.size():
			var L: EffectLayer = effect.layers[i]
			if L.kind == EffectLayer.Kind.EMITTER and L.rate > 0.0 and _t >= L.at:
				var n: int = Fx.rate_count(_inst, i, L, delta * rate_scale)
				if n > 0:
					Fx.emit_into(_g, _inst, L, n)
	var w: Dictionary = _area.wind() if _area != null else {}
	if not w.is_empty():  # (its particles are in its own space; the wind is the world's)
		w.xf = global_transform
		w.inv = global_transform.affine_inverse()
		w.t = Area.wind_clock()
	# Water: only in world space (an emitter on the play layer at the origin), where its points are
	# the water's.
	var waters: Array[Water] = _area.waters if _area != null and global_transform.is_equal_approx(Transform2D.IDENTITY) \
		else ([] as Array[Water])
	for q: Dictionary in _g.parts:
		Fx.step_particle(q, q.L, delta, _t, _solids, _landed, w, waters)
	if _g.parts.size() > cap:
		_g.parts = _g.parts.slice(_g.parts.size() - cap)
	_g.parts = _g.parts.filter(func(q: Dictionary) -> bool: return q.life > 0.0)
	for e: Dictionary in _landed:  # landing effects: their emitters, here, in this space
		if e.has("water"):  # a drip reaching the water: a tiny splash, a ring, a push
			(e.water as Water).particle_hit(e.at, e.v)
			continue
		if e.has("pop"):  # a bubble reaching the surface
			(e.pop as Water).pop(e.at)
			continue
		var sub: Dictionary = { "def": e.def, "at": e.at, "dir": e.dir, "color": (e.def as EffectDef).color,
			"power": 1.0, "set": {}, "count": -1 }
		for L: EffectLayer in (e.def as EffectDef).layers:
			if L.kind == EffectLayer.Kind.EMITTER and L.burst > 0:
				Fx.emit_into(_g, sub, L, L.burst)
	_landed.clear()
	if _group != null:
		Fx.feed_group(_group.material, get_viewport(), _t)
		Redraw.once(_drawer)
	else:
		if _refract != null:
			Fx.feed_group(_refract, get_viewport(), _t)
		Redraw.once(self)


## Eases `rain` toward the area's and rewrites the effect copy when it has moved enough.
func _follow_rain(delta: float) -> void:
	var target: float = _area.rain_now() if _area != null else 0.0
	rain = RainResponse.eased(rain, target, delta, rain_response.ease_seconds)
	if target <= 0.0 and rain < 0.001:
		rain = 0.0
	if absf(rain - _rain_applied) >= 0.005 or (rain == 0.0 and _rain_applied != 0.0):
		_rain_applied = rain
		rain_response.apply(_original, effect, rain)


## The area's solids near the view, in this node's space: the shape for `from_solids` layers, and
## what colliding layers hit.
func _look_at_solids() -> void:
	if _area == null:
		return
	var needs_hits: bool = false
	for L: EffectLayer in effect.layers:
		needs_hits = needs_hits or (hit_solids and L.kind == EffectLayer.Kind.EMITTER and L.collide)
	if not from_solids and not needs_hits:
		return
	var view: Rect2 = get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	view = view.grow(margin)
	var to_local: Transform2D = global_transform.affine_inverse()
	var near: Array[PackedVector2Array] = []
	var all: Solids = _area.solids
	for k: int in all.polys.size():
		if all.boxes[k].intersects(view):
			near.append(to_local * all.polys[k])
	if needs_hits:
		_solids = Solids.new()
		for poly: PackedVector2Array in near:
			_solids.add(poly)
	if from_solids:
		var local_view: Rect2 = to_local * view
		for L: EffectLayer in effect.layers:
			if L.kind == EffectLayer.Kind.EMITTER and L.from == EffectLayer.From.POLYGON:
				_inst.shapes[L] = EmitShape.in_rect(EmitShape.build(near, L.edge_facing, L.edge_tolerance), local_view)


func _draw() -> void:
	if not Engine.is_editor_hint() and _group == null:
		Fx.draw_group(self, _g)


## How long the edges it emits from are (its first polygon edge emitter; px, in its own space):
## with `from_solids`, those in view.
func edge_length() -> float:
	if effect == null or _inst.is_empty():
		return 0.0
	for L: EffectLayer in effect.layers:
		if L.kind == EffectLayer.Kind.EMITTER and L.from == EffectLayer.From.POLYGON and L.from_edge:
			var s: Dictionary = _inst.shapes.get(L, {})
			var cum: PackedFloat32Array = s.get("edge_cum", PackedFloat32Array())
			return cum[-1] if not cum.is_empty() else 0.0
	return 0.0


## Moves where new particles start (in its own space; the rain's dust follows the view with it).
func set_emit_at(p: Vector2) -> void:
	if not _inst.is_empty():
		_inst.at = p


## (Tests and tools.) The particles now, in this node's space.
func particles() -> Array:
	return _g.parts


func asleep() -> bool:
	return _asleep
