# Particle lab

Open `particle_lab.tscn` in Godot and press **F6**. Pick a demo or press **1–6**. Drag inside the preview to move the source. The Wind slider changes direction across zero. **Space** pauses and **R** restarts the selected demo at its original position.

Each demo is an `EffectDef` played by the game's `Fx` node. Open its `.tres` in the Inspector and expand **Layers** to see what drives it. Save changes and rerun the lab to compare.

| Demo | Settings to try |
| --- | --- |
| [Drifting motes](motes.tres) | Change **Flow Strength** or **Wave Amplitude** in the dot layer. The second layer adds occasional glints. |
| [Ashfall](ashfall.tres) | Compare **Gravity**, **Drag**, and **Spin**. Gravity moves the specks down and drag damps their velocity. |
| [Atmospheric dust storm](dust_clouds.tres) | Change **Alpha** or **Size Plus**. Wide, translucent halftone bands overlap across the stage and drift with the wind. |
| [Odd bubbles](odd_bubbles.tres) | Vary **Size Plus** and **Wave Amplitude** to change size variation and sideways wobble. |
| [Windblown leaves](leaves.tres) | Set **Wind** to zero in the layer and move the lab slider. Add wind back to see how much of the motion comes from gusts. |
| [Ink stream](ink_stream.tres) | Toggle **Show raw drips** in the lab. The metaball stage joins overlapping droplets and the outline gives the resulting mass an edge. Try changing **Threshold** in the metaball parameters. |

The four PNGs are transparent sprite textures cropped from a sheet made with built-in ImageGen. Animation comes from the effect settings, including lifetime curves, spin, and waves.

> A game VFX sprite atlas with true transparent alpha background, 2x2 evenly spaced quadrants, each isolated sprite centered with large transparent gutter. Visual style: monochrome 1980s black-and-white vintage science-fiction manga comics, crisp black pen ink, flat off-white and cool-gray spot fills, deliberate hatching and sparse mechanical halftone dots. No gradients, no painterly textures, no color, no labels, no dividing lines, no paper background. Top left: one tiny-read simple windblown pointed leaf, pale flat fill, black silhouette contour and single center vein, bold simple shape with no intricate hatching. Top right: a wide low atmospheric dust-storm wisp, approx 2.5:1 aspect ratio, diffuse stretched silhouette made of mostly open transparent gaps, faint sparse soft-gray screentone dither and thin horizontal broken ink ribbons, no closed outline or solid clump, dissolves into widely spaced tiny dots at the edges. Bottom left: large weird circular floating bubble, OPEN transparent center, uneven bold black outer rim with paired white specular arcs and little islands of gray mechanical screentone along the rim. Bottom right: one tiny-read graphite ash flake with jagged black contour, flat pale gray fill and one black fleck. All four sprites clearly isolated and fully within their own quadrant.
