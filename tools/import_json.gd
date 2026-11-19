@tool
extends EditorScript
## Imports theblackwarp's JSON content into res://content/. Open this file in the script editor
## and use File → Run (Ctrl+Shift+X).


func _run() -> void:
	JsonImport.run()
	EditorInterface.get_resource_filesystem().scan()
