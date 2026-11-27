@tool
class_name WeatherDef
extends Resource
## A weather (plans/rain.md). RN1: how its rain looks at each intensity `rain` (0 dry, ~0.15
## drizzle, ~0.4 moderate, ~0.7 heavy, 1 the worst it gets). RainLook turns these into the rain
## shader's settings. RN3 adds the weather's shape over time.
##
## Drop size drives most of it: size = rain ^ size_curve (0 the finest drizzle, 1 the biggest
## drops). Fall speed, thickness, opacity and drift go from their fine value to their big value
## with size; density has its own curve.

@export_group("Drops")
## How fast drops grow with `rain` (under 1: they get big early; over 1: they stay fine longer).
@export_range(0.2, 3, 0.05) var size_curve: float = 0.8
## The share of the grid's cells holding a drop at rain 1. density = density_max × rain ^ density_curve.
@export_range(0, 1, 0.01) var density_max: float = 0.8
@export_range(0.2, 3, 0.05) var density_curve: float = 0.7
## Fall speed of the finest and of the biggest drops (real rain: about 2 and 8 m/s).
@export_range(50, 4000, 10, "suffix:px/s") var fall_speed_min: float = 500.0
@export_range(50, 4000, 10, "suffix:px/s") var fall_speed_max: float = 1400.0
## How long the eye "exposes" a drop: streak length = fall speed × shutter (about 1/30 s).
@export_range(0.005, 0.1, 0.001, "suffix:s") var shutter: float = 0.033
## Streak thickness of the finest and the biggest drops.
@export_range(0.2, 8, 0.1, "suffix:px") var thickness_min: float = 0.8
@export_range(0.2, 8, 0.1, "suffix:px") var thickness_max: float = 2.6
@export_range(0, 1, 0.01) var opacity_min: float = 0.35
@export_range(0, 1, 0.01) var opacity_max: float = 0.9
## How much of the wind across a drop takes (1: all of it): the finest drops (max) are pushed
## more than the biggest (min), so drizzle slants more than a downpour in the same wind.
@export_range(0, 2, 0.01) var drift_min: float = 0.5
@export_range(0, 2, 0.01) var drift_max: float = 1.0

@export_group("Look")
## The streak's ink.
@export var ink: Color = Color(0.09, 0.1, 0.15, 0.9)
## A paper-coloured edge around the ink, so rain reads on dark backgrounds too (alpha 0: none).
@export var edge: Color = Color(0.9, 0.92, 0.97, 0.6)
@export_range(0, 4, 0.1, "suffix:px") var edge_width: float = 0.8

@export_group("Sheets")
## Above this `rain`, the gusts carry sheets: density and lean × the gust factor, growing to
## `sheet_max` at rain 1 (RainLook.sheet_strength).
@export_range(0, 1, 0.01) var sheet_from: float = 0.55
@export_range(0, 2, 0.01) var sheet_max: float = 1.0
## A faint wash of the haze colour where a sheet is, so it reads as a wall of water.
@export_range(0, 1, 0.01) var veil: float = 0.25
## The veil as halftone dots instead of a wash.
@export var veil_halftone: bool = false

@export_group("Wind")
## While it rains the wind gets this much stronger (px/s at rain 1) and gustier (gust strength at
## rain 1), through Area.wind(): grass, smoke and water feel the storm too.
@export_range(0, 1000, 1, "suffix:px/s") var wind_boost: float = 120.0
@export_range(0, 1, 0.01) var gust_boost: float = 0.4
## For areas with no wind of their own: the storm's direction and gusts.
@export_range(-180, 180, 1, "suffix:°") var wind_direction: float = 0.0
@export_range(20, 5000, 10, "suffix:px") var gust_scale: float = 600.0
@export_range(0, 2000, 10, "suffix:px/s") var gust_speed: float = 240.0

@export_group("Later")
## Splashes per 100 px of upward-facing edge per second at rain 1 (RN4).
@export_range(0, 50, 0.1) var splash_max: float = 6.0
## Haze added to the far layers at rain 1 (RN3).
@export_range(0, 1, 0.01) var haze_max: float = 0.25
