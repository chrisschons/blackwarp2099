@tool
class_name WaterFeelDef
extends Resource
## How a body of water moves and how much things move it (plans/complete/water.md SW5). A Water piece
## picks one (`feel`); content/water/calm.tres is subtle water (the default), goo.tres the old
## jelly (for a thick element later: goo, tar, Ink). The defaults here are calm's.

@export_group("Springs")
## How hard each column springs back to rest (higher: smaller, quicker waves).
@export_range(0, 0.5, 0.001) var stiffness: float = 0.03
## How fast waves die out (per step; 0.08: within about a second).
@export_range(0, 0.5, 0.001) var damping: float = 0.08
## How much each column pulls its neighbours (how fast and far waves travel; keep under 0.5).
@export_range(0, 0.49, 0.001) var spread: float = 0.08
@export_range(1, 12, 1) var passes: int = 2
## No column goes further than this from rest (px), or faster than max_speed (px per step).
@export_range(0, 200, 0.5, "suffix:px") var max_height: float = 12.0
@export_range(0, 50, 0.1) var max_speed: float = 3.0

@export_group("Pushes")
## Every push on the surface is scaled by this (0: nothing moves it; 1: full).
@export_range(0, 1, 0.01) var interaction: float = 0.3
## Crossing the surface, per px/s of vertical speed.
@export_range(0, 0.1, 0.001) var cross_push: float = 0.015
## A blast at the surface (at its centre, for a radius-60 blast).
@export_range(0, 60, 0.5) var blast_push: float = 6.0
## A body moving just under the surface, once every wake_gap seconds.
@export_range(0, 10, 0.05) var wake_push: float = 1.5
@export_range(0, 1, 0.01, "suffix:s") var wake_gap: float = 0.1
## Skimming just above it (downwash), per step at full skim.
@export_range(0, 5, 0.05) var skim_push: float = 0.3
## Small things: particles, drips, a floater being hit (0: they don't move it).
@export_range(0, 5, 0.05) var small_push: float = 0.5

@export_group("Look")
## Wind chop, drawn only (it never pushes the springs): waves about this high (px) per 100 px/s
## of the area's wind, travelling downwind, this long.
@export_range(0, 20, 0.1, "suffix:px") var chop: float = 1.0
@export_range(20, 1000, 5, "suffix:px") var chop_length: float = 90.0
