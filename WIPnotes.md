ongoing trains of thought
- note, i turned a waterfall 90 degress, it will make a greate weapon or super effect, or boss attack
- next up, clean up levels, 
- set up skyway, hollowearth, and a few biomes (
  - ocean - no backdrop, test clouds and starry night.
  - jungle
  - cliffs 
  - lava cave
  - oil cave
  - mushroom valley- valley of the look
  - desert - dry, gusts of wind and dust, sand storm? 

in space upper atmosphere, should terrain be influenced by shots? slight rotation, no fast movements
- oil shimmering effect
- screen space space/dimensional effect on a halftone metablob. dripping maybes

- quake needs clouds removed
- no debris for bombs, or lessen chance of debris, tbd what might trigger debris
- level flag for whether there should be debris? example space level?
- ink xp tracking off.
- rp-texture error still triggereing
- remove level? - less health, build in regeneration
- no joypad confirm/enter for menus

- taken! copy taken effect, reuse enemies with cool effect
- workshop, place to build and scratch ui development itch
- combat, focus on either shooting enemies or swarming enemies, not both simultaneously
- [world] moving npc, drifting through level, stops to chat
- [world] categorize spaces as peaceful() no shooting or special, punch ok), hazardous (small amounts of enemy, npc allowed), or combat (no npcs)

- music-each faction can have a music vibe/genre and align visuals;
  - pop elctronic dance
  - doom metal
  - thrash metal
  - castlevania
  - drone electronic

- ditch 2 person npc screen, just the npc facing us

- drill spears need to be more like old drill launcher. bring back plain drill

- boost, include chance to dodge, invulnerable, cooldown when in hazardous or combat scenes?

- alfie requests:
  THE ??? Scythe has long range, 50% to have tentidrills to come out of the ground, has icicle(no damage), super mario noises, and the scythe is glowing purple, multiplies scrap(money) looks frozen
  THE FROST SCEPTER also causes freezing. Next THE BURNING MACE causes burn it look like A strong spiked mace with green flames also looks really cool. My last idea is THE HONEY AXE causes bees to spawn 35% chance to spawn a big red bee and looks goopy and yellow. Those are my ideas ask me for more:).

Drifting through the world…
Roller girl hands in hoody
Scooter delivery guy
Lime scooter
Isuzu work truck full of plants, on back of some sort of beast

Entity ideas/behaviours
Chain based snake dragon things
Jelly fish
Chomp, chained in place

The sixiven hive mind goblin gnomes with too much energy, trouble focusing. Their goals are unknown

Brute get guitars and speakers

Garg (of the oil) of the stone men, oil dealer, when ink bleeds from the black into this dimension it forms a crude black oil, beloved by the heavy for their war machines, the brute for their engine burners and bbq seasoning, other races tbd.

Pangea 7 of ??! 300-500 millions years ago give or take a week



scene depth

- we will need more layers, we should shift to a naming convention based system, play layer is 0, layers going back might be -100 -300 -700 -1000, foreground layrs might be 200 300 600. so we have granular control.
-we ditch sky/inked/atmosphere, whatever we had before. all we need is foreground depth color (darker color if needed) and background depth color (light atmospheric color), then maybe an influence/strength slider for each, 1-100, almost percentage based, so bg depth 100 means any sprites at maybe -1000, are 100% color, everything in between can be liner for now, ramp in future.
- we dont need sky bench, this should all be easily accessible in scenes. it can still be called atmosphere, im sure it will evolve.
- no pattern fills or advanced features needed yet. something like a halftone gradient overlay would be per sprite/object, not universal atmosphere



testing notes:
- ink still tracks crazy sometimes
- terrain. player behind play sprites
- polygon collision for all terrain, need prefab terrain library instead of droping sprites in levels
- chris - draw some more interesting vector shapes, clouds, bursts, etc
- chris - draw effects vectors - fire lightning, ink splats,
- figure out how to experiment with noise/gradient/halftones, more texture (cloudy)
