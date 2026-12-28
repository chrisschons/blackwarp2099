@tool
class_name DungeonFoe
extends Resource
## One kind of enemy a dungeon room can be filled with (DungeonDef.foes; plans/dungeons.md DG4).

## See `most`: for ordinary ones, and for big ones.
const MOST_PER: float = 24.0
const MOST_PER_BIG: float = 80.0

## A room picks one style: enemies that rush you, or enemies that shoot. Never both.
enum Style { RUSH, SHOOT }
enum Where { AIR, SURFACE, GROUND }

@export var enemy: EnemyDef
@export var style: Style = Style.RUSH
## What one lot of them takes out of the room's budget.
@export_range(1, 50, 1) var cost: int = 2
## How many come in a lot, close together.
@export_range(1, 12, 1) var pack: int = 1
## At a spot, on the nearest terrain to it (walls and ceilings too), or on the ground under it.
@export var where: Where = Where.AIR
## Also comes out of tears in the waves (off for ones that can't move, like the turret).
@export var in_waves: bool = true
## How often it comes out of a tear against the wave's other kinds (the mid-size ones: seldom).
@export_range(0.05, 10, 0.05) var wave_weight: float = 1.0
## How often it's picked, against the others.
@export_range(0, 10, 0.1) var weight: float = 1.0
## This many lots of it in a small room (a budget of MOST_PER), more with a bigger budget; waves
## apart. 0: no limit.
@export_range(0, 20, 1) var most: int = 0
## Only once the danger is this high (DungeonDef.danger_at).
@export_range(0, 5, 0.05) var min_danger: float = 0.0
## Only from this dungeon of the chain on (the shielded ones come later).
@export_range(1, 20, 1) var from_dungeon: int = 1
## A big one: a room has one kind of these.
@export var big: bool = false


## Can it turn up yet?
func ready(dungeon: int, danger: float) -> bool:
	return dungeon >= from_dungeon and danger >= min_danger


## How many lots a room with this budget can have.
func limit(budget: int) -> int:
	if most == 0:
		return 1000
	return maxi(most, roundi(most * budget / (MOST_PER_BIG if big else MOST_PER)))
