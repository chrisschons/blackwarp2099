@tool
class_name RigSet
extends Resource
## A swappable set: parts marked "<name>:<option>" show only while that option is picked.
## Rig.set_option(name, option).

@export var name: StringName = &""
@export var options: Array[StringName] = []
@export var default: StringName = &""


static func from_dict(n: String, d: Dictionary) -> RigSet:
	var s: RigSet = RigSet.new()
	s.name = StringName(n)
	for o: Variant in d.get("options", []):
		s.options.append(StringName(o))
	s.default = StringName(d.get("default", ""))
	return s
