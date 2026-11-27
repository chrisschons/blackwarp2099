@tool
class_name Lamps
extends Node
## An area's lamps (plans/complete/light.md L3), made by its first LampLight (Lamps.of). Each frame it gives
## every lamp a row of the depth shader's lamp table (its energy says which, 1–8) and writes the
## table onto the lamp-lit materials: the play layer and layers within AtmosphereDef.NEAR_DEPTH of
## it. It marks those layers' things with LampLight.LAMP_MASK so lamps light only them (not far
## mountains), skipping glow nodes and things with a material of their own. While playing, solid
## terrain gets LightOccluder2Ds (lamps cut off behind it) and each lamp with `shadows` gets hatched
## shadow shapes (halftone dots) behind the play layer, shrinking with distance and following the lamp's
## brightness. More than 8 lamps share the 8th row.

const ROWS: int = 8
const NAME: String = "_Lamps"
const REFRESH: float = 0.5  ## seconds between looking for lamps again

var area: Area
var _lamps: Array[LampLight] = []
var _since: float = REFRESH
var _marked: Dictionary = {}  ## CanvasItem roots whose things carry the lamp mask
var _shadows: Node2D
var _hatch: Dictionary = {}  ## LampLight → [ShaderMaterial, position it was built at, its CanvasGroup]
var _mask_mat: ShaderMaterial
var _solids: Array[PackedVector2Array] = []


## The area's Lamps, made on first use.
static func of(a: Area) -> Lamps:
	var l: Lamps = a.get_node_or_null(NAME) as Lamps
	if l == null:
		l = Lamps.new()
		l.name = NAME
		l.area = a
		a.add_child(l, false, Node.INTERNAL_MODE_BACK)
	return l


func _ready() -> void:
	if area == null:
		area = get_parent() as Area
	_prepare.call_deferred()


func _prepare() -> void:
	if area == null or not is_inside_tree():
		return
	mark_all()
	if not Engine.is_editor_hint():
		get_tree().node_added.connect(_on_node_added)
		_build_occluders()


# ---------------- the lamp mask ----------------

## Marks the play layer's things and the near layers' with the lamp mask.
func mark_all() -> void:
	_marked.clear()
	for r: CanvasItem in Area.play_roots(area):
		_marked[r] = true
		mark(r)
	for n: Node in area.find_children("*", "Node2D", true, false):
		if (n is DepthLayer or n is Parallax2D) and not is_zero_approx(Area.depth_of(n)) \
				and absf(Area.depth_of(n)) <= AtmosphereDef.NEAR_DEPTH:
			_marked[n] = true
			mark(n)


## `item` and its children carry the lamp mask (not glow nodes, not things with their own material).
static func mark(item: CanvasItem) -> void:
	if item.is_in_group(AtmosphereDef.GLOW) or item is LampLight or (item.material != null and not AtmosphereDef.is_masked(item)):
		return
	RenderingServer.canvas_item_set_light_mask(item.get_canvas_item(), item.light_mask | LampLight.LAMP_MASK)
	for c: Node in item.get_children():
		if c is CanvasItem:
			mark(c)


func _on_node_added(n: Node) -> void:
	if n is CanvasItem:
		_adopt.call_deferred(n)


func _adopt(n: Node) -> void:
	if not is_instance_valid(n) or not n.is_inside_tree():
		return
	var p: Node = n.get_parent()
	while p != null and p is CanvasItem:
		if p.is_in_group(AtmosphereDef.GLOW) or ((p as CanvasItem).material != null and not AtmosphereDef.is_masked(p)):
			return
		if _marked.has(p):
			mark(n as CanvasItem)
			return
		p = p.get_parent()


# ---------------- each frame: the lamp table ----------------

func _process(delta: float) -> void:
	if area == null:
		return
	_since += delta
	if _since >= REFRESH:
		_since = 0.0
		_lamps.clear()
		for n: Node in area.find_children("*", "LampLight", true, false):
			_lamps.append(n)
	if _lamps.is_empty():
		return
	var glow: float = area.glow_now()
	var strength: PackedFloat32Array = []
	var bands: PackedFloat32Array = []
	var edge: PackedFloat32Array = []
	var dot: PackedFloat32Array = []
	var rim: PackedFloat32Array = []
	var dist: PackedFloat32Array = []
	var mode: PackedInt32Array = []
	var hold: PackedFloat32Array = []
	for i: int in ROWS:
		var l: LampLight = _lamps[mini(i, _lamps.size() - 1)]
		strength.append(brightness(l, glow))
		bands.append(float(l.bands))
		edge.append(l.edge)
		dot.append(l.dot_size)
		rim.append(l.rim_width)
		dist.append(l.line_dist)
		mode.append(int(l.line_mode))
		hold.append(l.hold)
	for i: int in _lamps.size():
		var e: float = float(mini(i, ROWS - 1) + 1)
		if not is_equal_approx(_lamps[i].energy, e):
			_lamps[i].energy = e
	_feed_grids()
	for m: ShaderMaterial in lit_materials():
		m.set_shader_parameter(&"lamp_strength", strength)
		m.set_shader_parameter(&"lamp_bands", bands)
		m.set_shader_parameter(&"lamp_edge", edge)
		m.set_shader_parameter(&"lamp_dot", dot)
		m.set_shader_parameter(&"lamp_rim", rim)
		m.set_shader_parameter(&"lamp_line_dist", dist)
		m.set_shader_parameter(&"lamp_line_mode", mode)
		m.set_shader_parameter(&"lamp_hold", hold)
	if not Engine.is_editor_hint():
		_update_hatch(glow)


## A lamp's strength now: its own, times the time's glow unless always on.
static func brightness(l: LampLight, glow: float) -> float:
	return l.strength * (1.0 if l.always_on else clampf(glow, 0.0, 1.0))


## The depth materials lamps light: the play layer's and near layers'.
func lit_materials() -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	if area._play_mat != null:
		out.append(area._play_mat)
	for layer: Node in area._air_mats:
		if is_instance_valid(layer) and absf(Area.depth_of(layer)) <= AtmosphereDef.NEAR_DEPTH:
			out.append(area._air_mats[layer])
	for item: Node in area._masked:
		if is_instance_valid(item):
			out.append((item as CanvasItem).material)
	return out


## Each lit material's layer transform (canvas → layer), so the lamp fringes' dots sit in the
## layer and stay put as the camera moves (layers are scaled about the camera each frame).
func _feed_grids() -> void:
	if area._play_mat != null:
		_feed_grid(area._play_mat, null)
	for layer: Node in area._air_mats:
		if is_instance_valid(layer) and absf(Area.depth_of(layer)) <= AtmosphereDef.NEAR_DEPTH:
			_feed_grid(area._air_mats[layer], layer)
	for item: Node in area._masked:
		if is_instance_valid(item):
			var layer: Node = item.get_parent()
			while layer != null and layer != area and not layer is DepthLayer:
				layer = layer.get_parent()
			_feed_grid((item as CanvasItem).material, layer if layer is DepthLayer else null)


static func _feed_grid(m: ShaderMaterial, layer: Node) -> void:
	var t: Transform2D = (layer as Node2D).global_transform if layer is Node2D else Transform2D.IDENTITY
	m.set_shader_parameter(&"grid_origin", t.origin)
	m.set_shader_parameter(&"grid_scale", maxf(t.x.length(), 0.0001))


# ---------------- shadows ----------------

func _build_occluders() -> void:
	_solids.clear()
	var holder: Node2D = Node2D.new()
	holder.name = "_Occluders"
	area.add_child(holder, false, Node.INTERNAL_MODE_BACK)
	var inv: Transform2D = holder.global_transform.affine_inverse()
	for n: Node in area.find_children("*", "CollisionPolygon2D", true, false):
		var cp: CollisionPolygon2D = n
		if not cp.get_parent() is StaticBody2D or cp.polygon.size() < 3:
			continue
		var poly: PackedVector2Array = cp.global_transform * cp.polygon
		_solids.append(poly)
		var o: LightOccluder2D = LightOccluder2D.new()
		var op: OccluderPolygon2D = OccluderPolygon2D.new()
		op.polygon = inv * poly
		o.occluder = op
		holder.add_child(o)


## Rebuilds a lamp's shadow shapes when it's new or has moved; sets every lamp's shadow brightness.
## The shapes live under the area itself, in world space like the terrain (not inside a depth
## layer, which is scaled about the camera), drawn just behind the play layer.
func _update_hatch(glow: float) -> void:
	if _shadows == null:
		_shadows = Node2D.new()
		_shadows.name = "_Shadows"
		_shadows.add_to_group(AtmosphereDef.GLOW)
		for n: Node in area.find_children("*", "DepthLayer", true, false):
			if is_zero_approx(Area.depth_of(n)):
				_shadows.z_index = (n as Node2D).z_index - 1
				break
		area.add_child(_shadows, false, Node.INTERNAL_MODE_FRONT)
	for l: LampLight in _lamps:
		if not l.shadows:
			continue
		var at: Vector2 = l.global_position
		var h: Array = _hatch.get(l, [])
		if h.is_empty() or (h[1] as Vector2).distance_to(at) > 1.0:
			_build_hatch(l, at)
			h = _hatch[l]
		(h[0] as ShaderMaterial).set_shader_parameter(&"strength", clampf(brightness(l, glow), 0.0, 1.0))
		Fx.feed_group(h[0] as ShaderMaterial, get_viewport(), 0.0)  # the dots stay put in the world


func _build_hatch(l: LampLight, at: Vector2) -> void:
	var old: Array = _hatch.get(l, [])
	if not old.is_empty() and is_instance_valid(old[2]):
		(old[2] as Node).queue_free()
	if _mask_mat == null:
		_mask_mat = ShaderMaterial.new()
		_mask_mat.shader = load("res://fx/hatch_mask.gdshader")
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://fx/hatch.gdshader")
	var reach: float = l.radius * absf(l.global_scale.x)
	m.set_shader_parameter(&"pattern", int(l.shadow_pattern))
	m.set_shader_parameter(&"spacing", l.shadow_dot_size)
	m.set_shader_parameter(&"ink", l.shadow_ink)
	m.set_shader_parameter(&"contrast", l.shadow_contrast)
	m.set_shader_parameter(&"soft", l.shadow_soft)
	# The shapes draw a mask into the group; the group's shader prints it as whole dots, which
	# can reach past the shapes (the margin leaves room for them).
	var group: CanvasGroup = CanvasGroup.new()
	group.material = m
	group.fit_margin = (l.shadow_dot_size * 1.5 + l.shadow_soft) * 2.0  # (world px; generous for zoom)
	group.clear_margin = group.fit_margin
	_shadows.add_child(group)
	var inv: Transform2D = group.global_transform.affine_inverse()
	for poly: PackedVector2Array in _solids:
		if not near(poly, at, reach):
			continue
		var solid: Polygon2D = Polygon2D.new()  # the terrain itself, so the dots meet it
		solid.polygon = inv * poly
		var vc: PackedColorArray = []
		for v: Vector2 in poly:
			vc.append(Color(1.0, 0.0, 1.0, maxf(0.0, 1.0 - v.distance_to(at) / reach)))
		solid.vertex_colors = vc
		solid.material = _mask_mat
		group.add_child(solid)
		for q: PackedVector2Array in shadow_faces(poly, at, reach):
			var p: Polygon2D = Polygon2D.new()
			p.polygon = inv * q
			p.vertex_colors = closeness(q, at, reach)
			p.material = _mask_mat
			group.add_child(p)
	_hatch[l] = [m, at, group]


## The shadow of polygon `poly` from a light at `light`, out to `reach`: one quad per edge, from the
## edge out along the rays through its ends. Their union is the shadow (and the polygon itself).
static func shadow_quads(poly: PackedVector2Array, light: Vector2, reach: float) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for i: int in poly.size():
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		out.append(PackedVector2Array([a, b, b + (b - light).normalized() * reach, a + (a - light).normalized() * reach]))
	return out


## The shadow quads that are drawn: only the edges facing away from the light, where the shadow
## leaves the terrain (together they cover all of the shadow outside the polygon). Each point gets
## one start value, from the terrain it's just behind (the quads of the edges facing the light
## cover the polygon itself and overlap these with other values).
static func shadow_faces(poly: PackedVector2Array, light: Vector2, reach: float) -> Array[PackedVector2Array]:
	var area2: float = 0.0
	for i: int in poly.size():
		area2 += poly[i].cross(poly[(i + 1) % poly.size()])
	var out: Array[PackedVector2Array] = []
	var quads: Array[PackedVector2Array] = shadow_quads(poly, light, reach)
	for i: int in poly.size():
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		var outward: Vector2 = Vector2(b.y - a.y, a.x - b.x) * signf(area2)
		if outward.dot((a + b) * 0.5 - light) > 0.0:
			out.append(quads[i])
	return out


## A shadow quad's corners for the shadow shader: red 1 at the terrain edge (the quad's first two
## corners) and 0 at the far end; alpha = closeness to the light, 1 − distance / reach (0 past it).
static func closeness(q: PackedVector2Array, light: Vector2, reach: float) -> PackedColorArray:
	var out: PackedColorArray = []
	for i: int in q.size():
		out.append(Color(1.0 if i < 2 else 0.0, 0, 0, maxf(0.0, 1.0 - q[i].distance_to(light) / reach)))
	return out


## A point is in polygon `poly`'s shadow from `light` (within `reach`).
static func in_shadow(p: Vector2, poly: PackedVector2Array, light: Vector2, reach: float) -> bool:
	for q: PackedVector2Array in shadow_quads(poly, light, reach):
		if Geometry2D.is_point_in_polygon(p, q):
			return true
	return false


## Some of `poly` is within `reach` of `at`.
static func near(poly: PackedVector2Array, at: Vector2, reach: float) -> bool:
	if Geometry2D.is_point_in_polygon(at, poly):
		return true
	for i: int in poly.size():
		var c: Vector2 = Geometry2D.get_closest_point_to_segment(at, poly[i], poly[(i + 1) % poly.size()])
		if c.distance_to(at) <= reach:
			return true
	return false
