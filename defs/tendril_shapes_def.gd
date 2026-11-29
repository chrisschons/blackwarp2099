@tool
class_name TendrilShapesDef
extends Resource
## The planet core tendrils' cross-sections (plans/planet-core.md PC7): Chris's shapes as
## radius-by-angle profiles (CoreShapes.SAMPLES samples, mean radius 1, long axis along angle 0),
## baked from the Illustrator SVGs by Rebake (tools/core_shapes.gd). `calm` go behind the play layer,
## `varied` past it; CoreTendrils morphs between them along a tendril.

## The SVGs (one closed path per shape).
@export_file("*.svg") var calm_svg: String = "res://img/svg/shapes-calm.svg"
@export_file("*.svg") var varied_svg: String = "res://img/svg/shapes-varied.svg"
## The circular blur each set gets once baked (samples; 0: none).
@export_range(0, 8) var calm_blur: int = 2
@export_range(0, 8) var varied_blur: int = 1
@export_tool_button("Rebake", "Reload") var rebake_button: Callable = rebake

@export_group("Baked")
@export var calm: Array[PackedFloat32Array] = []
@export var varied: Array[PackedFloat32Array] = []


## Bakes `calm` and `varied` from the SVGs again.
func rebake() -> void:
	calm = CoreShapes.bake_file(calm_svg, calm_blur)
	varied = CoreShapes.bake_file(varied_svg, varied_blur)
	emit_changed()
