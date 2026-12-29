extends Node
## Runs the JSON import from the command line, as a normal scene (so the autoloads exist):
##   godot --headless --path . res://tools/import.tscn                 everything
##   godot --headless --path . res://tools/import.tscn -- spread helix  just these weapons
##   godot --headless --path . res://tools/import.tscn -- beasts        just the Beast attacks
##   godot --headless --path . res://tools/import.tscn -- rigs          the rig scenes (rigs/*.tscn)
##   godot --headless --path . res://tools/import.tscn -- enemies [ids]  the enemies (or just these)
##   godot --headless --path . res://tools/import.tscn -- bomb_types    just the 10 bomb types
##   godot --headless --path . res://tools/import.tscn -- template      areas/_template.tscn (new rooms start from it)
##   godot --headless --path . res://tools/import.tscn -- starter_areas  the five test areas and content/world.tres (overwrites them)


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		JsonImport.run()
	elif args[0] == "beasts":
		JsonImport.import_beasts()
	elif args[0] == "effects":
		EffectImport.run()
	elif args[0] == "rigs":
		RigImport.run()
	elif args[0] == "enemies":  # all of them, or the ids after it
		var ids: Array[String] = []
		ids.assign(args.slice(1) if args.size() > 1 else PackedStringArray(JsonImport.ENEMIES))
		JsonImport.import_enemies(ids)
	elif args[0] == "starter_areas":
		StarterAreas.run()
	elif args[0] == "template":
		print("template: ", error_string(AreaTools.make_template()))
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
