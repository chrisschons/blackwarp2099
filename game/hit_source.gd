class_name HitSource
extends RefCounted
## Who did a hit: carried by every shot and blast, and passed on to Events.hit / Events.kill.
## `proc` is how strongly the hit sets off relics (the weapon's proc, ×1.5 for a full-charge
## special). A relic's own damage is flagged so it can't set off relics (no proc chains), except
## during Surge (T2).

var weapon: WeaponDef
var proc: float = 1.0
var from_relic: bool = false
## Done by a super: it doesn't fill the super's own meter.
var from_super: bool = false
## Breaks shields: a Beast strike (punch, swipe…), or the super's crystals.
var breaks_shields: bool = false
## The relic it came from (from_relic only; the Workshop counts procs per relic).
var relic: StringName = &""


static func of_weapon(w: WeaponDef, k: float = 1.0) -> HitSource:
	var s: HitSource = HitSource.new()
	s.weapon = w
	s.proc = (w.proc if w != null else 1.0) * k
	return s
