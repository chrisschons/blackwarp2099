extends RefCounted
## Where every part of a rig is, at rest and partway through and after blending into each pose
## (with motion, aims and chains running), for the typed-rig-data check (WS5). Steps the rig by
## hand, so no frames may pass while it runs.

const RIGS: Array[String] = ["player_beast", "player_rider", "test_bossman", "chain_test", "test_npc",
	"test_hazard", "test_switch", "crawler"]


static func take(parent: Node, id: String, pose_names: Array) -> Dictionary:
	var rig: Rig = (load("res://rigs/%s.tscn" % id) as PackedScene).instantiate()
	rig.position = Vector2(100, 100)
	rig.has_target = true
	rig.target = Vector2(300, 40)
	rig.heading = Vector2(120, -30)
	parent.add_child(rig)  # _ready: the rest pose, snapped
	var out: Dictionary = { "rest": _record(rig) }
	for i: int in 10:  # half a second of motion, aims and chains
		rig._step(0.05, false)
	out["run"] = _record(rig)
	for name: Variant in pose_names:
		rig.set_pose(StringName(name), 0.2)
		for i: int in 3:
			rig._step(0.05, false)
		out[str(name) + "@mid"] = _record(rig)
		for i: int in 4:
			rig._step(0.05, false)
		out[str(name) + "@end"] = _record(rig)
	rig.free()
	return out


static func _record(rig: Rig) -> Dictionary:
	var parts: Dictionary = {}
	for p: RigPart in rig._parts:
		parts[String(p.part_id)] = [p.wx, p.wy, p.wrot, p.wscale, p.wsx, p.visible]
	var chains: Dictionary = {}
	for c: RigChain in rig._chains:
		var pts: Array = []
		for q: Vector2 in c.pts:
			pts.append([q.x, q.y])
		chains[String(c.chain_id)] = pts
	var sockets: Dictionary = {}
	for s: RigSocket in rig._sockets:
		sockets[String(s.socket_id)] = [s.global_position.x, s.global_position.y, s.global_rotation]
	return { "parts": parts, "chains": chains, "sockets": sockets }
