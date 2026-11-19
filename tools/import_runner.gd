extends Node
## Runs the JSON import from the command line, as a normal scene (so the autoloads exist):
##   godot --headless --path . res://tools/import.tscn                 everything
##   godot --headless --path . res://tools/import.tscn -- spread helix  just these weapons
##   godot --headless --path . res://tools/import.tscn -- heavies       just the heavies
##   godot --headless --path . res://tools/import.tscn -- rigs          the rig scenes (rigs/*.tscn)
##   godot --headless --path . res://tools/import.tscn -- enemies [ids]  the enemies (or just these)
##   godot --headless --path . res://tools/import.tscn -- bomb_types    just the 10 bomb types
##   godot --headless --path . res://tools/import.tscn -- rooms [ids]   the rooms (rooms/world/) and content/world.tres
##   godot --headless --path . res://tools/import.tscn -- things        the things (content/things/)
##   godot --headless --path . res://tools/import.tscn -- template      rooms/room_template.tscn (new rooms start from it)


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		JsonImport.run()
	elif args[0] == "heavies":
		JsonImport.import_heavies()
	elif args[0] == "effects":
		EffectImport.run()
	elif args[0] == "rigs":
		RigImport.run()
	elif args[0] == "enemies":  # all of them, or the ids after it
		var ids: Array[String] = []
		ids.assign(args.slice(1) if args.size() > 1 else PackedStringArray(JsonImport.ENEMIES))
		JsonImport.import_enemies(ids)
	elif args[0] == "rooms":
		var ids: Array[String] = []
		ids.assign(args.slice(1))
		RoomImport.run(ids)
	elif args[0] == "template":
		print("template: ", error_string(RoomTools.make_template()))
	elif args[0] == "things":
		RoomImport.import_things()
	elif args[0] == "relics":
		JsonImport.import_relics()
	elif args[0] == "statuses":
		JsonImport.import_statuses()
	elif args[0] == "bomb_types":
		JsonImport.import_bomb_types(JsonImport.BOMB_TYPES)
	else:
		var ids: Array[String] = []
		ids.assign(args)
		JsonImport.import_weapons(ids)
	print("import: done ", args)
	get_tree().quit()
