extends Node
## Runs the JSON import from the command line, as a normal scene (so the autoloads exist):
##   godot --headless --path . res://tools/import.tscn                 everything
##   godot --headless --path . res://tools/import.tscn -- spread helix  just these weapons
##   godot --headless --path . res://tools/import.tscn -- heavies       just the heavies
##   godot --headless --path . res://tools/import.tscn -- bomb_types    just the 10 bomb types


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		JsonImport.run()
	elif args[0] == "heavies":
		JsonImport.import_heavies()
	elif args[0] == "enemies":
		JsonImport.import_enemies(JsonImport.ENEMIES)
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
