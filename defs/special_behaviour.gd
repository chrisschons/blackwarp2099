@tool
class_name SpecialBehaviour
extends WeaponBehaviour
## A special's own code (Charge shards, Homing missiles, Tentacles): what a release does, plus
## anything that keeps going after it. `n` is the release's charges (at least 1), `c` the charge
## (0 to 1). `st` is this special's own state in the slot.


func release(_slot: SpecialSlot, _w: WeaponDef, _st: Dictionary, _c: float, _n: int,
		_source: HitSource) -> void:
	pass


func tick_special(_slot: SpecialSlot, _w: WeaponDef, _st: Dictionary, _delta: float) -> void:
	pass


func draw_special(_slot: SpecialSlot, _w: WeaponDef, _st: Dictionary) -> void:
	pass
