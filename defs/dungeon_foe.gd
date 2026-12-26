@tool
class_name DungeonFoe
extends Resource
## One kind of enemy a dungeon room can be filled with (DungeonDef.foes; plans/dungeons.md DG4).

## A room picks one style: enemies that rush you, or enemies that shoot. Never both.
enum Style { RUSH, SHOOT }
enum Where { AIR, SURFACE }

@export var enemy: EnemyDef
@export var style: Style = Style.RUSH
## What one lot of them takes out of the room's budget.
@export_range(1, 50, 1) var cost: int = 2
## How many come in a lot, close together.
@export_range(1, 12, 1) var pack: int = 1
## At a spot, or on the nearest terrain to it.
@export var where: Where = Where.AIR
## Also comes out of tears in the waves (off for ones that can't move, like the turret).
@export var in_waves: bool = true
