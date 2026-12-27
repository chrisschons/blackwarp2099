@tool
class_name DungeonBoss
extends Resource
## A boss a dungeon can end with (DungeonDef.bosses).

@export var enemy: EnemyDef
## Its health in dungeon 1 is its def's × this (the eye boss is far tougher than the midboss).
@export_range(0.05, 5, 0.05, "or_greater") var health: float = 1.0
