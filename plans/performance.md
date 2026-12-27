# Plan: performance pass (steady 120 FPS)

Order: **later**, not urgent. Before release, or sooner if fast motion at 120 FPS starts to matter. Noted 2026-11-24.

**Before you start:** read `AGENTS.md` (coding rules) and this file. Write one `NOTES.md` entry and make one git commit. Stop for review at the end.

**Done 2026-12-27:** slowdowns in busy fights, which were the CPU (everything redrawn every physics tick, effects stepped every tick): see `NOTES.md`, "Busy fights: slowdowns". The fullscreen 120 FPS goal below is still open.

## Why

Fullscreen on macOS jittered while moving; windowed (maximised or any size) was smooth. Tests on 2026-11-24:
- Not the day/night clock (`Area.time` fixed and `Tune.day_minutes` 0: no change), not the art (rail with many images and town with only a backdrop and polygons felt the same).
- Native fullscreen (`mode=3`), exclusive fullscreen (`mode=4`) and a borderless window filling the screen all jittered. Anything covering the whole screen did; anything smaller didn't.
- **Max FPS 60: smooth in fullscreen. Max FPS 120: jitter.**

The cause: the game can't quite hold 120. L1b measured rail at 105–112 FPS uncapped (1920×1117). In a window, macOS's compositor hides the occasional late frame; in fullscreen, a frame that misses its 120 Hz slot shows the previous frame twice, which reads as jitter. At 60 every frame is on time.

**Later finding (2026-11-24, the hitch log and the Profiler):** the CPU isn't the limit: frame time 6.0 ms, script 1.2 ms at 60 FPS. Most remaining "hitches" are 25 ms frames, one 120 Hz refresh late: a 60 FPS cap on a 120 Hz screen. So the limit for 120 is likely the GPU drawing at full Retina resolution. See `NOTES.md` (hitch logger) for the tests.

**Decided 2026-11-24: `application/run/max_fps=60` for now** (set in `project.godot`). Physics stays at 120 ticks with interpolation on, so controls and collisions are unchanged; only drawing is capped.

## The goal

A steady 130+ FPS uncapped on rail (headroom over 120), so the cap can go to 120 without jitter in fullscreen.

## The work

- **Measure first, change second.** Profile rail and town with the editor's Profiler and Monitors (frame time, draw calls, items drawn). Add an FPS and frame-time readout (and `DisplayServer.screen_get_refresh_rate()`) to the F1 debug HUD. Record the numbers before and after each change in `NOTES.md`.
- **Likely costs to check** (in this order, but go by the profile):
  - The **play-layer material** (L1): the depth shader on the player, enemies and pieces stops Godot batching them into one draw, and `node_added` checks every new node. Compare draw calls with the light neutral vs lit.
  - The **depth shader on every layer:** light step, line key, gradient textures, and sun rims (`sun_rims` near reads neighbouring pixels). Skip work where it can't matter (`lit` off when neutral already; check the same for haze 0 and sun 0).
  - The **full-screen halftone** and other screen shaders.
  - **Gradient textures:** `AtmosphereDef.mix` makes a new `Gradient` per look, so `texture_of`'s cache never hits and a new `GradientTexture1D` is built at each clock step (`TIME_STEP`). Not the cause of the jitter (it's the same with the clock stopped), but wasteful: pass gradients as small colour arrays, or update one texture in place.
  - **`mix()` by reflection** (`get_property_list()` on every call): list the fields once.
  - **Scene images:** the first batch is large and unoptimised (fine for now; it mostly runs smoothly). Check their import settings: **mipmaps on** for layer art that's drawn smaller than its image (far parallax layers), so the GPU doesn't read the full image to draw it small (also stops shimmer); size images to the largest they're shown; try **VRAM Compressed** on one big backdrop and compare the ink lines before using it more widely. Large images also lengthen area loads (one area change freed 23.7 MB of video memory).
  - **Base resolution and stretch mode:** the base moved from 1280×720 to 1920×1080 (talk screen commit `659acd4`). With stretch mode `canvas_items` the game draws at the window's real size either way, so that didn't change the drawing cost. Stretch mode `viewport` draws at the base size and scales up: far fewer pixels on a Retina screen (softer halftone dots; judge the look).
- Fix what the profile shows, re-measure, repeat until the goal is met.

## Done when

Rail and town hold 130+ FPS uncapped on this Mac, and fullscreen at Max FPS 120 is smooth while moving. Then decide the default cap (60 or 120), and whether players get a 60 / 120 / uncapped setting in the pause menu (default 60). **Stop for review.**

## Not in this (on purpose)

Changing the look to save time, lowering the base resolution, a settings menu (only the decision about one).
