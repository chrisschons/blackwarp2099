extends Node
## The main scene: opens the title screen (ui/title_screen.gd).


func _ready() -> void:
	get_tree().change_scene_to_file.call_deferred(TitleScreen.SCENE)
