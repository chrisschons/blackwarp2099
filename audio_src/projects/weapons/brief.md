# MW weapon sounds: brief

PLAN.md MW1. The player's weapon sounds made from musical material, all **D minor, 120 BPM** (one bar = 2 s), so they
can sit on the game music's grid. Three sounds, no stacking: one primary loop, one special charge-and-release, one
heavy hit.

- **Guitars** from Gondola over the Pit (`projects/doom/`): drop D, `fsbs_direct` through `high_gain`, the
  `bass_darkblack` bass, the `rusty` kit. **Sparkle** from Magpie (`mix_thrash_sparkle`): `rozzer/bells/enchanted`,
  `factory/plucks/mr_sparkle`. **Pad** from Giant Sleeps (`mix_doom_ambient`): `databroth/pads/drifting_bodies`.
- **Primary** (low, subtle, rhythmic, under the music): a palm-muted D5 chug on the two low strings, a short sub D on
  every beat with a soft kick, a closed hat ticking with the chug. Steps by fire rate, one bar each, same sound:
  1 eighths, 2 eighth-note triplets, 3 sixteenths, 4 thirty-seconds. `primary_2_alt` is sixteenth-note triplets as
  the plan words it (6 a beat, so faster than step 3's 4). Surge: step 4 doubled L/R, bass, double kick, snare on 2
  and 4. Tap: one quiet chug and hat.
- **Special:** `charge` 1.0 s: a reversed D5 doom chord (both guitars) swelling into the full-charge moment, level
  rising 30 dB, a Dm pad swelling under it (Surge `swell`: amp and filter attack over the note). `charge_hold`: a
  2-bar loop carrying the charge on until release: the D5 chord struck forward where the reversed one arrives, ringing,
  the Dm pad held. `charge_full`: a 1-bar sparkle loop **over** `charge_hold` (Chris: over, not instead): bells in
  eighths (D F A D up and down), pluck glitter in sixteenths. `release`:
  a short D5 stab and a kick. `release_full`: both guitars ringing D5+A for a bar, bass, sub boom, noise impact,
  kick, crash and floor tom.
- **Heavy:** three palm-muted chord hits, D5, Bb5, A5: both guitars, bass, kick and snare together, about 0.3 s.
