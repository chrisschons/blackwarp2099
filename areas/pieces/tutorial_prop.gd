class_name TutorialProp
extends Breakable
## One of the dungeons' breakable things (content/dungeon.tres), placed by hand: a child of a
## TutorialStep.

@export var kind: BreakableDef.Kind = BreakableDef.Kind.URN


func _ready() -> void:
	def = DungeonDef.main().breakables.filter(func(b: BreakableDef) -> bool: return b.kind == kind)[0]
	super()
