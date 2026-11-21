extends Node
## One-off (WS5): converts the rig scenes' old Dictionary sets / motions / aims / poses into the
## typed RigSet / RigMotion / RigAim / RigPose resources, keeping everything else (and the uid).
##   godot --headless --path . res://tools/rig_convert.tscn   (a scene, so the autoloads are there)
## Rigs re-imported from the JS (tools/import.tscn -- rigs) get the typed form directly.

const PROPS: Array[String] = ["sets", "motions", "aims", "poses"]


func _ready() -> void:
	for f: String in DirAccess.get_files_at("res://rigs"):
		if f.get_extension() == "tscn":
			_convert("res://rigs/" + f)
	get_tree().quit()


func _convert(path: String) -> void:
	var text: String = FileAccess.get_file_as_string(path)
	var lines: PackedStringArray = text.split("\n")
	var found: Dictionary = {}
	var keep: PackedStringArray = []
	var i: int = 0
	while i < lines.size():
		var line: String = lines[i]
		var key: String = line.get_slice(" = ", 0)
		if key in PROPS and line.contains(" = "):
			var block: PackedStringArray = [line.substr(key.length() + 3)]
			i += 1
			while i < lines.size() and lines[i] != "" and not lines[i].begins_with("[") and not _starts_prop(lines[i]):
				block.append(lines[i])
				i += 1
			found[key] = str_to_var("\n".join(block))
			continue
		keep.append(line)
		i += 1
	if found.is_empty():
		print("rig_convert: %s has no old data" % path)
		return
	var tmp: String = "user://rig_convert_tmp.tscn"
	var f: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	f.store_string("\n".join(keep))
	f.close()
	var scene: PackedScene = ResourceLoader.load(tmp, "", ResourceLoader.CACHE_MODE_IGNORE)
	var rig: Rig = scene.instantiate()
	var aims: Array = []
	for a: Variant in found.get("aims", []):
		aims.append(a)
	RigImport._fill_data(rig, found.get("sets", {}), found.get("motions", []), aims, found.get("poses", {}))
	var out: PackedScene = PackedScene.new()
	out.pack(rig)
	var uid: String = WorkshopLibrary.header_uid(text)
	var err: Error = ResourceSaver.save(out, path)
	rig.free()
	if err != OK:
		push_error("rig_convert: can't save %s" % path)
		return
	var saved: String = FileAccess.get_file_as_string(path)
	if WorkshopLibrary.header_uid(saved) != uid:
		var w: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		w.store_string(WorkshopLibrary.with_uid(saved, uid))
		w.close()
	print("rig_convert: %s %s" % [path, found.keys()])


static func _starts_prop(line: String) -> bool:
	var at: int = line.find(" = ")
	return at > 0 and not line.begins_with("\"") and line.substr(0, at).is_valid_identifier()
