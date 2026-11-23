extends Node
## The main scene: continues where the save left off (its room and entrance), or starts a new game
## in the world's start room (content/world.tres).


func _ready() -> void:
	Areas.start()
