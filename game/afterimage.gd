class_name Afterimage
extends Node2D
## Dash ghosts (Symphony of the Night style): while `emitting`, drops frozen, tinted copies of
## every visible Sprite2D / Polygon2D under the parent (the beast and rider rigs, the boost flame)
## that stay put in the world and fade out. The player adds one as its first child (so ghosts
## draw behind) and sets `emitting` while boosting or dashing. Pooled: nothing is allocated
## while it runs once the pool is warm.
##
## No first-boost hitch: the shader is shared by every Afterimage for the whole session (one per
## flat / additive pair, compiled once, not once per area), and `_warm()` builds the whole pool
## and draws one invisible ghost at load, so the first boost in an area only reuses nodes.

## Seconds between ghosts.
@export_range(0.005, 0.2, 0.005, "suffix:s") var every: float = 0.035
## Seconds a ghost takes to fade out.
@export_range(0.05, 1.5, 0.01, "suffix:s") var life: float = 0.28
## No new ghost until the parent has moved this far (px) since the last one.
@export_range(0, 40, 0.5) var min_distance: float = 4.0
## Ghosts alive at once (the oldest is reused). Should be >= life / every.
@export_range(1, 64, 1) var count: int = 12
## Tint at spawn and at the end of its life (alpha included).
@export var color_start: Color = Color(0.62, 0.38, 1.0, 0.75)
@export var color_end: Color = Color(0.25, 0.55, 1.0, 0.0)
## true: a solid silhouette in the tint. false: the art, tinted.
@export var flat: bool = true
## Add the ghosts' light instead of covering (glowier).
@export var additive: bool = false

var emitting: bool = false: set = set_emitting

var _groups: Array[Node2D] = []
var _ages: PackedFloat32Array = PackedFloat32Array()
var _next: int = 0
var _timer: float = 0.0
var _last_pos: Vector2 = Vector2.INF
var _sources: Array[Node2D] = []

## Shared shaders, by flat / additive (see _shader_for).
static var _shaders: Dictionary = {}

## A ghost's alpha for the one warm-up draw at load: drawn (so the shader compiles off the first
## boost), too faint to see.
const WARM_ALPHA: float = 0.004


## A looping area wrapped the player by `step`: the ghosts (top level, in the world) shift with it.
func loop_shift(step: Vector2) -> void:
	for g: Node2D in _groups:
		for c: Node in g.get_children():
			if c is Node2D:
				(c as Node2D).position += step
	if _last_pos != Vector2.INF:
		_last_pos += step


func _ready() -> void:
	add_to_group(Area.LOOP_SHIFT)
	top_level = true
	# Ghosts are frozen and pooled: with physics interpolation on, a reused ghost would be drawn
	# sliding from its old (far back) spot to the new one. Children inherit this.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	global_transform = Transform2D.IDENTITY
	material = _make_material()
	_ages.resize(count)
	for i in count:
		var g := Node2D.new()
		g.visible = false
		g.use_parent_material = true
		add_child(g)
		_groups.append(g)
	_warm.call_deferred()  # after the parent's rigs are in place


## Builds every ghost's nodes now (hidden), and draws one ghost once, nearly invisible, so the
## shader compiles at load instead of on the first boost.
func _warm() -> void:
	if not is_inside_tree():
		return
	_collect_sources()
	for g: Node2D in _groups:
		for j in _sources.size():
			_slot(g, j, _sources[j])
	if _groups.is_empty() or _sources.is_empty():
		return
	var g0: Node2D = _groups[0]
	var shown: int = 0
	for j in _sources.size():
		if _copy(_sources[j], g0.get_child(j) as Node2D):
			shown += 1
	if shown == 0:
		return
	g0.modulate = Color(color_start, WARM_ALPHA)
	g0.visible = true
	_ages[0] = life  # _process hides it on the next frame


func set_emitting(value: bool) -> void:
	if value and not emitting:
		_timer = 0.0  # a ghost on the first frame
		_last_pos = Vector2.INF
		_collect_sources()  # the rigs can change between boosts
	emitting = value


## One ghost now, emitting or not (a hit, a Surge start).
func burst() -> void:
	_collect_sources()
	_spawn()


## The tint along a ghost's life, t from 0 (new) to 1 (gone).
static func tint_at(t: float, start: Color, end: Color) -> Color:
	return start.lerp(end, clampf(t, 0.0, 1.0))


func _process(delta: float) -> void:
	for i in _groups.size():
		var g: Node2D = _groups[i]
		if not g.visible:
			continue
		_ages[i] += delta
		var t: float = _ages[i] / life
		if t >= 1.0:
			g.visible = false
		else:
			g.modulate = tint_at(t, color_start, color_end)

	if not emitting:
		return
	_timer -= delta
	if _timer > 0.0:
		return
	var pos: Vector2 = (get_parent() as Node2D).global_position
	if _last_pos != Vector2.INF and pos.distance_to(_last_pos) < min_distance:
		return
	_spawn()
	_timer = every
	_last_pos = pos


func _spawn() -> void:
	if _groups.is_empty() or _sources.is_empty():
		return
	var i: int = _next
	_next = (_next + 1) % _groups.size()
	var g: Node2D = _groups[i]
	var shown: int = 0
	for j in _sources.size():
		if _copy(_sources[j], _slot(g, j, _sources[j])):
			shown += 1
	for j in range(_sources.size(), g.get_child_count()):
		(g.get_child(j) as CanvasItem).visible = false
	if shown == 0:
		g.visible = false  # its children were overwritten; don't let an old ghost show them
		return
	_ages[i] = 0.0
	g.modulate = color_start
	g.visible = true
	move_child(g, -1)  # newest on top


## The ghost's j-th child, made (or remade) to match the source's type.
func _slot(g: Node2D, j: int, src: Node2D) -> Node2D:
	return slot(g, j, src)


## g's j-th child, made (or remade) to match src's type (Sprite2D / Polygon2D), using g's material
## (`use_parent`) or drawn plain.
## Shared with OcclusionOutline.
static func slot(g: Node2D, j: int, src: Node2D, use_parent: bool = true) -> Node2D:
	var want_poly: bool = src is Polygon2D
	if j < g.get_child_count():
		var have: Node2D = g.get_child(j) as Node2D
		if (have is Polygon2D) == want_poly:
			return have
		g.remove_child(have)
		have.free()
	var made: Node2D = Polygon2D.new() if want_poly else Sprite2D.new()
	made.use_parent_material = use_parent
	g.add_child(made)
	g.move_child(made, j)
	return made


func _copy(src: Node2D, dst: Node2D) -> bool:
	return copy_drawing(src, dst, flat)


## Makes dst draw what src draws, where src is (dst's parent at the world's origin). `flat`: a
## Polygon2D's own colour is left out (one tint). False when src isn't drawn (dst is hidden).
static func copy_drawing(src: Node2D, dst: Node2D, flat: bool) -> bool:
	if not is_instance_valid(src) or not src.is_visible_in_tree():
		dst.visible = false
		return false
	if src is Sprite2D:
		var s: Sprite2D = src
		var d: Sprite2D = dst
		d.frame = 0
		d.texture = s.texture
		d.hframes = s.hframes
		d.vframes = s.vframes
		d.frame = s.frame
		d.region_enabled = s.region_enabled
		d.region_rect = s.region_rect
		d.offset = s.offset
		d.centered = s.centered
		d.flip_h = s.flip_h
		d.flip_v = s.flip_v
	elif src is Polygon2D:
		var p: Polygon2D = src
		var d: Polygon2D = dst
		d.polygon = p.polygon
		d.polygons = p.polygons
		d.uv = p.uv
		d.texture = p.texture
		d.texture_offset = p.texture_offset
		d.texture_scale = p.texture_scale
		d.texture_rotation = p.texture_rotation
		d.offset = p.offset
		d.invert_enabled = p.invert_enabled
		d.invert_border = p.invert_border
		# The polygon's own colour rides in the vertex colour: white keeps a flat ghost one tint.
		d.color = Color(1, 1, 1, p.color.a) if flat else p.color
	dst.texture_filter = src.texture_filter
	dst.transform = src.global_transform
	dst.visible = true
	return true


func _collect_sources() -> void:
	_sources.clear()
	if get_parent() != null:
		collect(get_parent(), _sources)


## Every Sprite2D / Polygon2D under node into `into`, skipping Afterimages and occlusion outlines
## (copies, not the body). Shared with Occludable.
static func collect(node: Node, into: Array[Node2D]) -> void:
	for c in node.get_children():
		if c is Afterimage or c is OcclusionOutline:
			continue
		if c is Sprite2D or c is Polygon2D:
			into.append(c as Node2D)
		collect(c, into)


func _make_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader_for(flat, additive)
	return m


## The shared shader for this look: built once per session, so it compiles once.
static func _shader_for(flat: bool, additive: bool) -> Shader:
	var key: int = (1 if flat else 0) | (2 if additive else 0)
	if _shaders.has(key):
		return _shaders[key]
	var code: String = "shader_type canvas_item;\n"
	if additive:
		code += "render_mode blend_add;\n"
	code += "varying vec4 tint;\n"
	code += "void vertex() { tint = COLOR; }\n"
	if flat:
		code += "void fragment() { COLOR = vec4(tint.rgb, texture(TEXTURE, UV).a * tint.a); }\n"
	else:
		code += "void fragment() { COLOR = texture(TEXTURE, UV) * tint; }\n"
	var sh := Shader.new()
	sh.code = code
	_shaders[key] = sh
	return sh
