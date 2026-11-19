@tool
class_name GroundRunDef
extends Resource
## A run of explosions crawling along the terrain's outline from where a shot blew: up walls, over
## the top, round corners (the Quake). With no surface near, it runs along at its own height until it
## meets a wall. (Port of actions/blast.js crawlRun.)

## Looks this far for a surface to crawl on.
@export_range(0, 1000, 10, "suffix:px") var search: float = 320.0
## Steps in a run with no charges…
@export_range(1, 60, 1) var steps: int = 10
## …and this many times more per charge (steps × (1 + this × charges)).
@export_range(0, 5, 0.05) var steps_per_charge: float = 0.6
@export_range(1, 60, 1) var steps_min: int = 3
## Distance between steps along the surface.
@export_range(1, 200, 1, "suffix:px") var gap: float = 46.0
@export_range(0, 1, 0.005, "suffix:s") var every: float = 0.07
## Blast radius from the first step to the last of a full-length run.
@export_range(0, 300, 1, "suffix:px") var radius_min: float = 44.0
@export_range(0, 300, 1, "suffix:px") var radius_max: float = 80.0
@export_range(0, 50, 0.1) var damage: float = 3.0

@export_group("Columns")
## Each step is a column of fire out of the surface instead of a blast (the Flare): this tall and
## wide, burning what's in it once. 0 height: blasts.
@export_range(0, 500, 5, "suffix:px") var column_height: float = 0.0
@export_range(0, 200, 1, "suffix:px") var column_width: float = 26.0
@export_range(0, 3, 0.05, "suffix:s") var column_life: float = 0.5
