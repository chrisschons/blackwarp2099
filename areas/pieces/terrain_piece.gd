@tool
class_name TerrainPiece
extends StaticBody2D
## A terrain object (a rock, a ruin, a bone) as one scene: an optional `Back` sprite drawn behind
## the player, a solid `Base` you bump into, an optional `Front` sprite drawn over the player
## (and over shots, fx and enemies), and the collision. Place, move and duplicate it as one thing.
##
## How to make one: right-click `areas/pieces/terrain_piece.tscn` > New Inherited Scene, save it
## in `areas/terrain/`, drop art into the parts you need (delete or leave empty the others), shape
## the `CollisionPolygon2D` round the base, then set `base_over` and `occlude` if needed.
##
## Draw order is relative z inside the piece, so it works on whichever layer it sits in. Keep
## solid pieces on a depth-0 layer: scaled layers move the drawing but not the body.

enum Occlude { NONE, OUTLINE, HALFTONE, BOTH, FADE }

## z offsets relative to the piece's layer. On the play layer (z -60): Back -70 (over the play
## layer's other shapes, under the -100 layer at -199), Base -60 (behind the player at 0),
## Front +60 (over the player, shots, fx and enemies at -1..+1, under the first front layer at 200).
const BACK: int = -10
const BASE: int = 0
const FRONT: int = 120

const PARTS: Array[StringName] = [&"Back", &"Base", &"Front"]

## Draw `Base` over the player instead of behind (for art whose painted edges hang past its
## collision, such as overhangs).
@export var base_over: bool = false:
	set(v):
		base_over = v
		if is_node_ready():
			_apply()

## How the parts that hide the player (`Front`, and `Base` when `base_over`) show the player
## behind them. Stored only; a later occlusion plan reads it. Leave `NONE` for see-through art
## (vines, lattices); `FADE` is for things that hide on entry.
@export var occlude: Occlude = Occlude.NONE
## Radius of the halftone cut-out, in screen pixels (used by `HALFTONE` and `BOTH`).
@export var occlude_radius: float = 120.0


## The z offset for a part (`&"Back"`, `&"Base"` or `&"Front"`); 0 for anything else.
static func z_for(part: StringName, over: bool) -> int:
	match part:
		&"Back":
			return BACK
		&"Base":
			return FRONT if over else BASE
		&"Front":
			return FRONT
	return 0


func _ready() -> void:
	_apply()


func _apply() -> void:
	for p: StringName in PARTS:
		var n: CanvasItem = get_node_or_null(NodePath(p)) as CanvasItem
		if n != null:
			n.z_as_relative = true
			n.z_index = z_for(p, base_over)
	update_configuration_warnings()


## The depth of the layer this piece sits in, or NAN when it isn't under one.
func layer_depth() -> float:
	var n: Node = get_parent()
	while n != null:
		if n is DepthLayer:
			return (n as DepthLayer).depth
		n = n.get_parent()
	return NAN


func _has_collision() -> bool:
	for c: Node in get_children():
		if c is CollisionPolygon2D and not (c as CollisionPolygon2D).polygon.is_empty():
			return true
		if c is CollisionShape2D and (c as CollisionShape2D).shape != null:
			return true
	return false


func _get_configuration_warnings() -> PackedStringArray:
	var w: PackedStringArray = []
	if get_node_or_null(^"Base") == null and get_node_or_null(^"Front") == null:
		w.append("No Base and no Front: there's nothing to see. Add a Base sprite (or a Front).")
	var d: float = layer_depth()
	if not is_nan(d) and d != 0.0 and _has_collision():
		w.append("Collision on a layer at depth %d: scaled layers move the drawing but not the body. Keep solid pieces on a depth-0 layer, or remove the collision." % int(d))
	return w
