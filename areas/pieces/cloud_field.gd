@tool
class_name CloudField
extends Node2D
## Fills its depth layer with drifting clouds (plans/sky.md SK2): picks CloudDefs by weight, places
## them in a band (`y_min`–`y_max`, layer-local px) with a minimum gap, drifts them with the
## area's wind at their height × `drift` (far layers slower) plus a per-cloud variation, and wraps
## the ones that leave (plus a margin of the widest cloud) to the upwind side with a new seed, so the
## sky never repeats exactly. While drifting each cloud slowly reshapes (its noise creeps; its tail
## stretches with the wind). The weather's cloud cover (WeatherPhase.cloud_cover, SK4) can add clouds
## on top of `cover`. The clouds are internal children (never saved); the editor shows them still.

@export var defs: Array[CloudDef] = []:
	set(v):
		defs = v
		_respawn()
## Each def's weight (missing: 1).
@export var weights: PackedFloat32Array = []:
	set(v):
		weights = v
		_respawn()
## How much of `max_count` is out (0: none).
@export_range(0, 1, 0.01) var cover: float = 0.5:
	set(v):
		cover = v
		_respawn()
@export_range(0, 80) var max_count: int = 12:
	set(v):
		max_count = v
		_respawn()
## The band they float in (layer-local y) and the span they drift across (x; max ≤ min: the area's
## width).
@export var y_min: float = 100.0:
	set(v):
		y_min = v
		_respawn()
@export var y_max: float = 500.0:
	set(v):
		y_max = v
		_respawn()
@export var x_min: float = 0.0:
	set(v):
		x_min = v
		_respawn()
@export var x_max: float = 0.0:
	set(v):
		x_max = v
		_respawn()
## Scale per cloud, a random pick between these.
@export var scale_min: float = 0.6:
	set(v):
		scale_min = v
		_respawn()
@export var scale_max: float = 1.0:
	set(v):
		scale_max = v
		_respawn()
## The least space between two clouds at spawn (px, either way).
@export var min_gap: float = 40.0:
	set(v):
		min_gap = v
		_respawn()
## × the wind for this layer (far layers slower: 0.1–0.2, mid 0.4, near 0.8).
@export_range(0, 2, 0.01) var drift: float = 0.4
## How much each cloud's speed varies (± share).
@export_range(0, 1, 0.01) var speed_variation: float = 0.25
## How fast the clouds reshape (facets of noise per minute).
@export_range(0, 10, 0.05) var creep_rate: float = 1.0
## Ink on these clouds: as each def says, or forced (far fields: none).
@export_enum("As def:-1", "None:0", "Thin:1", "Heavy:2") var ink: int = -1:
	set(v):
		ink = v
		_respawn()
@export var seed: int = 1:
	set(v):
		seed = v
		_respawn()
@export_tool_button("Reroll", "RandomNumberGenerator") var reroll_button: Callable = func() -> void: seed = randi() % 100000

## The view height spans are worked out for (the game's normal camera).
const VIEW: float = 540.0
## Creep moves this much before a cloud is rebuilt.
const CREEP_STEP: float = 0.05
## Tail stretch at full wind (TAIL_WIND px/s).
const TAIL_MAX: float = 1.5
const TAIL_WIND: float = 240.0

var _clouds: Array[Cloud] = []
var _speed: Dictionary = {}  ## Cloud → its speed factor (1 ± variation)
var _built: Dictionary = {}  ## Cloud → the creep it was last built at
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _spawned: int = 0  ## seeds handed out (each cloud gets the next)
var _queued: bool = false


func _ready() -> void:
	_respawn()


func _respawn() -> void:
	if not is_inside_tree() or _queued:
		return
	_queued = true
	_do_respawn.call_deferred()


func _do_respawn() -> void:
	_queued = false
	for c: Cloud in _clouds:
		if is_instance_valid(c):
			c.queue_free()
	_clouds.clear()
	_speed.clear()
	_built.clear()
	_rng.seed = seed
	_spawned = 0
	var want: int = count_for(cover_now(), max_count)
	var placed: Array[Rect2] = []
	var span: Vector2 = span_x()
	for i: int in want:
		var d: CloudDef = pick(defs, weights, _rng.randf())
		if d == null:
			return
		var c: Cloud = _make(d)
		var box: Vector2 = _box(c)
		var spot: Variant = find_spot(placed, box, span, Vector2(y_min, y_max), min_gap, _rng)
		if spot == null:
			c.queue_free()
			_clouds.erase(c)
			continue
		c.position = spot
		placed.append(rect_of(spot, box))


## The x span the clouds drift across: [x_min, x_max], or what the layer shows across the area's
## width at the normal view (a far layer, scaled down, shows more of itself: layer_span).
func span_x() -> Vector2:
	if x_max > x_min:
		return Vector2(x_min, x_max)
	var a: Area = Area.current(self)
	var w: float = a.size.x if a != null else 2000.0
	var layer: DepthLayer = get_parent() as DepthLayer
	var k: float = layer.scale_for(VIEW) if layer != null else 1.0
	return layer_span(w, k, VIEW * 16.0 / 9.0) - Vector2(position.x, position.x)


## The layer-local x a layer at scale `k` shows while the camera crosses an area `w` wide with a
## view `view_w` wide (the camera's centre stays half a view inside the area).
static func layer_span(w: float, k: float, view_w: float) -> Vector2:
	var half: float = view_w * 0.5
	var reach: float = half / maxf(k, 0.05)
	if w <= view_w:
		return Vector2(w * 0.5 - reach, w * 0.5 + reach)
	return Vector2(half - reach, w - half + reach)


## The cover now: the field's own, or the weather's when it's more (outdoors).
func cover_now() -> float:
	if Engine.is_editor_hint():
		return cover
	var a: Area = Area.current(self)
	var exposure: float = a.rain_exposure if a != null else 1.0
	return field_cover(cover, WorldWeather.cloud_cover(), exposure)


## A cloud's size (w, h) in the field (its scale applied).
func _box(c: Cloud) -> Vector2:
	if c.is_art():
		return c.art_size() * absf(c.scale.x)
	var b: Dictionary = CloudShape.build(c.the_def(), c.seed, c.wind_side)
	var top: float = 0.0
	for p: PackedVector2Array in (b.pieces as Array):
		for v: Vector2 in p:
			top = minf(top, v.y)
	var w: float = float(b.width) * 1.3  # strands and upper tiers reach past the base
	return Vector2(w, -top) * absf(c.scale.x)


func _make(d: CloudDef) -> Cloud:
	var c: Cloud = Cloud.new()
	c.def = d
	c.seed = seed * 7919 + _spawned * 131 + 1
	_spawned += 1
	c.ink = ink
	c.wind_side = -1 if _wind_x() < 0.0 else 1
	var k: float = _rng.randf_range(scale_min, maxf(scale_min, scale_max))
	c.scale = Vector2(k, k)
	add_child(c, false, INTERNAL_MODE_BACK)
	_clouds.append(c)
	_speed[c] = 1.0 + _rng.randf_range(-speed_variation, speed_variation)
	_built[c] = 0.0
	return c


func _wind_x() -> float:
	var a: Area = Area.current(self)
	if a == null:
		return 0.0
	var w: Dictionary = a.wind()
	if w.is_empty():
		return 0.0
	return Area.wind_from(w, global_position + Vector2(0, (y_min + y_max) * 0.5), Area.wind_clock()).x


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _clouds.is_empty() and count_for(cover_now(), max_count) == 0:
		return
	var a: Area = Area.current(self)
	var w: Dictionary = a.wind() if a != null else {}
	var t: float = Area.wind_clock()
	var span: Vector2 = span_x()
	var widest: float = 0.0
	for c: Cloud in _clouds:
		widest = maxf(widest, c.width() * absf(c.scale.x))
	var want: int = count_for(cover_now(), max_count)
	var tail_k: float = 1.0
	for c: Cloud in _clouds.duplicate():
		var wx: float = Area.wind_from(w, global_position + c.position, t).x if not w.is_empty() else 0.0
		tail_k = 1.0 + (TAIL_MAX - 1.0) * clampf(absf(wx) / TAIL_WIND, 0.0, 1.0)
		c.position.x += drift_speed(wx, drift, _speed.get(c, 1.0)) * delta
		var cw: float = c.width() * absf(c.scale.x)
		var wr: Dictionary = wrapped(c.position.x, cw, span, widest * 0.5, signf(wx))
		if wr.wrap:
			if _clouds.size() > want:
				_clouds.erase(c)
				_speed.erase(c)
				_built.erase(c)
				c.queue_free()
				continue
			c.seed = seed * 7919 + _spawned * 131 + 1
			_spawned += 1
			c.wind_side = -1 if wx < 0.0 else 1
			c.position = Vector2(wr.x, _rng.randf_range(y_min, y_max))
		c.creep += creep_rate / 60.0 * delta
		if c.the_def().style == CloudDef.Style.PUFFY:
			continue  # puffy clouds keep their shape (rebuilding them is costly)
		if absf(c.creep - float(_built.get(c, 0.0))) >= CREEP_STEP or absf(c.tail_k - tail_k) > 0.05:
			_built[c] = c.creep
			c.reshape(c.creep, tail_k)
	# More cover (the weather): new clouds come in from upwind, off the edge.
	if _clouds.size() < want:
		var d: CloudDef = pick(defs, weights, _rng.randf())
		if d != null:
			var c: Cloud = _make(d)
			var wx: float = _wind_x()
			var cw: float = _box(c).x
			c.position = Vector2(span.x - widest * 0.5 - cw * 0.5 if wx >= 0.0 else span.y + widest * 0.5 + cw * 0.5,
				_rng.randf_range(y_min, y_max))


## How many clouds a cover gives (0: none).
static func count_for(c: float, max_n: int) -> int:
	return roundi(clampf(c, 0.0, 1.0) * float(max_n))


## The field's cover with the weather's: the more of the two (the weather × the area's exposure).
static func field_cover(own: float, weather: float, exposure: float) -> float:
	return maxf(own, weather * clampf(exposure, 0.0, 1.0))


## The x speed of a cloud: the wind × the layer's drift × the cloud's own factor.
static func drift_speed(wind_x: float, layer_drift: float, own: float) -> float:
	return wind_x * layer_drift * own


## A cloud of width `w` at `x` that has left `span` (plus `margin`) downwind (`dir` the wind's
## sign) goes back to the upwind side, off the edge: { wrap, x }.
static func wrapped(x: float, w: float, span: Vector2, margin: float, dir: float) -> Dictionary:
	if dir > 0.0 and x - w * 0.5 > span.y + margin:
		return { "wrap": true, "x": span.x - margin - w * 0.5 }
	if dir < 0.0 and x + w * 0.5 < span.x - margin:
		return { "wrap": true, "x": span.y + margin + w * 0.5 }
	return { "wrap": false, "x": x }


## A def by weight (`r` 0..1).
static func pick(list: Array[CloudDef], w: PackedFloat32Array, r: float) -> CloudDef:
	var total: float = 0.0
	for i: int in list.size():
		if list[i] != null:
			total += w[i] if i < w.size() else 1.0
	if total <= 0.0:
		return null
	var at: float = r * total
	for i: int in list.size():
		if list[i] == null:
			continue
		at -= w[i] if i < w.size() else 1.0
		if at <= 0.0:
			return list[i]
	for i: int in range(list.size() - 1, -1, -1):
		if list[i] != null:
			return list[i]
	return null


## The box a cloud of size `box` (w, h) at `p` (its base centre) takes.
static func rect_of(p: Vector2, box: Vector2) -> Rect2:
	return Rect2(p.x - box.x * 0.5, p.y - box.y, box.x, box.y)


## A spot (base centre) for a cloud of size `box` in the span and band, at least `gap` from every
## placed box; null when none is found in a few tries.
static func find_spot(placed: Array[Rect2], box: Vector2, span: Vector2, band: Vector2, gap: float,
		rng: RandomNumberGenerator) -> Variant:
	for i: int in 40:
		var p: Vector2 = Vector2(rng.randf_range(span.x, span.y), rng.randf_range(band.x, maxf(band.x, band.y)))
		var r: Rect2 = rect_of(p, box).grow(gap * 0.5)
		var ok: bool = true
		for q: Rect2 in placed:
			if r.intersects(q.grow(gap * 0.5)):
				ok = false
				break
		if ok:
			return p
	return null


## The clouds now (tests, benches).
func clouds() -> Array[Cloud]:
	return _clouds
