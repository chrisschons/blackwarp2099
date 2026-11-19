@tool
class_name HeavyDef
extends Resource
## The beast's heavy: tap for the strike, keep holding to block (every heavy blocks).
## Every number at 0 means off.

@export var name: String = ""

@export_group("Strike")
@export_range(0, 2, 0.01, "suffix:s") var cooldown: float = 0.0
## How long the strike shows.
@export_range(0, 1, 0.01, "suffix:s") var anim: float = 0.0
@export_range(0, 50, 0.1, "or_greater") var damage: float = 0.0
@export_range(0, 2000, 10, "or_greater") var knock: float = 0.0
@export_range(0, 20, 0.5) var shake: float = 0.0
@export_range(0, 0.3, 0.005, "suffix:s") var hitstop: float = 0.0
## The player jumps forward this far.
@export_range(0, 100, 1, "suffix:px") var lunge: float = 0.0
## Hits enemies up to this far in front…
@export_range(0, 400, 1, "suffix:px") var reach: float = 0.0
## …and this far above or below.
@export_range(0, 200, 1, "suffix:px") var half_height: float = 0.0

@export_group("Reflect")
## Enemy shots this close in front fly back.
@export_range(0, 400, 1, "suffix:px") var reflect_reach: float = 0.0
@export_range(0, 50, 0.1) var reflect_damage: float = 0.0

@export_group("Block")
## Hold this long and the strike becomes a block. 0: no block.
@export_range(0, 2, 0.01, "suffix:s") var block_after: float = 0.0
## Speed while blocking (1 = full speed).
@export_range(0, 1, 0.05) var block_slow: float = 1.0
@export_range(0, 200, 1, "suffix:px") var block_reach: float = 0.0
@export_range(0, 50, 0.1) var block_damage: float = 0.0
