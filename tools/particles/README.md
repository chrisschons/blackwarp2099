# Particle lab

Open `particle_lab.tscn` in Godot and press **F6**. Pick a demo or press **1–6**. Drag inside the preview to move the source. The Wind slider changes direction across zero. **Space** pauses and **R** restarts the selected demo at its original position.

Each demo is an `EffectDef` played by the game's `Fx` node. Open its `.tres` in the Inspector and expand **Layers** to see what drives it. Save changes and rerun the lab to compare.

| Demo | Settings to try |
| --- | --- |
| [Drifting motes](motes.tres) | Change **Flow Strength** or **Wave Amplitude** in the dot layer. The second layer adds occasional glints. |
| [Ashfall](ashfall.tres) | Compare **Gravity**, **Drag**, and **Spin**. Gravity moves the specks down and drag damps their velocity. |
| [Rolling dust](dust_clouds.tres) | Set **Grow** to zero, then lower **Alpha**. Growth and overlapping translucent sprites give the cloud volume. |
| [Odd bubbles](odd_bubbles.tres) | Vary **Size Plus** and **Wave Amplitude** to change size variation and sideways wobble. |
| [Windblown leaves](leaves.tres) | Set **Wind** to zero in the layer and move the lab slider. Add wind back to see how much of the motion comes from gusts. |
| [Ink stream](ink_stream.tres) | Toggle **Show raw drips** in the lab. The metaball stage joins overlapping droplets and the outline gives the resulting mass an edge. Try changing **Threshold** in the metaball parameters. |

The four PNGs are transparent sprite textures cropped from a sheet made with built-in ImageGen. Animation comes from the effect settings, including lifetime curves, spin, and waves.

> Game VFX sprite sheet on true transparency, exactly 2x2 evenly spaced separate isolated centered ink-painted sprites. Top left single amber autumn leaf with dark veins. Top right single soft chalky ochre dust puff with stippled edges. Bottom left single circular iridescent cyan and lilac soap bubble with translucent interior and bright rim. Bottom right single ragged pale gray charcoal ash fleck. Each object fits well within its quadrant with generous transparent margins. Flat hand-painted ink, textured, readable at small sizes. No text, no lines dividing cells, no background.
