# The Workshop: plan

Draft 1, 2026-11-20. A place to build enemies, test weapons and edit effects, and the place where the tools' UI gets to be fun (`WIPnotes.md`: "workshop, place to build and scratch ui development itch"). Milestones are **WS0–WS7** in `PLAN.md`; this file holds the reasoning and the detail. Chris's Studio feedback from 2026-11-16 (Library, Layers and Poses, Edit and Live tabs, no boxes inside boxes) carries over wherever it fits.

---

## 1. What the code says

- **Rigs need custom UI the most.** `Rig` (`game/rig.gd`) keeps `poses`, `motions`, `aims` and `sets` as untyped Dictionaries, which Godot's inspector shows as raw key/value trees. Godot's own Skeleton2D tools don't know about our parts, chains, sockets or looseness.
- **Effects can preview in the editor.** `Fx` (`game/fx.gd`) only reaches into the game for hitstop (`Combat.current`, `Tune.hitstop`, around line 201). With a guard there, it can run as a `@tool` node. Rigs already show their rest pose in the editor.
- **Weapons and enemies need the game running.** Brains, bullets, relics and statuses depend on `Combat` and the autoloads (`Tune`, `Events`, `Run`, `Progress`), which aren't there in the editor. Running that simulation in the editor risks crashing it or saving bad state.
- **The defs already edit well in the inspector** (groups, `_validate_property` hiding, every number at 0 means off). The Workshop doesn't rebuild forms; it adds what's visual and live.

## 2. The options

| | Where it lives | Good | Bad |
|---|---|---|---|
| A. Editor tab only | A Workshop main screen next to World | Direct file editing, undo | Combat can't run in the editor: no live weapon or enemy testing |
| B. In-game only | The playground grown into a full app | The real game, full UI freedom | A separate window; no Godot inspector or undo; every form rebuilt |
| **C. Hybrid (chosen, pending WS0)** | A Workshop tab to build in, plus a Live scene it drives | Each half does what it's good at | Needs a link between the two |

### How C works

- **The Workshop tab** (`addons/workshop/`, a main-screen plugin like `addons/world_editor`) is for building:
  - a **Library** column: Weapons, Projectiles, Heavies, Enemies, Rigs, Effects, Statuses, Relics, Waves; each section collapses on its own
  - opening an item opens its **workspace** (no mode switching); single click previews, double click or an edit pins (the Studio preview-tab rule)
  - custom workspaces for rigs, effects and projectile shapes, with previews in the editor
  - Godot's inspector for plain fields (embedded in the tab if `EditorInspector` allows it, else the main Inspector dock via `EditorInterface.edit_resource`)
- **Live** (renamed **Demo** in WS-R1: `tools/workshop/demo.tscn`) is a Workshop scene that grows out of the playground:
  - the tab launches it with `EditorInterface.play_custom_scene` into Godot's embedded Game view
  - the tab sends commands through an `EditorDebuggerPlugin` ↔ `EngineDebugger` message channel: spawn this enemy, set the loadout, play this effect, pause, step, time scale; Live sends back readouts (DPS, kills, procs, frame time)
  - saved `.tres` files hot-reload in Live as they do in the playground today
- **Edit and Live** are the old Studio tabs: Edit is the editor side, Live is the running game, and one button swaps between them.

## 3. The workspaces

### Weapons (the bench)
The playground's final form (T6: spawn tool).
- **Readouts:** DPS, time to kill, shots and procs per relic, frame time.
- **Controls:** charge slider (tap, half, full), Surge on or off, stack count, auto-fire, relics with counts, heavy.
- **Trajectory overlays** (`tools/playground/trajectory.gd`).
- **Projectile shape editor:** draw `ProjectileDef.look` by dragging points (today it's a raw `PackedVector2Array`), with the colour, tail and spin shown as you go.

### Effects
- **Layers as timeline tracks:** each `EffectLayer` is a bar from `at` to `at + duration`, coloured by kind (emitter, shape, ribbon, feel, shader). Drag to retime; click to inspect.
- **A looping preview in the tab**, over any room backdrop (or plain ink, or cream).
- **The caller's settings as sliders:** power, count, direction, colour, radius; a moving host for ribbons and rate-by-speed emitters.
- **Quick tests:** play it as a hit, at a muzzle, as a blast; send it to Live to see it in a fight.
- **Reminder in the panel:** effects must work on the Compatibility renderer; check a web export for new shader layers.

### Enemies
- **In the editor:** the look or rig, with `radius`, `bite_reach` and the brain's `sight` drawn as rings you can drag.
- **In Live:** spawn 1, 5 or 20; brains on or off; a **trace** that draws paths, the brain's state (`e.state`) and tells; time to kill against the current loadout; elite toggle.
- **"Send to wave":** open a `WaveDef` with this enemy added to an entry.

### Rigs (the big fun one)
- **Layers panel:** the rig's parts; drag to reorder (z) and re-parent; visible and lock toggles; add and remove.
- **Poses list:** pick a pose, scrub between two.
- **Edit tab:** pivots, aim limits drawn as wedges, sockets, sets (pick an option to see it).
- **Live tab:** looseness, chains, motions, wind and hit tests, play speed, a target to aim at.
- **On-canvas handles:** drag a pivot, rotate a part, drag an aim's limits.
- **Edits go through the scene open in the editor** (`EditorInterface.open_scene_from_path`, then `EditorUndoRedoManager` on the edited scene), never by rewriting the `.tscn` on disk. That avoids the overwrite problem in `AGENTS.md` and gives undo for free.

## 4. Look and feel

- Dark, the effect yellow as the accent, Tabler-style icons on our own buttons only (section 8 of `godot-transition.md`).
- No bordered boxes inside sections unless the section holds several items.
- Panels resize and remember their size; side columns collapse.
- WS7 is the fun pass on the tools themselves: ink-wash transitions between workspaces, halftone hover states, the Surge palette flip on the Live button. Kept for last on purpose.

## 5. Rules

- Everything in `AGENTS.md` holds (4.7 APIs, typed GDScript, text resources, one commit per milestone, stop after each).
- **`@tool` code must never crash or hang the editor.** Guard every reach into the game (`Combat.current`, autoloads) with `Engine.is_editor_hint()`. Keep previews in their own `SubViewport`.
- **The Workshop never writes a file that is open in the editor** (the World tab's rule). Rigs are edited through the open scene instead.
- **The test for each milestone:** does it make the next tuning session faster? Tool-building is where this project has slipped before (`godot-transition.md` section 9).
- Rules that matter stay static and tested (as in the World editor's tests).

## 6. Milestones

See `PLAN.md`, section WS. Order: weapons first (tuning the combat kit is the current phase), effects next (feel), then enemies, then rigs (biggest). WS5 and WS6 can move up after WS1 if Chris wants the fun one first.

## 7. Open questions

- Does the embedded Game view plus the debugger channel feel good enough for Live, or does Live run floating beside the editor? (WS0.)
- Embedded inspector in the tab, or the main Inspector dock? (WS0.)
- Does the playground (`tools/playground/`) go away once Live covers it, or stay as the quick F6 bench?
- **A/B** (two players side by side with two versions of a weapon, or two stack counts, each firing at its own dummy row; version B a temporary copy of the `.tres` outside `content/`): built in WS2, removed in WS-R1, too confusing; revisit once the main editor UI settles.
