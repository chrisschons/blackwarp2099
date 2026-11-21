"""The Kingfisher and the Ravine (mix 6: sparkle pop into eerie ambient). Third music pass, Chris 2026-11-21.

116 BPM. a: sparkle pop in G major on an 808, bright plucks, a kingfisher darting in bell runs, the hook. b: the hook
braided with a lower line; the path darkens (Eb, Cm). c: the ravine: G minor, the hook on a worn, wobbling copy of the
lead with notes snipped out, the beat thinning to nothing. d: eerie, a G drone with a cold pad and an Ab rubbing on it,
three far-off notes of the hook ending on the wrong one. 32 bars (66 s), loops from bar 1. Run: python compose.py"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from _common import CONFIG, association, hold_common, words  # noqa: E402
from musiclib.builder import Song, pitch_of  # noqa: E402
from musiclib.voicing import voice_lead  # noqa: E402
from musiclib import expression  # noqa: E402

SEED = words(HERE)['seed']
song = Song('The Kingfisher and the Ravine (sparkle pop into eerie)', bars=32, tempo=116.0, meter=(4, 4),
            tail_seconds=12, config=CONFIG)
song.section('a', 8, intent='the meadow: sparkle pop in G, pollen plucks, the kingfisher\'s bell runs, the hook')
song.section('b', 8, intent='the braid: the hook with a lower line woven round it; the path darkens through Eb and Cm')
song.section('c', 8, intent='the ravine\'s edge: G minor, the hook worn and snipped by the shears, the beat thinning out')
song.section('d', 8, intent='down in the ravine: a G drone, a cold pad, an Ab rubbing; three far notes of the hook')

PROG = (['G', 'D/F#', 'Em', 'C'] * 3 + ['G', 'D', 'Eb', 'Cm'] + ['Gm', 'Dm/F', 'Eb', 'Cm'] * 2 + ['Gm'] * 8)
for i, sym in enumerate(PROG):
    if i == 0 or sym != PROG[i - 1]:
        song.harmony(1 + i, 1, sym)
ROOT = {'G': 'G1', 'D/F#': 'F#1', 'Em': 'E1', 'C': 'C2', 'D': 'D2', 'Eb': 'Eb2', 'Cm': 'C2', 'Gm': 'G1', 'Dm/F': 'F1'}

pluck = song.part('pluck', 'harmony', engine='surge', surge={'preset': 'factory/plucks/fluortant'}, keys=('G3', 'C6'),
                  mix={'level_dbfs': -25, 'reverb_db': -16, 'pan': -0.25})
kingfisher = song.part('kingfisher', 'texture', engine='surge', surge={'preset': 'luna/bells/taco_bell'}, keys=('C5', 'C8'),
                       mix={'level_dbfs': -26, 'reverb_db': -12, 'pan': 0.45})
lead = song.part('lead', 'melody', engine='surge', surge={'preset': 'kyurumi/leads/road_to_ascend'}, keys=('D4', 'F6'),
                 mix={'level_dbfs': -17, 'reverb_db': -14,
                      'delay': {'beats': 0.75, 'feedback': 0.25, 'send_db': -18, 'ping_pong': True, 'highpass': 500}})
worn = song.part('worn', 'melody', engine='surge', surge={'preset': 'kyurumi/leads/road_to_ascend'}, keys=('D4', 'F6'),
                 mix={'level_dbfs': -14, 'reverb_db': -8, 'space': 'hall', 'lowpass': 3000,
                      'wow_flutter': {'wow_cents': 40, 'wow_hz': 0.35, 'flutter_cents': 6, 'flutter_hz': 6}})
braid = song.part('braid', 'harmony', engine='surge', surge={'preset': 'john_valentine/winds/folky_high_pipe'},
                  keys=('D4', 'D6'), mix={'level_dbfs': -24, 'reverb_db': -14, 'pan': 0.3})
bass = song.part('bass', 'bass', engine='surge', surge={'preset': 'cybersoda/basses/emulation'}, keys=('E1', 'E3'),
                 mix={'level_dbfs': -20, 'reverb_db': None})
crisp = song.part('crisp', 'harmony', engine='surge', surge={'preset': 'tnmg/pads/cryo_chamber'}, keys=('C3', 'C6'),
                  mix={'level_dbfs': -29, 'reverb_db': -8, 'space': 'hall'})
drone = song.part('drone', 'texture', engine='surge', surge={'preset': 'bluelight/pads/bad_news'}, keys=('C1', 'C4'),
                  mix={'level_dbfs': -25, 'reverb_db': -12, 'lowpass': 1800})
drums = song.part('drums', 'drums', engine='drum_synth', drums=True, kit={'style': '808'},
                  mix={'level_dbfs': -18, 'reverb_db': -20})

# ---- the hook ----
HOOK = [
    (1, 1, 'D5', .5), (1, 1.5, 'G5', .5), (1, 2, 'B5', 1), (1, 3, 'A5', .5), (1, 3.5, 'G5', .5), (1, 4, 'D6', 1),
    (2, 1, 'F#5', 1.5), (2, 2.5, 'A5', .5), (2, 3, 'D6', 1), (2, 4, 'A5', 1),
    (3, 1, 'G5', .5), (3, 1.5, 'B5', .5), (3, 2, 'E6', 1), (3, 3, 'D6', .5), (3, 3.5, 'B5', .5), (3, 4, 'G5', 1),
    (4, 1, 'E5', 1.5), (4, 2.5, 'G5', .5), (4, 3, 'C6', 1), (4, 4, 'G5', 1),
]
DARK = [  # b's last two bars over Eb and Cm
    (3, 1, 'G5', .5), (3, 1.5, 'Bb5', .5), (3, 2, 'Eb6', 1), (3, 3, 'D6', .5), (3, 3.5, 'Bb5', .5), (3, 4, 'G5', 1),
    (4, 1, 'Eb5', 1.5), (4, 2.5, 'G5', .5), (4, 3, 'C6', 1), (4, 4, 'G5', 1),
]
written = {}
for start in (1, 5, 9, 13):
    phrase = HOOK if start != 13 else HOOK[:10] + DARK
    for bar, beat, p, n in phrase:
        b = start + bar - 1
        lead.note(b, beat, p, n, velocity=(90 if start < 9 else 96) + (6 if beat == 1 else 0))
        written.setdefault(b, []).append(pitch_of(p, 'lead'))

MINOR = {'B5': 'Bb5', 'E6': 'Eb6', 'F#5': 'F5', 'E5': 'Eb5'}
for start in (17, 21):  # the shears: the hook in G minor on the worn lead, every other note snipped
    for k, (bar, beat, p, n) in enumerate(HOOK):
        if k % 2:
            continue
        worn.note(start + bar - 1, beat, MINOR.get(p, p), n * 1.5 if beat < 4 else n,
                  velocity=(84 if start == 17 else 72) - k)
for bar, beat, p, n in [(26, 1, 'D5', 2), (26, 3, 'G5', 2), (27, 1, 'Bb5', 4),
                        (30, 1, 'D5', 2), (30, 3, 'G5', 2), (31, 1, 'Ab5', 4)]:  # far off, the last one wrong
    worn.note(bar, beat, p, n, velocity=62)

# ---- the braid: a lower line of half notes, woven under the hook in b ----
BRAID = {'G': ('B4', 'D5'), 'D/F#': ('A4', 'F#4'), 'Em': ('G4', 'B4'), 'C': ('E4', 'G4'), 'D': ('A4', 'F#4'),
         'Eb': ('G4', 'Bb4'), 'Cm': ('Eb4', 'G4')}
for bar in range(9, 17):
    lo, hi = BRAID[PROG[bar - 1]]
    braid.note(bar, 1, hi if bar % 2 else lo, 2, velocity=72)
    braid.note(bar, 3, lo if bar % 2 else hi, 2, velocity=66)

# ---- pollen plucks: off-beat chord stabs through a, b and the first half of c ----
pv = voice_lead(PROG[:20], voices=3, low=55, high=74,
                against=[written.get(1 + i, []) for i in range(20)],
                ceilings=[max(min(written[1 + i]) - 2, 66) if written.get(1 + i) else 74 for i in range(20)])
for i, v in enumerate(pv):
    bar = 1 + i
    for beat in (1.5, 2.5, 3.5, 4.5):
        pluck.chord(bar, beat, v, 0.4, velocity=(76 if beat == 1.5 else 66) - (10 if bar > 16 else 0))

# ---- the kingfisher: a darting bell run at the end of each phrase in a and b; one slow fall in c ----
RUN = ['G6', 'A6', 'B6', 'D7', 'E7', 'D7', 'B6', 'G7']
for bar in (4, 8, 12):
    for k, p in enumerate(RUN):
        kingfisher.note(bar, 3 + 0.25 * k, p, 0.25, velocity=70 + 2 * k)
for k, p in enumerate(['D7', 'Bb6', 'A6', 'G6', 'F6', 'D6', 'C6', 'Bb5']):
    kingfisher.note(20, 1 + 0.5 * k, p, 0.5, velocity=64 - 3 * k)

# ---- bass ----
for i, sym in enumerate(PROG[:24]):
    bar, r = 1 + i, ROOT[sym]
    if bar <= 16:
        for beat, n in ((1, 1), (2.5, 0.5), (3, 1), (4, 0.5), (4.5, 0.5)):
            bass.note(bar, beat, r, n, velocity=96 if beat in (1, 3) else 82, gate=0.8)
    else:
        bass.note(bar, 1, r, 4, velocity=72 - 3 * (bar - 17))

# ---- the ravine: a cold pad from c, the drone and the Ab in d ----
hold_common(crisp, voice_lead(PROG[16:24], voices=3, low=55, high=70), 4, 58, first_bar=17)
crisp.chord(25, 1, ['D4', 'G4', 'Bb4'], 16, velocity=58)
crisp.chord(29, 1, ['D4', 'G4', 'Ab4'], 16, velocity=56)   # the Ab rubs on the G
drone.note(21, 1, 'G1', 48, velocity=66)
drone.note(25, 1, 'G2', 32, velocity=58)

# ---- drums: 808 pop in a and b, half time for four bars of c, then nothing ----
for bar in range(1, 17):
    for beat, v in ((1, 112), (2.5, 94), (3, 104)):
        drums.note(bar, beat, 36, 0.5, velocity=v)
    for beat in (2, 4):
        drums.note(bar, beat, 39, 0.5, velocity=98)
    for k in range(8):
        drums.note(bar, 1 + 0.5 * k, 42 if k % 4 != 3 else 46, 0.5, velocity=74 if k % 2 == 0 else 60)
    if bar >= 9:
        for k in range(16):
            drums.note(bar, 1 + 0.25 * k, 70, 0.25, velocity=56 if k % 2 else 64)
drums.note(1, 1, 49, 2, velocity=96)
drums.note(9, 1, 49, 2, velocity=100)
for bar in range(17, 21):
    drums.note(bar, 1, 36, 1, velocity=100 - 4 * (bar - 17))
    drums.note(bar, 3, 39, 1, velocity=90 - 5 * (bar - 17))

song.project['association'] = association(HERE, (
    'A crisp summer morning: pollen in the air, a girl in sandals with a long braid follows a blueprint of a path '
    'across a cabbage field, a kingfisher darting ahead. The path leads to a ravine; at its edge the kingfisher stops '
    'singing. Someone is down there with shears, snipping; a grater scrapes; a figure in the dark nods once.'), [
    {'level': 'form', 'what': 'the path to the ravine: sparkle pop, the same hook darkening, worn and snipped, then '
     'only three far notes of it', 'where': 'all'},
    {'level': 'harmony', 'what': 'G major darkens through Eb and Cm into G minor, then a G drone with an Ab rubbing on '
     'it; the last far note of the hook is the wrong one (Ab for Bb)', 'where': 'b-d'},
    {'level': 'melody', 'what': 'the shears: in c every other note of the hook is cut out; the braid: a lower line of '
     'half notes woven round the hook in b', 'where': 'worn, braid'},
    {'level': 'sounds', 'what': 'the kingfisher: bell runs that dart up, and once fall slowly; crisp: a cold pad; the '
     'worn lead wobbles like old tape', 'where': 'kingfisher, crisp, worn'},
])
song.project['style'] = {'primary': 'jpop/idol-pop', 'borrow': {'form': 'horror/drone-dread', 'harmony': 'horror/drone-dread'}}
song.project['plan'] = {
    'identity': 'a bright G major hook that is worn down and snipped on the way into a ravine',
    'high_point': {'section': 'b', 'means': 'the braided hook over the shaker, the last bright bars before the Eb'},
    'sections': [
        {'section': 'a', 'sounds': ['pluck', 'kingfisher', 'lead', 'bass', 'drums'], 'leads': 'lead'},
        {'section': 'b', 'sounds': ['pluck', 'kingfisher', 'lead', 'braid', 'bass', 'drums'], 'leads': 'lead',
         'differs': 'the braid, the shaker, the turn to Eb and Cm'},
        {'section': 'c', 'sounds': ['pluck', 'kingfisher', 'worn', 'bass', 'crisp', 'drone', 'drums'], 'leads': 'worn',
         'differs': 'G minor, the worn and snipped hook, the beat thinning'},
        {'section': 'd', 'sounds': ['worn', 'crisp', 'drone'], 'leads': 'worn', 'differs': 'eerie: the drone and three far notes'},
    ],
}
song.project['loop'] = {'start_bar': 0}
song.project['mix']['target_lufs'] = -16
song.project['decisions'] = [
    'loop_seam.timbre: the seam climbs straight out of the ravine back into the meadow, meant: the loop is the walk',
    'loop_seam.pitch: the same: the G minor ravine back to G major',
    'outside_chord.melody: the Ab at the end is the wrong note on purpose, the hook remembered wrong in the dark',
    "outside_chord.accompaniment: the cold pad's Ab rubs on the G drone, meant (horror/drone-dread)",
    'stiffness:pluck: off-beat pop stabs; the block is the sound, and they thin and stop in c',
    'low_intervals: the drone is a low-passed rumble under the last bars of the bass, meant',
]

expression.apply(song.project, {'drums': None, 'kingfisher': None, 'pluck': None, 'drone': None}, seed=SEED, drift='time')
song.save(HERE / 'song.json')
