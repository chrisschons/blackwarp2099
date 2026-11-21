# Music prompts

One entry per starter (PLAN.md M3): the prompt, follow-ups and what came out, so a starter can be made again or varied. Key and tempo (M2): **D minor, 120 BPM**. Tools: music-skill (`studio.py`, config `~/Dev/music-tools/local-config.json`), lmms-mcp for the `.mmp` files.

To make one again: `~/Dev/music-tools/.venv/bin/python audio_src/projects/<piece>/compose.py`, then `studio.py render <piece>/song.json --config ~/Dev/music-tools/local-config.json --output <piece>/final`. A variation is an edit to `compose.py` plus a line here.

## 1-3. Wreck layers: "Brooch in the Sewer" (`projects/wreck/`)
- **Prompts** (PLAN.md M3): 1. "Empty wreck: a low drone and a slow, cold pad, almost silent." 2. "Swarm room: the same, plus a pulse and a bass. A layer on top of 1, not a new piece." 3. "Surge: the full, bright synth version, the Starships moment, able to cut in on top of 2."
- **Made as** one 16-bar loop with `loop.layers` base / swarm / surge, so the three share length and loop points.
- **Random words** (music-skill draws 12 to settle what the prompt leaves open): lasso, stitch, juice, spray, exhale, sewer, crayon, ink, cicada, jagged, badger, brooch. They became a badger scavenger in the jagged sewer pipes of a wreck, with the D pedal as "the stitch", the lead motif as "the lasso", and the jagged A chord at the end.
- **Follow-ups so far** (from the review, not from listening): the drone's A2 taken out (it rubbed every Bb chord); the pad holds common tones; an F5 leaning onto E5 in bar 16 so the seam shares its pitches; the pad patch's delay macro lowered (its tail rang on).
- **Verdict:** 1 and 3 kept. General game music: 1, with 3 fading in every so often and out again; 3 also the swarm room music, and Surge keeps the same track (no switch). 2 (the swarm layer) dropped: remade from scratch as doom metal (below).
- **Out:** `lmms/1_empty_wreck.mmp`, `2_swarm_room.mmp`, `3_surge.mmp`; `stems/wreck/layer_{base,swarm,surge}.ogg`, `loop_full.ogg`, a stem per part; `midi/wreck/`. In game: `content/music/wreck_base.ogg`.

## 4. Keyhole glimpse: "Scarlet Globe" (`projects/keyhole/`)
- **Prompt:** "Keyhole glimpse: a 10-second strange sting."
- **Words:** globe, raft, platypus, dam, shelf, garland, chisel, badminton, scarlet, glitter, hopscotch, clatter. They became the scarlet globe (Eb, the flat II, over D), the dam (D against Eb), hopscotch glitter (one, one, two) and a chisel hit.
- **Follow-ups so far:** the glitter patch's release shortened and the part faded after its last note (the patch holds a constant floor); a sixth bar added for the ring-out, so it's about 12 s.
- **Verdict:** kept.
- **Out:** `lmms/4_keyhole.mmp`; `stems/keyhole/master.ogg` and a stem per part; `midi/keyhole/`.

## 2 (redone). Swarm room, doom metal: "Gondola over the Pit" (`projects/doom/`)
- **Prompt** (Chris): "2 is the only one that needs revision, try from scratch, give it a dark doom metal heavy metal sound."
- **Made as** its own 16-bar loop in the game key and tempo (D minor, 120 written, half time), not a layer on the wreck loop. Style map `rock/doom`.
- **Words:** gondola, bulb, maple, buckle, hoof, bingo, suitcase, unfurl, beak, microscope, hover, pulley. They became a gondola winched down into the wreck's pit; the winch is the riff stepping down; the hooves are two kicks a bar; bingo is the tritone drawn with a china; unfurl is b ringing out; the buckle is the 3+3+2 chugs.
- **Follow-ups so far** (from the review and the amp receipts, not listening): the guitars struck harder (accents 124) and drive raised (0.85 / 0.8) for a heavier wall; the bass high-pass lowered to 18 Hz for D1.
- **Out:** `lmms/2_swarm_room.mmp`; `stems/doom/loop.ogg` and a stem per part; `midi/doom/`.

## Second pass (Chris 2026-11-21): six drafts
- **Prompt:** "the music pass went well. draft 6 more songs, 2 ambient, eerie, 2 techno pop, 2 thrash metal".
- **Made as** six standalone game loops (`projects/<piece>/compose.py`, shared setup in `projects/_common.py`), each with its own drawn words. Config `~/Dev/music-tools/local-config.studio.json` (the one with the guitar, bass and kit banks). No new banks.

### Ambient 1: "Balloon over the Coral" (`projects/ambient_a/`)
- C# pedal, 60 BPM, 16 bars (64 s). A knitted pad (each voice changes a beat after the one below), a glass voice rising one note a bar G#3 to D#6 and dropping back at the seam (it never arrives), bell glints that steal its notes. -18 LUFS.
- **Words:** knit, hoist, lunchbox, magpie, coral, reflector, fringe, palette, pitcher, cider, flask, balloon: a balloon hoisted through cider-dark water over a drowned reef, a magpie picking glints off the coral.

### Ambient 2: "The Gingerbread Pylon" (`projects/ambient_b/`)
- A minor music-box waltz, 3/4, 72 BPM, 24 bars (60 s), over an Eb hum a tritone away; a winch ticking each beat, a heartbeat. b: the tune leapfrogs octaves and skips like a worn cylinder; c: folded back (reversed), slower, two minor-ninth bell stings. Wobbling tape on the box. -18 LUFS.
- **Words:** vent, taco, globe, gingerbread, pylon, quill, winch, wasabi, skip, moss, nougat, leapfrog.

### Techno pop 1: "Tulips through the Silt" (`projects/technopop_a/`)
- A Lydian (A, B/A, C#m7, Dmaj7 ...), 124 BPM, 909, 32 bars (62 s). Octave strut bass, up-down arpeggio, chords opening from a low-pass in the intro; hook in b, half erased in c (kick out bars 21-24), an octave up in d.
- **Words:** eraser, silt, igloo, scallop, inlet, ostrich, shutter, saffron, lilac, tulip, etch, sapling.

### Techno pop 2: "Somersault on the Tundra" (`projects/technopop_b/`)
- F minor electropop, Fm-Db-Bbm-C, 128 BPM, 32 bars (60 s). Octave-leaping 3+3+2 bass, bitcrushed hats, cartwheel arpeggio; a snoring hoover breakdown and a filtered build with a noise rise in c; the hook answered by its upside-down version in d.
- **Words:** nozzle, leapfrog, avocado, pufferfish, handstand, snore, cartwheel, gravel, moose, walrus, tundra, somersault.

### Thrash 1: "The Hare in the Hexagon" (`projects/thrash_a/`)
- E standard, 192 BPM, 32 bars (40 s). Palm-muted E pedal riff with G/Bb/A stabs on the thrash beat; a six-eighth cell across the bar on the double kick; unison stomps under a lead in eighths; tremolo-picked E-F-G-Bb under bent lead notes. Scooped mids on the rhythm guitars.
- **Words:** bearing, croquet, hexagon, parka, clog, oven, fry, hare, trunk, necklace, bowl, pollen.

### Thrash 2: "The Elephant in the Aquarium" (`projects/thrash_b/`)
- Drop D, D Phrygian (the game key), 168 BPM, 32 bars (46 s). Gallop on the low D doubled by the kick; chromatic sixteenth darts up the low string; a half-time breakdown that loses one hit a bar; a lead that quacks (half-step bends) and slides. Dry.
- **Words:** plywood, suede, denim, elephant, barnacle, matte, snore, leak, quack, gecko, butter, aquarium.
- **Verdict (Chris):** all six kept. **Out:** `stems/<piece>/`, `midi/<piece>/`, `lmms/5_balloon_coral.mmp` … `10_elephant_aquarium.mmp`.

## Third pass (Chris 2026-11-21): six genre mixes
- **Prompt:** "draft 6 more songs, mix the genres, start pop, transition to doom; start thrash, introduce sparkle pop; etc".
- **Made as** six game loops that each move from one genre to another inside the loop; the seam jumps back to the start genre on purpose (a fill, a swell or a cut). `projects/mix_*/`.
- **Pop into doom, "Shadow on the Mesa"** (`mix_pop_doom`): 120 BPM, F major pop (clean strummed guitar, bright hook, a pluck thrumming sixteenths) → half-time D minor with the hook at half speed and distortion growing → drop-D doom in D Phrygian. 64 s. Words: weekend, helicopter, onion, chisel, mesa, sundial, loom, cotton, flax, bison, basket, licorice.
- **Thrash into sparkle pop, "The Magpie in the Spider's Cabin"** (`mix_thrash_sparkle`): 176 BPM, E minor thrash → bells and a sparkle arpeggio fly in over it → E major half-time sparkle pop → both together. 44 s. Words: cabbage, ruffle, burlap, rebound, spider, backpack, grater, magpie, cove, sniff, whisk, cabin.
- **Ambient into techno pop, "Chalk at Dawn"** (`mix_ambient_technopop`): 124 BPM, beatless A minor night (drone, chalk squeaks, a croaking bass) → an abacus clicking faster into a beat → C major techno pop. 62 s. Words: shelf, churn, cedar, wipe, gecko, periwinkle, croak, abacus, hiccup, chalk, trough, eyelash.
- **Techno pop into thrash, "The Steamroller on Mailbox Street"** (`mix_technopop_thrash`): 150 BPM E minor; one E-pedal riff with a tritone, first on synth bass under a 909, handed to thrash guitars at a unison "hinge" bar; the techno-pop hook rides on top of the thrash. 51 s. Words: mud, mailbox, ruler, hockey, steamroller, igloo, hinge, basil, pinecone, gritty, waffle, tassel.
- **Doom into ambient, "The Giant Sleeps in the Courtyard"** (`mix_doom_ambient`): drop-C doom trudge → the riff at half speed → one ringing chord → C minor pads and drifting high notes; a noise swell into the seam. 64 s. Words: button, sandstone, tassel, sag, stew, trudge, balloon, shoulder, smog, courtyard, weave, pickle.
- **Sparkle pop into eerie, "The Kingfisher and the Ravine"** (`mix_sparkle_eerie`): 116 BPM, G major sparkle pop on an 808 → the hook darkening through Eb and Cm → G minor, the hook on a wobbling worn copy with notes snipped out → a G drone with an Ab rubbing, three far notes of the hook ending on the wrong one. 66 s. Words: cabbage, eyelash, grater, ravine, sandal, blueprint, crisp, pollen, kingfisher, shears, braid, nod.
- **Verdict (Chris):** thrash into sparkle pop kept (finished: `stems/mix_thrash_sparkle/`, `midi/mix_thrash_sparkle/`, `lmms/11_magpie_spider_cabin.mmp`). In the rest the ambient/eerie parts are great; pop/techno and doom so-so: up-tempo melodies too happy for the game, thin sounds, generic hooks, doom not heavy, changes too abrupt. Wants electronic, drum and bass, more variation in timing, longer darker intros, more intensity before the tone changes.
- **Reworked (v2; the first drafts kept as `compose_v1.py` / `song_v1.json`):** the pop and techno pop halves are now dark drum and bass at 172 (a two-step break on the rusty kit chopped bar by bar, `_common.dnb_break`; reese and sine sub; minor hooks with dotted figures and triplets); every piece opens with an 8-16 bar dark intro and builds (fills, rolls, risers) before its change; the doom is slower, lower and more driven with a sub under it. Ambient and eerie sections kept as written.
  - `mix_pop_doom` → "Shadow on the Mesa (drum and bass into doom)": B minor DnB, doom in drop B; 56 bars.
  - `mix_ambient_technopop` → "Chalk at Dawn (ambient into drum and bass)": the night at 124, the abacus speeding it up a bar at a time to 172, A minor DnB, slowing back into the night; 40 bars.
  - `mix_technopop_thrash` → "... (drum and bass into thrash)": the riff on a reese through DnB, the hinge bar, thrash with double kick and chopped snares; 48 bars.
  - `mix_doom_ambient`: an 8-bar intro, the riff at half speed with a sub, a last push before it sleeps; 40 bars.
  - `mix_sparkle_eerie` → "... (sparkle drum and bass into eerie)": cold G minor liquid DnB, slowing 172 → 116 into the ravine; 40 bars.
- **Verdict on the reworks (Chris, WIPnotes):** doom ambient, pop doom (now DnB into doom), thrash sparkle kept and finished (`lmms/12_shadow_mesa.mmp`, `13_giant_sleeps.mmp`, `11_magpie_spider_cabin.mmp`). Ambient techno: the arp that came in at about 0:30 removed. Technopop thrash: "love the rhythm lead-in"; the synth hook replaced by long dark doom chords on a third guitar. Sparkle eerie: the sparkle start dropped; the eerie half is its own piece, **"The Ravine"** (`projects/ravine/`, 116 BPM G minor, 24 bars, 50 s, -18 LUFS).
- **Kept (Chris):** Chalk at Dawn, The Steamroller, The Ravine; finished as `lmms/14_chalk_dawn.mmp`, `15_steamroller.mmp`, `16_ravine.mmp` with `stems/` and `midi/`. `mix_sparkle_eerie` itself is not kept (its eerie half lives on as the Ravine).

## MW1. Weapon sounds (`projects/weapons/`)
- **Prompt** (Chris, PLAN.md MW): three sounds, no stacking. Primary: low, subtle and rhythmic, four 1-bar loops whose rhythm steps up with fire rate, a fuller Surge version, a quiet tap. Special: doom guitar chord swelling over the charge, sparkle loop at full charge, small stab on tap release, big chord hit on full release. Heavy: 2-3 short palm-muted chord hits. D minor, 120 BPM. References: thrash_a, thrash_b, Magpie (fight feel), Giant Sleeps and Shadow on the Mesa (doom guitar), Gondola (the guitar setup).
- **Made as** one small song per sound (`compose.py` writes `<sound>/song.json`), rendered and packaged by `package.py`. No drawn words (sounds, not pieces). Details: `projects/weapons/brief.md`.
- **Follow-ups so far** (measurements, not listening): tails lengthened until the renders' quiet-tail check passed, one-shots then trimmed and faded; the charge swell deepened from 12 to about 25 dB. Guitar parts played by string can't be reversed, so the charge guitars are written as plain chords (same drop-D shape).
- **Verdict (Chris):** all kept. Follow-up: "for charge_full, I'd want it playing over charge, not replacing": added `charge_hold` (the charge carried on as a loop: chord rung on, pad held), `charge_full` layered over it, its hum taken out.
- **Follow-up (after MW2):** "the primary surge track sounds better than primary; use the same as surge, just slower for regular sustained fire": every step now has Surge's arrangement at its own subdivision (still 120 BPM). "The release for full charge should fade out sooner": `release_full` 1.5 s.
- **Out:** `stems/weapons/<sound>.ogg`, `stems/weapons/_audition.ogg` (everything in a row), `midi/weapons/`, `lmms/17_weapons.mmp`.
