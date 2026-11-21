"""The Ravine (eerie). Chris 2026-11-21: "sparkle eerie - sparkle start bad, keep the eerie as its own arrangement".
The ravine and the eerie end of mix_sparkle_eerie (its v2 bars 25-40) as a loop of their own, with a third section.

116 BPM, G minor. a: the ravine's edge: Gm-Dm/F-Eb-Cm, a cold pad, a few off-beat plucks, the hook worn (wobbling
like old tape) and snipped, an 808 at half time thinning out, the kingfisher's one slow fall. b: down in the ravine: a
G drone, the cold pad with an Ab rubbing, three far notes of the hook, the last one wrong. c: deeper: the drone alone
with the pad, the kingfisher's fall slower still and fainter, two far notes, the edge's Gm coming back into the seam.
24 bars (50 s), loops from bar 1. Run: python compose.py"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from _common import CONFIG, association, hold_common, words  # noqa: E402
from musiclib.builder import Song, pitch_of  # noqa: E402
from musiclib.voicing import voice_lead  # noqa: E402
from musiclib import expression  # noqa: E402

SEED = words(HERE)['seed']
song = Song('The Ravine (eerie)', bars=24, tempo=116.0, meter=(4, 4), tail_seconds=12, config=CONFIG)
song.section('a', 8, intent='the edge: the worn hook snipped by the shears, the beat thinning out, the kingfisher falls')
song.section('b', 8, intent='down in the ravine: a G drone, a cold pad, an Ab rubbing; three far notes of the hook')
song.section('c', 8, intent='deeper: the drone and the pad alone, the fall slower and fainter, two far notes')

PROG = ['Gm', 'Dm/F', 'Eb', 'Cm'] * 2 + ['Gm'] * 16
for i, sym in enumerate(PROG):
    if i == 0 or sym != PROG[i - 1]:
        song.harmony(1 + i, 1, sym)
ROOT = {'Gm': 'G1', 'Eb': 'Eb2', 'Cm': 'C2', 'Dm/F': 'F1'}

pluck = song.part('pluck', 'harmony', engine='surge', surge={'preset': 'factory/plucks/fluortant'}, keys=('G3', 'C6'),
                  mix={'level_dbfs': -27, 'reverb_db': -12, 'pan': -0.25})
kingfisher = song.part('kingfisher', 'texture', engine='surge', surge={'preset': 'luna/bells/taco_bell'}, keys=('C5', 'C8'),
                       mix={'level_dbfs': -26, 'reverb_db': -8, 'pan': 0.45, 'space': 'hall'})
worn = song.part('worn', 'melody', engine='surge', surge={'preset': 'kyurumi/leads/road_to_ascend'}, keys=('D4', 'F6'),
                 mix={'level_dbfs': -15, 'reverb_db': -8, 'space': 'hall', 'lowpass': 3000,
                      'wow_flutter': {'wow_cents': 40, 'wow_hz': 0.35, 'flutter_cents': 6, 'flutter_hz': 6}})
bass = song.part('bass', 'bass', engine='surge', surge={'preset': 'cybersoda/basses/emulation'}, keys=('E1', 'E3'),
                 mix={'level_dbfs': -23, 'reverb_db': None})
crisp = song.part('crisp', 'harmony', engine='surge', surge={'preset': 'tnmg/pads/cryo_chamber'}, keys=('C3', 'C6'),
                  mix={'level_dbfs': -27, 'reverb_db': -8, 'space': 'hall'})
drone = song.part('drone', 'texture', engine='surge', surge={'preset': 'bluelight/pads/bad_news'}, keys=('C1', 'C4'),
                  mix={'level_dbfs': -24, 'reverb_db': -12, 'lowpass': 1800})
drums = song.part('drums', 'drums', engine='drum_synth', drums=True, kit={'style': '808'},
                  mix={'level_dbfs': -19, 'reverb_db': -16})

# ---- the cold pad and the drone ----
hold_common(crisp, voice_lead(PROG[:8], voices=3, low=55, high=70), 4, 58)
crisp.chord(9, 1, ['D4', 'G4', 'Bb4'], 16, velocity=58)
crisp.chord(13, 1, ['D4', 'G4', 'Ab4'], 16, velocity=56)    # the Ab rubs on the G
crisp.chord(17, 1, ['D4', 'G4', 'Bb4'], 12, velocity=52)
crisp.chord(20, 1, ['D4', 'G4', 'Ab4'], 12, velocity=50)
drone.note(5, 1, 'G1', 80, velocity=66)
drone.note(9, 1, 'G2', 64, velocity=58)

# ---- the worn hook: the first draft's hook in G minor, every other note snipped, then three and two far notes ----
HOOK = [
    (1, 1, 'D5', .5), (1, 1.5, 'G5', .5), (1, 2, 'Bb5', 1), (1, 3, 'A5', .5), (1, 3.5, 'G5', .5), (1, 4, 'D6', 1),
    (2, 1, 'F5', 1.5), (2, 2.5, 'A5', .5), (2, 3, 'D6', 1), (2, 4, 'A5', 1),
    (3, 1, 'G5', .5), (3, 1.5, 'Bb5', .5), (3, 2, 'Eb6', 1), (3, 3, 'D6', .5), (3, 3.5, 'Bb5', .5), (3, 4, 'G5', 1),
    (4, 1, 'Eb5', 1.5), (4, 2.5, 'G5', .5), (4, 3, 'C6', 1), (4, 4, 'G5', 1),
]
for start in (1, 5):
    for k, (bar, beat, p, n) in enumerate(HOOK):
        if k % 2:
            continue
        worn.note(start + bar - 1, beat, p, n * 1.5 if beat < 4 else n, velocity=(84 if start == 1 else 72) - k)
for bar, beat, p, n in [(10, 1, 'D5', 2), (10, 3, 'G5', 2), (11, 1, 'Bb5', 4),
                        (14, 1, 'D5', 2), (14, 3, 'G5', 2), (15, 1, 'Ab5', 4),      # far off, the last one wrong
                        (19, 1, 'D5', 3), (22, 1, 'G5', 4)]:                       # deeper: two notes
    worn.note(bar, beat, p, n, velocity=62 if bar < 17 else 54)

# ---- the edge: off-beat plucks, the bass, the 808 thinning; the kingfisher's fall ----
for i, v in enumerate(voice_lead(PROG[:4], voices=3, low=55, high=74)):
    for beat in (1.5, 2.5, 3.5, 4.5):
        pluck.chord(1 + i, beat, v, 0.4, velocity=62 - 2 * i)
for i, sym in enumerate(PROG[:8]):
    bass.note(1 + i, 1, ROOT[sym], 4, velocity=72 - 3 * i)
for bar in range(1, 5):
    drums.note(bar, 1, 36, 1, velocity=100 - 4 * (bar - 1))
    drums.note(bar, 3, 39, 1, velocity=90 - 5 * (bar - 1))
FALL = ['D7', 'Bb6', 'A6', 'G6', 'F6', 'D6', 'C6', 'Bb5']
for k, p in enumerate(FALL):
    kingfisher.note(4, 1 + 0.5 * k, p, 0.5, velocity=64 - 3 * k)
for k, p in enumerate(FALL):     # c: the same fall at half the speed, fainter
    kingfisher.note(18 + k // 4, 1 + (k % 4), p, 1, velocity=52 - 3 * k)

song.project['association'] = association(HERE, (
    'At the bottom of a crisp morning walk, the path ends at a ravine. At its edge the kingfisher stops singing and '
    'falls once, slowly, past the girl with the braid. Someone down there is snipping with shears; a grater scrapes; '
    'the song she was humming comes back worn, with notes cut out, and the last one wrong. A figure in the dark nods.'), [
    {'level': 'form', 'what': 'the edge, the ravine, deeper: the beat thins to nothing in four bars, then only the '
     'drone, the pad and far notes of the hook', 'where': 'all'},
    {'level': 'harmony', 'what': 'G minor (Gm, Dm/F, Eb, Cm), then a G drone with the pad\'s Ab rubbing on it; the last '
     'far note of the hook is the wrong one (Ab for Bb)', 'where': 'all'},
    {'level': 'melody', 'what': 'the shears: every other note of the hook cut out; the hook worn, wobbling like old tape',
     'where': 'worn'},
    {'level': 'sounds', 'what': 'the kingfisher: one slow bell fall at the edge, slower and fainter deeper down; crisp: '
     'a cold pad', 'where': 'kingfisher, crisp'},
])
song.project['style'] = {'primary': 'horror/drone-dread', 'borrow': {'timbre': 'electronic/ambient'}}
song.project['plan'] = {
    'identity': 'a worn, snipped G minor hook over a cold pad, sinking into a G drone with an Ab rubbing on it',
    'high_point': {'section': 'b', 'means': 'the wrong far note (Ab5) over the Ab in the pad, bar 15'},
    'sections': [
        {'section': 'a', 'sounds': ['pluck', 'kingfisher', 'worn', 'bass', 'crisp', 'drone', 'drums'], 'leads': 'worn'},
        {'section': 'b', 'sounds': ['worn', 'crisp', 'drone'], 'leads': 'worn', 'differs': 'the drone and three far notes'},
        {'section': 'c', 'sounds': ['worn', 'crisp', 'drone', 'kingfisher'], 'leads': 'worn',
         'differs': 'deeper: the slow fall, two far notes'},
    ],
}
song.project['loop'] = {'start_bar': 0}
song.project['mix']['target_lufs'] = -18
song.project['decisions'] = [
    'loop_seam.pitch: the pad\'s Ab at the end rises a half step to the Bb of the edge\'s Gm at the seam',
    'outside_chord.melody: the Ab is the wrong note on purpose, the hook remembered wrong in the dark',
    "outside_chord.accompaniment: the cold pad's Ab rubs on the G drone, meant (horror/drone-dread)",
    'stiffness:pluck: four bars of off-beat stabs at the edge, thinning; the block is the sound',
    'low_intervals: the drone is a low-passed rumble under the bass, meant',
    'loop_seam.timbre: the beat and the plucks come back at the edge on each repeat; the walk reaches the ravine again',
]

expression.apply(song.project, {'drums': None, 'kingfisher': None, 'pluck': None, 'drone': None}, seed=SEED, drift='time')
song.save(HERE / 'song.json')
