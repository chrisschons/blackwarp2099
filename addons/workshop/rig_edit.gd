@tool
class_name RigEdit
extends RefCounted
## The rig workspace's maths and rules, kept apart so the tests can check them: turning a point
## dragged on the canvas into a part's own numbers (the inverse of Rig._step's placing), the
## Layers panel's order, new ids, and a new rig's scene.


## A world point in a parent's frame (pw, prot, psx = ±1 flip, ps = scale): what `rest` means.
static func to_parent_local(world: Vector2, pw: Vector2, prot: float, psx: float, ps: float) -> Vector2:
	var d: Vector2 = (world - pw).rotated(-prot) / maxf(ps, 0.0001)
	return Vector2(d.x * psx, d.y)


## The other way, exactly as Rig._step places a part: tx = px + (cos·psx·lx − sin·ly)·ps, ...
static func from_parent_local(local: Vector2, pw: Vector2, prot: float, psx: float, ps: float) -> Vector2:
	var co: float = cos(prot)
	var si: float = sin(prot)
	return pw + Vector2(co * psx * local.x - si * local.y, si * psx * local.x + co * local.y) * ps


## A world angle as a part's own turn under its parent (grot = prot + psx·lrot).
static func local_rot(world_angle: float, prot: float, psx: float) -> float:
	return wrapf((world_angle - prot) * psx, -PI, PI)


## `base` if it's free, else base2, base3, ...
static func unique_id(taken: Array, base: String) -> StringName:
	if not taken.has(StringName(base)) and not taken.has(base):
		return StringName(base)
	var i: int = 2
	while taken.has(StringName("%s%d" % [base, i])) or taken.has("%s%d" % [base, i]):
		i += 1
	return StringName("%s%d" % [base, i])


## The Layers panel's rows: parts as [{ id, parent }] → [{ id, depth }], each parent before its
## children, siblings in the given order. A missing parent counts as none; loops are broken.
static func layer_rows(parts: Array) -> Array[Dictionary]:
	var ids: Array = parts.map(func(p: Dictionary) -> StringName: return StringName(p.id))
	var out: Array[Dictionary] = []
	var seen: Dictionary = {}
	var add: Callable = func(self_ref: Callable, id: StringName, depth: int) -> void:
		if seen.has(id):
			return
		seen[id] = true
		out.append({ "id": id, "depth": depth })
		for p: Dictionary in parts:
			if StringName(p.parent) == id:
				self_ref.call(self_ref, StringName(p.id), depth + 1)
	for p: Dictionary in parts:
		if StringName(p.parent) == &"" or not ids.has(StringName(p.parent)):
			add.call(add, StringName(p.id), 0)
	for p: Dictionary in parts:  # in a loop: shown at the top
		add.call(add, StringName(p.id), 0)
	return out


## Is `child` somewhere under `ancestor` (so making it the ancestor's parent would loop)?
static func is_under(parts: Array, child: StringName, ancestor: StringName) -> bool:
	var by: Dictionary = {}
	for p: Dictionary in parts:
		by[StringName(p.id)] = StringName(p.parent)
	var at: StringName = child
	for i: int in parts.size() + 1:
		if at == ancestor:
			return true
		if not by.has(at) or by[at] == &"":
			return false
		at = by[at]
	return true


const RIGS_DIR: String = "res://rigs"


## A file name for a new rig ("" if the name won't do).
static func new_rig_path(name: String) -> String:
	var id: String = name.strip_edges().to_snake_case()
	if id == "" or not id.is_valid_identifier():
		return ""
	return RIGS_DIR.path_join(id + ".tscn")


## A new rig's scene: a Rig with one part, a body, in the rig's colour.
static func new_rig_text(name: String) -> String:
	var node: String = name.strip_edges().to_snake_case().to_pascal_case()
	return """[gd_scene format=3]

[ext_resource type="Script" path="res://game/rig.gd" id="rig"]
[ext_resource type="Script" path="res://game/rig_part.gd" id="part"]

[node name="%s" type="Node2D"]
script = ExtResource("rig")

[node name="Body" type="Node2D" parent="."]
script = ExtResource("part")
part_id = &"body"

[node name="Art" type="Polygon2D" parent="Body"]
color = Color(0.9254902, 0.89411765, 0.8156863, 1)
polygon = PackedVector2Array(-12, -16, 12, -16, 12, 16, -12, 16)
""" % node
