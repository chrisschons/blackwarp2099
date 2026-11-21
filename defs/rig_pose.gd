@tool
class_name RigPose
extends Resource
## A rig pose: some parts moved, turned or scaled from rest; the rig blends into it over `time`.
## Rig.set_pose(name).

@export var name: StringName = &""
@export_range(0, 5, 0.01, "suffix:s") var time: float = 0.15
@export var parts: Array[RigPartPose] = []
## A draw order for the pose (from the JS; not used yet).
@export var order: Array[StringName] = []


func of(part: StringName) -> RigPartPose:
	for p: RigPartPose in parts:
		if p.part == part:
			return p
	return null


## From the JS / old Dictionary form: { parts: { id: { x, y, rot, scale } }, time, order }.
static func from_dict(n: String, d: Dictionary) -> RigPose:
	var p: RigPose = RigPose.new()
	p.name = StringName(n)
	p.time = float(d.get("time", 0.15))
	var ps: Dictionary = d.get("parts", {})
	var keys: Array = ps.keys()
	keys.sort()
	for id: Variant in keys:
		p.parts.append(RigPartPose.from_dict(str(id), ps[id]))
	for id: Variant in d.get("order", []):
		p.order.append(StringName(id))
	return p
