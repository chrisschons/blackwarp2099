class_name RigImport
extends RefCounted
## Builds rig scenes (rigs/<id>.tscn, a Rig with RigPart / RigSocket / RigChain children) from
## ../theblackwarp's rigs/*.json, reading the sprite files for each sprite's texture, pivot and
## `drawnAt`. Run with tools/import.tscn -- rigs. (Path chains, IK, hitboxes, detaching parts and
## rough outlines are left for later.)

const SRC: String = "../theblackwarp/game/src/content"
const RIGS: Array[String] = ["player-beast", "player-rider", "test-bossman", "chain-test", "test-npc",
	"test-hazard", "test-switch", "crawler"]
const INK: Color = Color("#0b0a12")


static func run(ids: Array[String] = RIGS) -> void:
	for id: String in ids:
		var j: Dictionary = _read("rigs/%s.json" % id)
		var root: Rig = _build(j)
		var scene: PackedScene = PackedScene.new()
		scene.pack(root)
		var path: String = "res://rigs/%s.tscn" % id.replace("-", "_")
		var err: Error = ResourceSaver.save(scene, path)
		if err != OK:
			push_error("RigImport: can't save %s (%s)" % [path, error_string(err)])
		root.free()
	print("RigImport: done ", ids)


## The rig's sets, motions, aims and poses as typed resources (WS5), from the JS / old Dictionary
## form. (The converter for the old scenes uses this too.)
static func _fill_data(rig: Rig, sets: Dictionary, motions: Array, constraints: Array, poses: Dictionary) -> void:
	var ss: Array[RigSet] = []
	var names: Array = sets.keys()
	names.sort()
	for n: Variant in names:
		ss.append(RigSet.from_dict(str(n), sets[n]))
	rig.sets = ss
	var ms: Array[RigMotion] = []
	for m: Dictionary in motions:
		ms.append(RigMotion.from_dict(m))
	rig.motions = ms
	var aims: Array[RigAim] = []
	for c: Dictionary in constraints:
		if c.get("type", "aim") == "aim":
			aims.append(RigAim.from_dict(c))
	rig.aims = aims
	var ps: Array[RigPose] = []
	var pn: Array = poses.keys()
	pn.sort()
	for n: Variant in pn:
		ps.append(RigPose.from_dict(str(n), poses[n]))
	rig.poses = ps


static func _build(j: Dictionary) -> Rig:
	var rig: Rig = Rig.new()
	rig.name = String(j.id).to_pascal_case()
	rig.rig_color = Color(j.get("color", "#ece4d0"))
	_fill_data(rig, j.get("sets", {}), j.get("motion", []), j.get("constraints", []), j.get("poses", {}))
	var inside: bool = j.get("outline", {}).get("inside", true)
	for d: Dictionary in j.get("parts", []):
		var p: RigPart = RigPart.new()
		p.name = String(d.id).to_pascal_case()
		p.part_id = StringName(d.id)
		p.parent_id = StringName(d.get("parent", ""))
		var rest: Dictionary = d.get("rest", {})
		p.rest = Vector2(rest.get("x", 0.0), rest.get("y", 0.0))
		p.rest_rot = rest.get("rot", 0.0)
		p.rest_scale = rest.get("scale", 1.0)
		p.set_option = d.get("set", "")
		p.z_index = int(d.get("order", 0))
		p.blinks = d.get("blinks", false)
		var f: Dictionary = d.get("follow", {})
		p.follow_pos = f.get("pos", 0.0)
		p.follow_rot = f.get("rot", 0.0)
		p.damping = f.get("damping", 0.7)
		p.leash = f.get("leash", -1.0)
		if d.has("limits"):
			p.has_limits = true
			p.limits = Vector2(d.limits[0], d.limits[1])
		var color: Color = rig.rig_color
		if d.has("color"):
			p.own_color = true
			color = Color(d.color)
		var outline: float = d.get("outline", 2.0) if inside else 0.0
		var pivot: Vector2 = Vector2(d.pivot[0], d.pivot[1]) if d.has("pivot") else Vector2.ZERO
		_art(p, d.get("art", {}), color, outline, pivot, d.has("pivot"))
		if d.has("opacity"):
			for n: Node in p.get_children():
				(n as CanvasItem).modulate.a = d.opacity
		rig.add_child(p)
	for c: Dictionary in j.get("chains", []):
		if c.get("mode") != "verlet":
			continue  # (path chains, the crawler's body: left for later)
		var ch: RigChain = RigChain.new()
		ch.name = String(c.id).to_pascal_case()
		ch.chain_id = StringName(c.id)
		ch.from_part = StringName(c.from.get("part", ""))
		ch.from_at = Vector2(c.from.at[0], c.from.at[1]) if c.from.has("at") else Vector2.ZERO
		if c.has("to"):
			ch.to_part = StringName(c.to.get("part", ""))
			ch.to_at = Vector2(c.to.at[0], c.to.at[1]) if c.to.has("at") else Vector2.ZERO
		ch.segments = int(c.get("segments", 10))
		ch.length = c.get("length", 100.0)
		ch.stiffness = c.get("stiffness", 0.8)
		ch.damping = c.get("damping", 0.02)
		ch.gravity = c.get("gravity", 1.0)
		ch.wind = c.get("wind", 0.0)
		ch.collide_ground = c.get("collide") == "ground"
		ch.z_index = int(c.get("order", 0))
		ch.width = c.get("width", 4.0)
		ch.default_color = Color(c.get("color", "#5a5270"))
		ch.joint_mode = Line2D.LINE_JOINT_ROUND
		ch.begin_cap_mode = Line2D.LINE_CAP_ROUND
		ch.end_cap_mode = Line2D.LINE_CAP_ROUND
		rig.add_child(ch)
	for s: Dictionary in j.get("sockets", []):
		var k: RigSocket = RigSocket.new()
		k.name = "Socket" + String(s.id).to_pascal_case()
		k.socket_id = StringName(s.id)
		k.part_id = StringName(s.get("part", ""))
		k.at = Vector2(s.at[0], s.at[1]) if s.has("at") else Vector2.ZERO
		k.rot = s.get("rot", 0.0)
		k.chain_id = StringName(s.get("chain", ""))
		k.along = s.get("along", 1.0)
		if s.has("effect"):
			k.effect = load("res://content/effects/%s.tres" % s.effect)
		rig.add_child(k)
	for n: Node in rig.get_children():
		_own(n, rig)
	return rig


static func _own(n: Node, root: Node) -> void:
	n.owner = root
	for c: Node in n.get_children():
		_own(c, root)


## A part's art as nodes, centred on (0, 0) less its pivot (rig.js drawArt).
static func _art(p: RigPart, art: Dictionary, color: Color, outline: float, pivot: Vector2, own_pivot: bool) -> void:
	var o: Vector2 = -pivot
	match art.get("shape", ""):
		"sprite":
			var sd: Dictionary = _read("sprites/%s.json" % art.id)
			if sd.is_empty():
				return
			var k: float = art.get("scale", 1.0) / sd.get("drawnAt", 2.0)
			var size: Vector2 = Vector2(sd.size.w, sd.size.h)
			var file_pivot: Vector2 = Vector2(sd.pivot[0], sd.pivot[1]) if sd.has("pivot") else size / 2.0
			var spr: Sprite2D = Sprite2D.new()
			spr.name = "Art"
			spr.texture = load("res://img/sprites/%s" % sd.file)
			spr.centered = false
			spr.scale = Vector2(k, k)
			spr.offset = (-pivot / k - size / 2.0) if own_pivot else -file_pivot
			p.add_child(spr)
			return
		"line":
			var line: Line2D = Line2D.new()
			line.name = "Art"
			line.points = PackedVector2Array([o, o + Vector2(art.to[0], art.to[1])])
			line.width = art.get("width", 1.5)
			line.default_color = color
			p.add_child(line)
			return
	var pts: PackedVector2Array = []
	match art.get("shape", ""):
		"circle":
			for i: int in 24:
				pts.append(o + Vector2.from_angle(TAU * i / 24.0) * art.r)
		"ellipse":
			for i: int in 28:
				var a: float = TAU * i / 28.0
				pts.append(o + Vector2(cos(a) * art.w / 2.0, sin(a) * art.h / 2.0))
		"dome":
			for i: int in 15:
				var a: float = PI + PI * i / 14.0
				pts.append(o + Vector2(cos(a) * art.w / 2.0, sin(a) * art.h))
		"box":
			var hw: float = art.w / 2.0
			var hh: float = art.h / 2.0
			pts = [o + Vector2(-hw, -hh), o + Vector2(hw, -hh), o + Vector2(hw, hh), o + Vector2(-hw, hh)]
		"poly":
			for q: Array in art.points:
				pts.append(o + Vector2(q[0], q[1]))
		_:
			return
	var poly: Polygon2D = Polygon2D.new()
	poly.name = "Art"
	poly.polygon = pts
	poly.color = color
	p.add_child(poly)
	if outline > 0.0:
		var line: Line2D = Line2D.new()
		line.name = "Outline"
		line.points = pts
		line.closed = true
		line.width = outline
		line.default_color = INK
		line.joint_mode = Line2D.LINE_JOINT_ROUND
		p.add_child(line)


static func _read(rel: String) -> Dictionary:
	var path: String = ProjectSettings.globalize_path("res://").path_join(SRC).path_join(rel).simplify_path()
	var text: String = FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("RigImport: can't read %s" % path)
		return {}
	return JSON.parse_string(text)
