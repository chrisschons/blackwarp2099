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
