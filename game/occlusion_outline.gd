class_name OcclusionOutline
extends CanvasGroup
## A character's outline over the art covering it (plans/complete/occlusion.md OC2): live copies of its
## drawings in one CanvasGroup, drawn above every front layer; fx/occlude_outline.gdshader traces
## the group's silhouette and keeps it only over the covering occluders. Made by the Occlusion
## manager the first time its character is covered, kept (hidden) after.

## The one shader every outline uses (compiled once).
const SHADER: Shader = preload("res://fx/occlude_outline.gdshader")
## Over every front layer (absolute z).
const Z: int = RenderingServer.CANVAS_ITEM_Z_MAX - 10

var mat: ShaderMaterial


func _init() -> void:
	top_level = true
	z_as_relative = false
	z_index = Z
	fit_margin = 8.0
	clear_margin = 8.0
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mat = ShaderMaterial.new()
	mat.shader = SHADER
	material = mat
	visible = false


## Copies its character's drawings as they are now (transforms, frames, flips, polygons, which
## are shown).
func sync(sources: Array[Node2D]) -> void:
	global_transform = Transform2D.IDENTITY
	for j: int in sources.size():
		Afterimage.copy_drawing(sources[j], Afterimage.slot(self, j, sources[j], false), true)
	for j: int in range(sources.size(), get_child_count()):
		(get_child(j) as CanvasItem).visible = false
