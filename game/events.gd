extends Node
## The signal bus for triggers (autoload `Events`). Relics, statuses and the HUD subscribe here
## instead of being called directly. (Replaces the JS `when.on` wiring.)

## An enemy took a hit. info: { "damage": float, "dir": Vector2, "status": bool }.
signal hit(source: HitSource, target: Enemy, info: Dictionary)
## An enemy died from a hit.
signal kill(source: HitSource, target: Enemy)
## A slot released at full charge (slot: &"special").
signal full_charge(slot: StringName)
## The player started boosting.
signal boost_start
## A relic was picked up (its id).
signal relic_found(id: StringName)
## Every enemy in a dungeon room is dead and no more are coming.
signal room_cleared
## The player was hurt (and lived through it, or not: player_died follows).
signal player_hurt
## The player's health hit 0.
signal player_died
## A punch combo was found, for good (content/combos).
signal combo_found(combo: BeastDef)
## The Beast attack struck.
signal beast(strike: StringName)
## The super's meter filled.
signal surge_ready
## Surge began / ended (T2).
signal surge_start
signal surge_end
## A super attack was fired.
signal super_fired(recipe: SuperRecipe)
