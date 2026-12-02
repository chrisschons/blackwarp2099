# Particle lab

Open `particle_lab.tscn` in Godot and press **F6**. Pick a demo or press **1–9** or **0**. Drag inside the preview to move the source. The Wind slider changes direction across zero. **Space** pauses and **R** restarts the selected demo at its original position.

Each particle demo is an `EffectDef` played by the game's `Fx` node. Open its `.tres` in the Inspector and expand **Layers** to see what drives it. Save changes and rerun the lab to compare.

| Demo | Settings to try |
| --- | --- |
| [Drifting motes](motes.tres) | Change **Flow Strength** or **Wave Amplitude** in the dot layer. The second layer adds occasional glints. |
| [Ashfall](ashfall.tres) | Compare **Gravity**, **Drag**, and **Spin**. Gravity moves the specks down and drag damps their velocity. |
| [Atmospheric dust storm](dust_clouds.tres) | Change **Alpha** or **Size Plus**. Wide, translucent halftone bands overlap across the stage and drift with the wind. |
| [Odd bubbles](odd_bubbles.tres) | Vary **Size Plus** and **Wave Amplitude** to change size variation and sideways wobble. |
| [Windblown leaves](leaves.tres) | Set **Wind** to zero in the layer and move the lab slider. Add wind back to see how much of the motion comes from gusts. |
| [Ink stream](ink_stream.tres) | Toggle **Show raw particles** in the lab. The metaball stage joins overlapping droplets and the outline gives the resulting mass an edge. Try changing **Threshold** in the metaball parameters. |

The four PNGs are transparent sprite textures cropped from a sheet made with built-in ImageGen. Animation comes from the effect settings, including lifetime curves, spin, and waves.

> A game VFX sprite atlas with true transparent alpha background, 2x2 evenly spaced quadrants, each isolated sprite centered with large transparent gutter. Visual style: monochrome 1980s black-and-white vintage science-fiction manga comics, crisp black pen ink, flat off-white and cool-gray spot fills, deliberate hatching and sparse mechanical halftone dots. No gradients, no painterly textures, no color, no labels, no dividing lines, no paper background. Top left: one tiny-read simple windblown pointed leaf, pale flat fill, black silhouette contour and single center vein, bold simple shape with no intricate hatching. Top right: a wide low atmospheric dust-storm wisp, approx 2.5:1 aspect ratio, diffuse stretched silhouette made of mostly open transparent gaps, faint sparse soft-gray screentone dither and thin horizontal broken ink ribbons, no closed outline or solid clump, dissolves into widely spaced tiny dots at the edges. Bottom left: large weird circular floating bubble, OPEN transparent center, uneven bold black outer rim with paired white specular arcs and little islands of gray mechanical screentone along the rim. Bottom right: one tiny-read graphite ash flake with jagged black contour, flat pale gray fill and one black fleck. All four sprites clearly isolated and fully within their own quadrant.

## Metaball ink presets

Use the dropdown to select an ink preset. **Show raw particles** disables the merge shader so you can see which layers make each shape. **Space** freezes a pose and **R** starts over.

| Preset | Settings to try |
| --- | --- |
| [Ink slash](ink_slash.tres) | Click to set the start of the slash. Compare **Stroke** rate and **Flecks** lifetime to control how solid the swipe looks and how long its trailing blobs survive. |
| [Globby ink line](ink_line.tres) | Change **Blur** and **Threshold** in **Merge** to control when the beads fuse and when gaps open. |
| [Floating ink](ink_updraft.tres) | Try less negative **Gravity** for a slower rise, then adjust **Wave Amplitude** and **Wind** to vary the drift. |
| [Dripping ink splat](ink_dripping_splat.tres) | Click to place the impact. Change **Runoff** drag for longer attached drips, or **Detached Drops** gravity and hang time for heavier drops that peel away. |

## Atmosphere studies

Pick one of these from the dropdown. Most share a ruin backdrop with a small doorway for scale. Orbiting ink uses the lighter stage so the ink reads clearly. Open each resource in the Inspector and expand **Layers** to tune it.

| Study | Experiment |
| --- | --- |
| [Counterflow rain](counterflow_rain.tres) | Compare the width, opacity, and direction of the two streak layers. Set the rising layer's rate and burst to zero to see how much depth the second layer adds. |
| [Newsprint fog](newsprint_fog.tres) | Toggle **Show raw particles** to see the cloud banks. Tune **Fog** noise scale for the size of openings and **Halftone** size for the grain. |
| [Orbiting residue](orbiting_residue.tres) | Drag the source. Compare each ribbon's **Life**, **Drift**, and signed **Orbit Speed**. Longer life leaves more of the path visible. |
| [Breathing ruin](breathing_ruin.tres) | Click near the floor to release the pulse. Adjust the ring's **Flatten** for perspective, **Radius Over** for the speed of the wave, and the dust layer's **At** to change when grit responds. |
| [Orbiting ink](orbiting_ink.tres) | Drag the center and watch the blobs keep rising from where they were released. Tune **Orbit Line** lifetime and width for the arc, and **Rising Blobs** rate and gravity for the wake. Toggle **Show raw particles** to compare with the merged edges. |
| [Darting ink](darting_ink.tres) | Watch the blob pause, stretch along its dash, and squash on arrival. Click to send it somewhere else. Tune **Dart Trail** lifetime and **Rising Blobs** gravity. The hold, dash time, and default waypoints live in [darting_blob.gd](darting_blob.gd). |

## Weapon studies

Choose **Needle strike**, **Ink bolt**, or **Pulse shell** from the dropdown. Click the stage to aim and fire. Each shot repeats at the same point after a short pause. Press **Space** to inspect the trail or impact mid-frame. The flight uses a preview-only moving host, and the trail and impact are separate FX resources.

| Study | Trail | Impact |
| --- | --- | --- |
| Needle strike | [Short ribbon and stray streaks](needle_trail.tres) | [Brief flash, sparks and delayed chips](needle_impact.tres). Try changing the spark arc to widen the kickback. |
| Ink bolt | [Thick ribbon and rising drops](ink_bolt_trail.tres) | [Metaball splat and falling runoff](ink_bolt_impact.tres). Toggle **Show raw particles** to see how the drops form the stain. |
| Pulse shell | [Wide comet trail and lingering wake](shell_trail.tres) | [Flash, pressure rings, fragments and smoke](shell_impact.tres). Change the echo's **At** to compare overlapping and clearly separated rings. |

## Flipbooks

Press **7** for the explosion puff, **8** for the ink splat, **9** for electrical crackle, or **0** for the explosion dome. Click to replay the effect at the cursor. Each clip loops with a short transparent gap so you can read the impact again.

Open [flipbooks.tres](flipbooks.tres) in Godot's SpriteFrames editor to compare how long each pose holds. Each clip uses four drawings and a transparent frame. The puff holds the smoke, the splat holds the settled ink, the electric arcs run quickly, and the dome holds its wide silhouette before breaking apart.

[flipbooks.png](flipbooks.png) was made with built-in ImageGen and packed into 320 × 320 cells. The generation prompt was:

> Production 2D video game VFX flipbook atlas, true transparent alpha. EXACT 4 columns by 4 rows in a SQUARE image; evenly spaced regular invisible grid; each object centered within its own cell with generous padding, nothing crosses a cell boundary. No lettering, no grids, no backgrounds. Read left to right in each row as four consecutive frames of a single effect. All art is original vintage black and white science-fiction manga ink: clean chunky contours, flat paper whites, ink blacks, sparse stipple, no gradients. Row 1: small comic explosion puff. Frame 1 a small sharp white starburst, frame 2 an expanding scalloped white smoke puff, frame 3 a larger open soft-smoke clump with bits flying, frame 4 a few tiny separated curling smoke wisps. Row 2: liquid black ink splat. Frame 1 a little black drop striking and spreading, frame 2 a star-shaped black splash with pointed fingers, frame 3 a broad black irregular splat with clearly separated flecks and a white highlight, frame 4 a low settled splat with a few dots. Row 3: white electrical discharge with narrow black contour so it reads on dark and light backgrounds. Frame 1 a short jagged white slash, frame 2 two bright branching jagged bolts, frame 3 a wide burst with several bold zigzag lightning branches, frame 4 a few isolated thin broken sparks. Row 4: enormous ground-level sci-fi blast dome with a flat horizontal base. Frame 1 tiny bright hemispherical cap at the ground, frame 2 growing bright white hemisphere with ground shock lines, frame 3 broad white dome with thick black edge and a flat black-and-white shock ring, frame 4 broad broken arc with dispersed black debris and fading ground shock lines. For row 4 anchor the floor of each dome near 75 percent of each cell height. Maintain strict equal square cells and generous empty space around each frame.
