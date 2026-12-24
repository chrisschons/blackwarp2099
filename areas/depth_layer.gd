@tool
class_name DepthLayer
extends Node2D
## A depth layer of an area: its shapes and decor sit at the depth its **name** starts with. The
## play layer is 0, layers behind are negative (`-1000`, `-300 hills`), layers in front positive
## (`200 rocks`, `600`). Rename it in the scene tree to move it. A name without a number first
## gets a warning and counts as 0.
##
## While playing, the Area scales it about the camera each frame (port of engine/layers.js):
## things behind shrink and lag, things in front grow and lead. Its tint comes from the area's
## atmosphere. In the editor it shows at its true size.

## Depth per unit of the old JS z: depth -1000 parallaxes like the old z 20 (z = -depth / 50).
const DEPTH_PER_Z: float = 50.0
const VIEW_PER_Z: float = 2.7
const NAME_WARNING: String = "Name it by its depth: a number first, like -300, -300 hills or 200 rocks. Without one it counts as 0 (the play layer)."

## Solid layers keep their true depth (what you see lines up with what you bump into); decor
## layers' depth is multiplied by Tune.parallax.
@export var true_depth: bool = false

## The depth, from the name.
var depth: float:
	get:
		return depth_from_name(String(name))


## The depth a name starts with (`-300 hills` → -300), 0 when it doesn't start with a number.
static func depth_from_name(n: String) -> float:
	var m: RegExMatch = _number().search(n)
	return float(m.get_string(1)) if m != null else 0.0


## Whether a name starts with a depth.
static func has_depth_name(n: String) -> bool:
	return _number().search(n) != null


static var _re: RegEx
static func _number() -> RegEx:
	if _re == null:
		_re = RegEx.create_from_string("^\\s*([+-]?\\d+)(?:\\s|$)")
	return _re


## The old JS z for a depth (positive behind): -1000 → 20, -100 → 2, 600 → -12.
static func z_of(d: float) -> float:
	return -d / DEPTH_PER_Z


## The scale for JS depth z with the camera at distance D (layers.js depthScale).
static func depth_scale(z: float, d: float) -> float:
	return d / maxf(d + z, 1.0)


## This layer's scale now.
func scale_for(view: float) -> float:
	var z: float = z_of(depth)
	var parallax: float = Tune.DEFAULT_PARALLAX if Engine.is_editor_hint() else Tune.parallax
	return depth_scale(z if true_depth else z * parallax, view / VIEW_PER_Z)


## Places the layer for a camera centred on `center` showing `view` world units high.
func place(center: Vector2, view: float) -> float:
	var k: float = scale_for(view)
	scale = Vector2(k, k)
	position = center * (1.0 - k)
	return k


func _enter_tree() -> void:
	if Engine.is_editor_hint() and not renamed.is_connected(_on_renamed):
		renamed.connect(_on_renamed)
		child_entered_tree.connect(func(_n: Node) -> void: _retint())


func _on_renamed() -> void:
	update_configuration_warnings()
	_retint()


## In the editor: the area re-tints its layers (a new depth, or a new child to tint).
func _retint() -> void:
	var a: Area = Area.current(self)
	if a != null:
		a.queue_air()


func _get_configuration_warnings() -> PackedStringArray:
	return PackedStringArray() if has_depth_name(String(name)) else PackedStringArray([NAME_WARNING])
