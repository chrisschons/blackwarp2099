@tool
class_name FullChargeDef
extends Resource
## What a special does differently when released at full charge.

@export_group("Split")
## Each projectile splits into this many when it blows. 0: no split.
@export_range(0, 20, 1) var split_count: int = 0
@export var split_into: ProjectileDef
## Speed the pieces fly out at.
@export_range(0, 2000, 1, "suffix:px/s") var split_speed: float = 0.0
## Width of the fan they fly out in.
@export_range(0, 6.2832, 0.01, "suffix:rad") var split_arc: float = 0.0
