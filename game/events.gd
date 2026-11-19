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
## The player's health hit 0.
signal player_died
## The heavy struck.
signal heavy(strike: StringName)
## Surge began / ended (T2).
signal surge_start
signal surge_end
