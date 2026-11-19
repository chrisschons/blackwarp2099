extends Node2D
## Test room script. For now it only checks the Cursor ↔ Godot setup.


func _ready() -> void:
	print("test_room ready")


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("primary"):
		print("primary pressed")
