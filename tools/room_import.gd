class_name RoomImport
extends RefCounted
## Imports the JS scenes (theblackwarp game/src/scenes/*.json) as room scenes in rooms/world/,
## and world.json plus every exit's link as content/world.tres.
##   godot --headless --path . res://tools/import.tscn -- rooms [ids]
##
## A scene's shapes go on DepthLayers by layer and depth (the `rough` ones keep the outline the
## JS baked); decor sprites go on them too; backdrop, entrances, exits, zoom zones and enemies
## become room pieces (a zoom zone's air is the scene's with the zone's on top). NPCs and things (test-npc, test-switch...) come in T5.3.

const SRC: String = "../theblackwarp/game/src/"
const SCENES: String = SRC + "scenes/"
const SPRITES: String = SRC + "content/sprites/"


static func run(only: Array[String] = []) -> void:
	var world: Dictionary = _json(SCENES + "world.json")
	var w: WorldDef = WorldDef.new()
	var links: Array[Dictionary] = []
	var ids: Array[StringName] = []
	for f: String in DirAccess.get_files_at(ProjectSettings.globalize_path("res://") + SCENES):
		if not f.ends_with(".json") or f == "world.json":
			continue
		var s: Dictionary = _json(SCENES + f)
		var id: StringName = StringName(s.id)
		ids.append(id)
		for e: Dictionary in s.get("exits", []):
			links.append({ "room": id, "to": StringName(e.to), "at": StringName(e.get("at", "")) })
		if only.is_empty() or only.has(String(id)):
			var err: Error = RoomTools.save(build(s), WorldDef.scene_path(id))
			print("room ", id, ": ", "ok" if err == OK else error_string(err))
	for id: String in world.order:
		if ids.has(StringName(id)):
			w.order.append(StringName(id))
	for id: StringName in ids:  # rooms the order leaves out go last, by id
		if not w.order.has(id):
			w.order.append(id)
	for id: String in world.positions:
		var p: Dictionary = world.positions[id]
		w.positions[StringName(id)] = Vector2(p.x, p.y)
	w.start = w.order[0]
	w.links = links
	ResourceSaver.save(w, WorldDef.PATH)
	print("world: ", w.order.size(), " rooms, ", links.size(), " exits")


## One room scene from a JS scene.
static func build(s: Dictionary) -> Room:
	var room: Room = RoomTools.new_room(StringName(s.id), Vector2(s.width, s.height), s.get("view", 540.0))
	room.title = s.get("name", "")
	var bg: Color = Color(s.get("bg", "#05040a"))
	var bd: Backdrop = room.get_node("Backdrop")
	bd.color = bg
	if s.has("backdrop"):
		var path: String = "res://img/backdrops/" + String(s.backdrop.image).get_file()
		if ResourceLoader.exists(path):
			bd.texture = load(path)
		else:
			push_warning("%s: no backdrop %s" % [s.id, path])
		bd.scroll = s.backdrop.get("scroll", 0.2)
	room.atmosphere = atmosphere_of(s, {})
	var solid_color: Color = Color(s.get("solidColor", RoomTools.DEFAULT_COLOR.to_html()))
	for sh: Dictionary in s.get("shapes", []):
		var layer: StringName = StringName(sh.get("layer", "play"))
		var z: float = sh.get("z", RoomTools.LAYERS.get(layer, RoomTools.LAYERS[&"play"]).z)
		var col: Color = Color(sh.color) if sh.has("color") else solid_color
		var solid: int = -1 if not sh.has("solid") else (1 if sh.solid else 0)
		var made: Array[RoomShape] = RoomTools.add_shape(room, layer, z, _points(sh.points), col, solid)
		if sh.has("rough"):
			for m: RoomShape in made:
				m.set_meta(&"rough", sh.rough)
				m.set_meta(&"base", _points(sh.base) if sh.has("base") else PackedVector2Array())
	for d: Dictionary in s.get("decor", []):
		_decor(room, d, String(s.id))
	for e: Dictionary in s.get("entrances", []):
		RoomTools.add_entrance(room, StringName(e.id), Vector2(e.x, e.y), int(e.get("face", 1)))
	for e: Dictionary in s.get("exits", []):
		RoomTools.add_exit(room, Rect2(e.x, e.y, e.w, e.h), StringName(e.to), StringName(e.get("at", "")),
			e.get("use", false), e.get("label", ""))
	for z: Dictionary in s.get("zoomZones", []):
		RoomTools.add_zoom_zone(room, Rect2(z.x, z.y, z.w, z.h), z.get("view", 0.0),
			atmosphere_of(s, z) if z.has("atmosphere") else null)
	for e: Dictionary in s.get("enemies", []):
		var path: String = "res://content/enemies/%s.tres" % e.type
		if not ResourceLoader.exists(path):
			print("  %s: %s at (%d, %d) is a thing: comes in T5.3" % [s.id, e.type, e.x, e.y])
			continue
		RoomTools.add_enemy(room, load(path), Vector2(e.x, e.y))
	return room


## A scene's air (engine/atmosphere.js atmosphereOf), with a zone's on top.
static func atmosphere_of(s: Dictionary, zone: Dictionary) -> AtmosphereDef:
	var a: Dictionary = s.get("atmosphere", {}).duplicate()
	a.merge(zone.get("atmosphere", {}), true)
	var out: AtmosphereDef = AtmosphereDef.new()
	out.far = Color(a.get("far", s.get("fog", s.get("bg", "#1a1726"))))
	if a.has("near"):
		out.near = Color(a.near)
	out.darken = a.get("darken", 0.0)
	out.grey = a.get("grey", 0.0)
	if a.has("farCurve"):
		out.far_curve = _curve(a.farCurve)
	if a.has("nearCurve"):
		out.near_curve = _curve(a.nearCurve)
	return out


static func _decor(room: Room, d: Dictionary, scene_id: String) -> void:
	var sp_path: String = SPRITES + String(d.sprite) + ".json"
	if not FileAccess.file_exists(sp_path):
		push_warning("%s: decor names a sprite %s that doesn't exist" % [scene_id, d.sprite])
		return
	var sp: Dictionary = _json(sp_path)
	var tex_path: String = "res://img/sprites/" + String(sp.file)
	if not ResourceLoader.exists(tex_path):
		push_warning("%s: no picture %s" % [scene_id, tex_path])
		return
	var tex: Texture2D = load(tex_path)
	var layer: StringName = StringName(d.get("layer", "play"))
	var z: float = d.get("z", RoomTools.LAYERS.get(layer, RoomTools.LAYERS[&"play"]).z)
	# Drawn at size × scale ÷ drawnAt (decor.js decorCorners).
	var k: float = float(d.get("scale", 1.0)) / float(sp.get("drawnAt", 2.0))
	if sp.has("size"):
		k *= float(sp.size.w) / tex.get_width()
	RoomTools.add_decor(room, layer, z, tex, Vector2(d.x, d.y), k, d.get("flip", false), d.get("rot", 0.0))


static func _curve(pts: Array) -> Curve:
	var c: Curve = Curve.new()
	for p: Array in pts:
		c.add_point(Vector2(p[0], p[1]), 0.0, 0.0, Curve.TANGENT_LINEAR, Curve.TANGENT_LINEAR)
	return c


static func _points(a: Array) -> PackedVector2Array:
	var out: PackedVector2Array = []
	for p: Array in a:
		out.append(Vector2(p[0], p[1]))
	return out


static func _json(rel: String) -> Dictionary:
	var path: String = ProjectSettings.globalize_path("res://") + rel
	return JSON.parse_string(FileAccess.get_file_as_string(path))
