# Plan: chained dungeon runs

Three milestones, **DR1 → DR2 → DR3**, built together on 2026-12-26. Drafted from a chat with Chris.

**How a run works:** clear a dungeon, its boss offers three random weapons and summons, you keep one, and you carry everything into the next, harder dungeon. Die, and the whole chain ends.

1. **Enter.** The way on is shut.
2. **Fight** through the fight rooms.
3. **Beat the boss.** It's the only thing that gives a weapon or summon.
4. **Take one, or none.** One you already hold stacks. If it's new and your slots are full, you choose what it replaces.
5. **Go on or leave.** One door leads to the next dungeon, the other goes home.

## Decided by Chris

- One dungeon is two fight rooms and a boss. More fight rooms later, so the number is a setting (`DungeonDef.fights`).
- The boss offers three completely random options and you keep one. No fixed mix of weapons and summons.
- Three weapon slots plus three summon slots. Copies share a slot.
- Summons share one level, the total held: 2 Bombs, 2 Ink bombs and 1 Drill launcher charge to 5.
- Picking a 4th kind opens a screen to choose what it replaces. Swapping is costly: the whole stack goes.
- Dying ends the chain. The next run starts fresh at dungeon 1. Your level stays.

## Assumed, easy to change

- Weapons stack like summons. Each extra copy fires 25% faster (`Tune.stack_fire_rate`).
- The three offers are different from each other, and legendaries are left out.
- Scrap stays when you die, relics are lost.
- Quitting keeps your loadout; you come back at the start of the dungeon you were in. After taking an offer, it's the start of the next one.
- What you give up in a swap stays on the ground until you leave the room.
- Leaving by the door home ends the run, and you keep the loadout out in the world.
- The eye boss has 0.4 of its health here (`DungeonBoss.health`), as it has three times the mid-boss's.

## Where things are

| What | Where |
|---|---|
| Settings: rooms, bosses, difficulty, offers, starting kit | `content/dungeon/dungeon.tres` (`defs/dungeon_def.gd`) |
| The chain: which dungeon and room, saving, leaving | `game/dungeon.gd` (autoload `Dungeon`) |
| Slots, stacks and swaps | `game/run.gd` |
| Inside a room: the wave or the boss, the doors, the offers | `areas/pieces/dungeon_room.gd`, `dungeon_door.gd`, `game/dungeon_offer.gd` |
| The replace screen | `ui/swap_screen.gd` (autoload `SwapScreen`) |
| The rooms | `areas/dungeon_hall.tscn`, `dungeon_shaft`, `dungeon_ribs`, `dungeon_boss` |
| The waves | `content/dungeon/hall.tres`, `shaft`, `ribs` |

**To add a fight room:** make an area with an entrance, a `DungeonRoom`, a `DungeonDoor` and a `WaveSpawner` (`autostart` off, a wave that isn't endless), list it in `content/world.tres`, and add its id to `fight_rooms`.

**Getting harder:** each dungeon adds 15% enemy and boss health and 2 more enemies at once, up to 34. The two bosses take turns. You heal fully after a boss; inside a dungeon your health carries from room to room.

## To be decided: stacking items

Chris wants items you can collect that stack and change things like bomb count and fire rate. Where they come from, how many you can hold and what else they change is open. Relics already stack and cover fire rate, damage, shot speed, charge speed and flying speed. Nothing changes bomb count yet.

## Not in this plan

- The start screen (Dungeon Run or Explore) and the build to share.
- Trimming the number of bombs. Until then most offers include one.
- Legendaries as rewards.
