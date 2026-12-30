@tool
class_name SceneryKit
extends Resource
## A set of scenery bits that go together (a biome): content/scenery/<id>.tres, its bits in the folder of
## the same name. A SceneryEdge grows a kit along terrain. A bit can be in more than one kit.

@export var name: String = ""
@export_multiline var note: String = ""
@export var bits: Array[SceneryBitDef] = []
## The lip along the top of the terrain (snow, moss, sand): how thick, and its colours. 0: none.
@export_range(0, 80, 1, "suffix:px") var crust: float = 0.0
@export var crust_color: Color = Color("#2fae66")


func bit(id: StringName) -> SceneryBitDef:
	for b: SceneryBitDef in bits:
		if b != null and b.resource_path.get_file().get_basename() == String(id):
			return b
	return null
