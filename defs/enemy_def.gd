@tool
class_name EnemyDef
extends Resource
## One kind of enemy (port of content/entities/*.json). What it does is its `brain` (a behaviour
## script with its own numbers); how it's drawn is its `look`. Every number at 0 means off.

enum Look { DUMMY, BIG_DUMMY, DRIFTER, SWARMER, CHASER, DARTER, ORBITER, TURRET, HOPPER, CRAWLER, MIDBOSS }

@export var name: String = ""
@export var color: Color = Color.WHITE
@export var look: Look = Look.DUMMY
## A rig scene drawn instead of its look (the midboss: test_bossman).
@export var rig: PackedScene
## An eye drawn instead of its look (plans/eyeballs.md EY3; no rig then). Drawn at `radius`.
@export var eye: EyeDef
## An effect it wears while alive (looping, on it as host: the Taken wisps). Played again when it
## comes back.
@export var aura: EffectDef

@export_group("Body")
@export_range(0, 2000, 0.5, "or_greater") var hp: float = 1.0
@export_range(1, 400, 0.5, "or_greater", "suffix:px") var radius: float = 10.0
## 0: can't be knocked back.
@export_range(0, 10, 0.05, "or_greater") var mass: float = 1.0
## Seconds until it comes back after dying. 0: stays dead.
@export_range(0, 60, 0.1, "suffix:s") var respawn: float = 0.0
## Draws behind the player (-1), with it (0), or in front (+1). For big enemies that engulf you.
@export_range(-1, 1, 1) var layer: int = 0
## A boss: its health bar is the HUD's big one fixed near the bottom of the screen (with its name),
## shown while you're within its sight or it's hurt, instead of the small one over it.
@export var boss_bar: bool = false

@export_group("Contact")
## Hurts the player on touch for this much, then bounces off. 0: harmless to touch.
@export_range(0, 20, 0.5) var touch_damage: float = 0.0
## Bites from its centre with a little extra reach, instead of touching.
@export var bite: bool = false
@export_range(0, 50, 0.5, "suffix:px") var bite_reach: float = 0.0
## Bounces off at this × its speed after hurting you.
@export_range(0, 5, 0.1) var bounce: float = 1.6

@export_group("Drops")
## Ink drops when it dies (experience).
@export_range(0, 50, 1) var ink: int = 0
## Scrap pieces when it dies (currency).
@export_range(0, 50, 1) var scrap: int = 0
## Chance it drops a relic (elites).
@export_range(0, 1, 0.01) var relic_chance: float = 0.0

## Moves freely in water (plans/complete/water.md SW3); off: water slows it like the player.
@export var swims: bool = false

@export_group("Brain")
## What it does. None: stands still.
@export var brain: EnemyBrain
