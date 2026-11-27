class_name FxBudget
extends RefCounted
## A limit on how often something may play an effect: up to `burst` at once, refilled at `rate`
## a second (a token bucket). Water uses one per kind of effect, so a volley of bombs can't flood
## Fx with splashes and bubbles (plans/complete/water.md).

var rate: float = 10.0
var burst: float = 5.0
var tokens: float = 5.0


func _init(per_second: float = 10.0, at_once: float = 5.0) -> void:
	rate = per_second
	burst = at_once
	tokens = at_once


## Time passes: the budget refills, up to `burst`.
func refill(delta: float) -> void:
	tokens = minf(burst, tokens + rate * delta)


## Spends `cost` if there's that much left; false (and nothing spent) if not.
func take(cost: float = 1.0) -> bool:
	if tokens < cost:
		return false
	tokens -= cost
	return true
