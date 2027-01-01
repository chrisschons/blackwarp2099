@tool
class_name SceneryEdge
extends Node2D
## Grows scenery bits along the edge of terrain: a kit's ferns, rocks, icicles… on its floors, walls and
## ceilings, wherever each bit may grow.
##
## **To use it:** add this node as a child of the terrain (an AreaShape or any Polygon2D, a TerrainPiece's
## CollisionPolygon2D, a Path2D or a Line2D) and pick a `kit`. Reshape the terrain and press **Regrow**;
## **Reroll** tries another arrangement. The same seed always gives the same one. Each bit's spacing, size
## and spots are on the bit itself (content/scenery/<kit>/). **Turn into loose bits** makes ordinary nodes
## of them, to move, delete and turn by hand (this node then stops growing).
##
## The bits aren't saved in the scene; they grow again when it opens.

@export var kit: SceneryKit:
	set(v):
		kit = v
		_later()
## Only these of the kit's bits (file names, like `fern`). Empty: all of them.
@export var only: Array[StringName] = []:
	set(v):
		only = v
		_later()
## More bits, from other kits.
@export var also: Array[SceneryBitDef] = []:
	set(v):
		also = v
		_later()
@export var seed: int = 1:
	set(v):
		seed = v
		_later()
## × how many.
@export_range(0, 4, 0.05) var density: float = 1.0:
	set(v):
		density = v
		_later()
## × how big.
@export_range(0.1, 6, 0.05) var bit_scale: float = 1.0:
	set(v):
		bit_scale = v
		_later()
## The kit's lip along the floors.
@export var crust: bool = true:
	set(v):
		crust = v
		_later()
@export_tool_button("Reroll", "RandomNumberGenerator") var reroll_button: Callable = func() -> void: seed = randi() % 100000
@export_tool_button("Regrow", "Reload") var regrow_button: Callable = func() -> void:
	SceneryBitDef.forget_art()
	grow()
@export_tool_button("Turn into loose bits", "Unlinked") var loosen_button: Callable = loosen

var bits: Array[SceneryBit] = []
var _swaying: Array[SceneryBit] = []
var _crust: Node2D
var _queued: bool = false
var _box: Rect2  ## round all its bits (its own space)
var _far: bool = false


func _ready() -> void:
	grow()
	if Engine.is_editor_hint():
		set_process(false)
		_watch_files()
		return
	set_process(not _swaying.is_empty())
	if Combat.current != null and not _far:
		Combat.current.blasted.connect(_on_blast)


## In the editor: new or changed pictures show without reopening the scene.
func _watch_files() -> void:
	var ei: Object = Engine.get_singleton(&"EditorInterface") if Engine.has_singleton(&"EditorInterface") else null
	if ei == null:
		return
	var files: Object = ei.call(&"get_resource_filesystem")
	files.connect(&"resources_reimported", func(paths: PackedStringArray) -> void:
		for p: String in paths:
			if p.begins_with(SceneryBitDef.ART):
				SceneryBitDef.forget_art()
				_later()
				return)


func _later() -> void:
	if _queued or not is_node_ready():
		return
	_queued = true
	(func() -> void:
		_queued = false
		if is_inside_tree():
			grow()).call_deferred()


## The bits it grows.
func defs() -> Array[SceneryBitDef]:
	var out: Array[SceneryBitDef] = []
	if kit != null:
		for b: SceneryBitDef in kit.bits:
			if b != null and (only.is_empty() or StringName(b.resource_path.get_file().get_basename()) in only):
				out.append(b)
	out.append_array(also)
	return out


## The line it grows on, in its own space, and whether that's a closed outline: [line, closed].
func line() -> Array:
	var p: Node = get_parent()
	var pts: PackedVector2Array = []
	var closed: bool = true
	if p is Polygon2D:
		pts = (p as Polygon2D).polygon
	elif p is CollisionPolygon2D:
		pts = (p as CollisionPolygon2D).polygon
	elif p is Path2D and (p as Path2D).curve != null:
		pts = (p as Path2D).curve.get_baked_points()
		closed = false
	elif p is Line2D:
		pts = (p as Line2D).points
		closed = false
	return [transform.affine_inverse() * pts, closed]


func grow() -> void:
	for b: SceneryBit in bits:
		if is_instance_valid(b):
			b.queue_free()
	bits.clear()
	_swaying.clear()
	if _crust != null:
		_crust.queue_free()
		_crust = null
	var l: Array = line()
	var pts: PackedVector2Array = l[0]
	if pts.size() < 2:
		return
	var layer: float = _layer_depth()
	_far = layer != 0.0
	var free: Callable = _open_test()
	if crust and kit != null and kit.crust > 0.0:
		_make_crust(pts, l[1], free)
	_box = InkPen.bounds(pts)
	for g: Dictionary in SceneryPlan.grow(pts, l[1], defs(), seed, density / bit_scale, free, kit.sizes if kit != null else {}):
		var b: SceneryBit = SceneryBit.new()
		var d: SceneryBitDef = g.def
		var k: float = float(g.size) * bit_scale
		b.def = d
		b.version = g.version
		b.mirrored = g.flip
		b.row = g.row
		b.far = _far
		b.scale = Vector2(k, k)
		b.rotation = g.angle
		b.position = (g.at as Vector2) - (g.normal as Vector2) * d.size.y * k * d.sink
		add_child(b)  # (no owner: not saved, and not in the scene tree dock)
		bits.append(b)
		_box = _box.merge(b.transform * b.box())
		if d.sway > 0.0:
			_swaying.append(b)
	if not Engine.is_editor_hint():
		set_process(not _swaying.is_empty())
	var a: Area = Area.current(self)
	if a != null and Engine.is_editor_hint():
		a.queue_air()


## Whether a point is open air: inside the area, and not in the other solid shapes of its layer.
func _open_test() -> Callable:
	var a: Area = Area.current(self)
	var others: Array[PackedVector2Array] = []
	var p: Node = get_parent()
	if p is AreaShape and p.get_parent() != null:
		var from: Transform2D = (transform.affine_inverse() * (p as Node2D).transform.affine_inverse())
		for s: Node in p.get_parent().get_children():
			if s is AreaShape and s != p and (s as AreaShape).solid:
				others.append((from * (s as AreaShape).transform) * (s as AreaShape).polygon)
	var box: Rect2 = Rect2()
	if a != null and not _far and a.is_ancestor_of(self):
		box = Rect2(Vector2.ZERO, a.size)
	var to_area: Transform2D = a.global_transform.affine_inverse() * global_transform if box.has_area() else Transform2D()
	return func(q: Vector2) -> bool:
		if box.has_area() and not box.has_point(to_area * q):
			return false
		for o: PackedVector2Array in others:
			if Geometry2D.is_point_in_polygon(q, o):
				return false
		return true


func _layer_depth() -> float:
	var n: Node = get_parent()
	while n != null:
		if n is DepthLayer:
			return (n as DepthLayer).depth
		n = n.get_parent()
	return 0.0


## The lip along the floors: a band of the kit's crust colour with a ragged lower edge.
func _make_crust(pts: PackedVector2Array, closed: bool, free: Callable) -> void:
	var pen: InkPen = InkPen.new()
	pen.rng.seed = hash([seed, "crust"])
	pen.line_w = 4.0
	for run: PackedVector2Array in SceneryPlan.floors(pts, closed, free):
		var thick: float = kit.crust * bit_scale
		var o: PackedVector2Array = []
		for p: Vector2 in run:
			o.append(p + Vector2(0, -thick * 0.25 * pen.rng.randf_range(0.6, 1.3)))
		for i: int in range(run.size() - 1, -1, -1):
			var end: float = minf(1.0, minf(i, run.size() - 1 - i) / 3.0)
			o.append(run[i] + Vector2(0, thick * (0.15 + end * (0.95 if i % 3 == 0 else 0.45) * pen.rng.randf_range(0.7, 1.2))))
		o = SceneryShapes.smooth(o)
		pen.fill(o, kit.crust_color)
		pen.line(o, InkPen.INK, pen.line_w, -1.0, true)
	if pen.is_empty():
		return
	var m: ArrayMesh = pen.mesh()
	_crust = Node2D.new()
	_crust.draw.connect(func() -> void: _crust.draw_mesh(m, null))
	add_child(_crust)


func _process(delta: float) -> void:
	var a: Area = Area.current(self)
	if a == null or Combat.current == null or Combat.frozen() or not in_view(a):
		return
	var w: Dictionary = a.wind()
	var t: float = Area.wind_clock()
	var p: Player = Combat.current.player
	var blow: float = Area.wind_from(w, global_transform * _box.get_center(), t).x if not w.is_empty() else 0.0
	for b: SceneryBit in _swaying:
		b.step(delta, blow, t, p.global_position, p.velocity)


## Whether it's in a layer behind or in front of the one you fly in.
func is_far() -> bool:
	return _far


func in_view(a: Area) -> bool:
	return (global_transform * _box).intersects(a.view_rect().grow(120.0))


func _on_blast(p: Vector2, radius: float) -> void:
	for b: SceneryBit in _swaying:
		b.whip(p, radius)


## Makes ordinary saved nodes of the bits, next to this one, and stops growing (editor, undoable by
## putting `density` back and deleting them).
func loosen() -> void:
	var home: Node = Node2D.new()
	home.name = String(name) + " bits"
	add_sibling(home, true)
	(home as Node2D).transform = transform
	home.owner = owner
	for b: SceneryBit in bits:
		var c: SceneryBit = SceneryBit.new()
		c.def = b.def
		c.version = b.version
		c.mirrored = b.mirrored
		c.row = b.row
		c.transform = b.transform
		c.name = b.def.resource_path.get_file().get_basename()
		home.add_child(c, true)
		c.owner = owner
	density = 0.0


func _get_configuration_warnings() -> PackedStringArray:
	var p: Node = get_parent()
	if p is Polygon2D or p is CollisionPolygon2D or p is Path2D or p is Line2D:
		return []
	return ["Make it a child of the terrain it grows on: an AreaShape (or any Polygon2D), a CollisionPolygon2D, a Path2D or a Line2D."]
