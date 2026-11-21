"""The Kingfisher and the Ravine (mix 6: dark sparkle drum and bass into eerie ambient). Reworked 2026-11-21 after
Chris: the eerie half is great; the sparkle pop was too happy and thin; wants electronic / drum and bass, longer
darker intros, more intensity before the change, more variation in timing. The first draft is compose_v1.py.

intro (8, 172 BPM): a cold pad, the kingfisher's bell runs far apart, a high-passed break teasing. a (8): liquid drum
and bass in G minor (Gm-Eb-Cm-D), glittering plucks, a sub, the hook with dotted figures and triplets. b (8): the hook
braided with a lower line, the break busier, fills, a riser; the last two bars slow (150, 132) toward the edge.
c (8, 116 BPM): the ravine, kept from the first draft: the hook worn and snipped, the beat thinning. d (8): a G drone,
a cold pad, an Ab rubbing; three far notes of the hook, the last one wrong.
40 bars (about 70 s), loops from bar 1. Run: python compose.py"""
import random
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from _common import CONFIG, association, dnb_break, hold_common, words  # noqa: E402
from musiclib.builder import Song, pitch_of  # noqa: E402
from musiclib.voicing import voice_lead  # noqa: E402
from musiclib import expression  # noqa: E402

SEED = words(HERE)['seed']
rng = random.Random(SEED)
O = 8   # the ravine starts 8 bars later than in the first draft
song = Song('The Kingfisher and the Ravine (sparkle drum and bass into eerie)', bars=40,
            tempo=[[0, 172], [88, 150], [92, 132], [96, 116]], meter=(4, 4), tail_seconds=12, config=CONFIG)
song.section('intro', 8, intent='before dawn in the field: a cold pad, the kingfisher\'s far-apart runs, the break teased')
song.section('a', 8, intent='the meadow, cold: liquid drum and bass in G minor, glitter plucks, the hook')
song.section('b', 8, intent='the braid: the hook woven with a lower line, the break busier, slowing toward the edge')
song.section('c', 8, intent='the ravine\'s edge: the hook worn and snipped by the shears, the beat thinning out')
song.section('d', 8, intent='down in the ravine: a G drone, a cold pad, an Ab rubbing; three far notes of the hook')

DNB = ['Gm', 'Gm', 'Eb', 'Eb', 'Cm', 'Cm', 'D', 'D']
RAVINE = ['Gm', 'Dm/F', 'Eb', 'Cm'] * 2
PROG = DNB * 3 + RAVINE + ['Gm'] * 8
for i, sym in enumerate(PROG):
    if i == 0 or sym != PROG[i - 1]:
        song.harmony(1 + i, 1, sym)
ROOT = {'Gm': 'G1', 'Eb': 'Eb2', 'Cm': 'C2', 'D': 'D2', 'Dm/F': 'F1'}

pluck = song.part('pluck', 'harmony', engine='surge', surge={'preset': 'factory/plucks/fluortant'}, keys=('G3', 'C6'),
                  mix={'level_dbfs': -26, 'reverb_db': -14, 'pan': -0.25,
                       'delay': {'beats': 0.75, 'feedback': 0.3, 'send_db': -16, 'ping_pong': True, 'highpass': 600}})
kingfisher = song.part('kingfisher', 'texture', engine='surge', surge={'preset': 'luna/bells/taco_bell'}, keys=('C5', 'C8'),
                       mix={'level_dbfs': -25, 'reverb_db': -10, 'pan': 0.45})
lead = song.part('lead', 'melody', engine='surge', surge={'preset': 'kyurumi/leads/road_to_ascend'}, keys=('D4', 'F6'),
                 mix={'level_dbfs': -14, 'reverb_db': -14,
                      'delay': {'beats': 0.75, 'feedback': 0.3, 'send_db': -16, 'ping_pong': True, 'highpass': 500}})
worn = song.part('worn', 'melody', engine='surge', surge={'preset': 'kyurumi/leads/road_to_ascend'}, keys=('D4', 'F6'),
                 mix={'level_dbfs': -14, 'reverb_db': -8, 'space': 'hall', 'lowpass': 3000,
                      'wow_flutter': {'wow_cents': 40, 'wow_hz': 0.35, 'flutter_cents': 6, 'flutter_hz': 6}})
braid = song.part('braid', 'harmony', engine='surge', surge={'preset': 'john_valentine/winds/folky_high_pipe'},
                  keys=('D4', 'D6'), mix={'level_dbfs': -24, 'reverb_db': -14, 'pan': 0.3})
bass = song.part('bass', 'bass', engine='surge', surge={'preset': 'cybersoda/basses/emulation'}, keys=('E1', 'E3'),
                 mix={'level_dbfs': -21, 'reverb_db': None, 'saturate': 0.25})
sub = song.part('sub', 'bass', engine='synth', synth={'preset': 'sub_bass'}, keys=('A0', 'E2'),
                mix={'level_dbfs': -20, 'reverb_db': None, 'lowpass': 110})
crisp = song.part('crisp', 'harmony', engine='surge', surge={'preset': 'tnmg/pads/cryo_chamber'}, keys=('C3', 'C6'),
                  mix={'level_dbfs': -28, 'reverb_db': -8, 'space': 'hall'})
drone = song.part('drone', 'texture', engine='surge', surge={'preset': 'bluelight/pads/bad_news'}, keys=('C1', 'C4'),
                  mix={'level_dbfs': -25, 'reverb_db': -12, 'lowpass': 1800})
breaks = song.part('breaks', 'drums', 'rusty 0:0',
                   mix={'level_dbfs': -17, 'reverb_db': -20, 'saturate': 0.2,
                        'filter_sweep': {'type': 'highpass', 'points': [[0, 2400], [30, 1200], [32, 20]], 'resonance': 0.3}})
drums = song.part('drums', 'drums', engine='drum_synth', drums=True, kit={'style': '808'},
                  mix={'level_dbfs': -18, 'reverb_db': -20})
riser = song.part('riser', 'effect', engine='noise', keys=('C4', 'C4'), mix={'level_dbfs': -26, 'reverb_db': -14})

# ---- the cold pad: from the intro to the ravine's end ----
hold_common(crisp, voice_lead(PROG[:32], voices=3, low=55, high=70), 4, lambda i: 54 if i < 8 else 58)
crisp.chord(25 + O, 1, ['D4', 'G4', 'Bb4'], 16, velocity=58)
crisp.chord(29 + O, 1, ['D4', 'G4', 'Ab4'], 16, velocity=56)   # the Ab rubs on the G
drone.note(21 + O, 1, 'G1', 48, velocity=66)
drone.note(25 + O, 1, 'G2', 32, velocity=58)

# ---- the drum-and-bass hook (a), braided and pushed (b) ----
DHOOK = [
    (1, 1, 'D5', .75), (1, 1.75, 'G5', .75), (1, 2.5, 'Bb5', 1), (1, 3.5, 'A5', .5), (1, 4, 'G5', .5), (1, 4.5, 'D6', .5),
    (2, 1, 'D6', 2), (2, 3, 'C6', 2 / 3), (2, 3 + 2 / 3, 'Bb5', 2 / 3), (2, 4 + 1 / 3, 'A5', 2 / 3),
    (3, 1, 'G5', .75), (3, 1.75, 'Bb5', .75), (3, 2.5, 'Eb6', 1), (3, 3.5, 'D6', .5), (3, 4, 'Bb5', 1),
    (4, 1, 'G5', 3), (4, 4, 'F5', 1),
    (5, 1, 'Eb5', .75), (5, 1.75, 'G5', .75), (5, 2.5, 'C6', 1), (5, 3.5, 'Bb5', .5), (5, 4, 'G5', 1),
    (6, 1, 'G5', 2), (6, 3, 'F5', 2 / 3), (6, 3 + 2 / 3, 'Eb5', 2 / 3), (6, 4 + 1 / 3, 'D5', 2 / 3),
    (7, 1, 'F#5', 1.5), (7, 2.5, 'A5', .5), (7, 3, 'D6', 1), (7, 4, 'C6', 1),
    (8, 1, 'A5', 4),
]
for start, vel in ((9, 92), (17, 100)):
    for bar, beat, p, n in DHOOK:
        lead.note(start + bar - 1, beat, p, n, velocity=vel + (8 if beat == 1 else 0))
BRAID = {'Gm': ('Bb4', 'D5'), 'Eb': ('G4', 'Bb4'), 'Cm': ('Eb4', 'G4'), 'D': ('F#4', 'A4')}
for bar in range(17, 25):
    lo, hi = BRAID[PROG[bar - 1]]
    braid.note(bar, 1, hi if bar % 2 else lo, 2, velocity=72)
    braid.note(bar, 3, lo if bar % 2 else hi, 2, velocity=66)

# ---- the ravine's hook (c), kept: the first draft's hook, in G minor, every other note snipped ----
HOOK = [
    (1, 1, 'D5', .5), (1, 1.5, 'G5', .5), (1, 2, 'B5', 1), (1, 3, 'A5', .5), (1, 3.5, 'G5', .5), (1, 4, 'D6', 1),
    (2, 1, 'F#5', 1.5), (2, 2.5, 'A5', .5), (2, 3, 'D6', 1), (2, 4, 'A5', 1),
    (3, 1, 'G5', .5), (3, 1.5, 'B5', .5), (3, 2, 'E6', 1), (3, 3, 'D6', .5), (3, 3.5, 'B5', .5), (3, 4, 'G5', 1),
    (4, 1, 'E5', 1.5), (4, 2.5, 'G5', .5), (4, 3, 'C6', 1), (4, 4, 'G5', 1),
]
MINOR = {'B5': 'Bb5', 'E6': 'Eb6', 'F#5': 'F5', 'E5': 'Eb5'}
for start in (17 + O, 21 + O):
    for k, (bar, beat, p, n) in enumerate(HOOK):
        if k % 2:
            continue
        worn.note(start + bar - 1, beat, MINOR.get(p, p), n * 1.5 if beat < 4 else n,
                  velocity=(84 if start == 17 + O else 72) - k)
for bar, beat, p, n in [(26, 1, 'D5', 2), (26, 3, 'G5', 2), (27, 1, 'Bb5', 4),
                        (30, 1, 'D5', 2), (30, 3, 'G5', 2), (31, 1, 'Ab5', 4)]:
    worn.note(bar + O, beat, p, n, velocity=62)

# ---- glitter plucks: sixteenths through the chord in a and b (3+3+2 accents), off-beat stabs in c ----
pv = voice_lead(PROG[8:28], voices=3, low=55, high=74)
for i, v in enumerate(pv):
    bar = 9 + i
    v = sorted(v)
    if bar <= 24:
        for k in range(16):
            pluck.note(bar, 1 + 0.25 * k, v[[0, 1, 2, 1][k % 4]], 0.25,
                       velocity=74 if k % 8 in (0, 3, 6) else 54, gate=0.5)
    else:
        for beat in (1.5, 2.5, 3.5, 4.5):
            pluck.chord(bar, beat, v, 0.4, velocity=62)

# ---- the kingfisher: runs far apart in the intro, at phrase ends in a and b, one slow fall in c ----
RUN = ['G6', 'A6', 'Bb6', 'D7', 'F7', 'D7', 'Bb6', 'G7']
for bar in (3, 7, 12, 16, 20, 24):
    for k, p in enumerate(RUN):
        kingfisher.note(bar, 3 + 0.25 * k, p, 0.25, velocity=(60 if bar < 9 else 70) + 2 * k)
for k, p in enumerate(['D7', 'Bb6', 'A6', 'G6', 'F6', 'D6', 'C6', 'Bb5']):
    kingfisher.note(20 + O, 1 + 0.5 * k, p, 0.5, velocity=64 - 3 * k)

# ---- bass: a rolling line with pushes over a sub in a and b; whole notes in c ----
for i, sym in enumerate(PROG[:28]):
    bar, r = 1 + i, pitch_of(ROOT[sym], 'bass')
    if bar <= 8:
        if bar >= 5 and bar % 2 == 1:
            sub.note(bar, 1, r, 8, velocity=84)
        continue
    if bar <= 24:
        for beat, n, off in ((1, 1.5, 0), (2.75, 0.75, 0), (3.5, 0.5, 12), (4.25, 0.75, 12)):
            bass.note(bar, beat, r + off, n, velocity=100 if beat == 1 else 88, gate=0.85)
        sub.note(bar, 1, r, 4, velocity=94)
    else:
        bass.note(bar, 1, r, 4, velocity=72 - 3 * (bar - 25))

# ---- the break: teased in the intro, the drop in a, busier with fills in b; a riser to the edge ----
for bar in range(5, 25):
    intensity = 0.3 if bar <= 8 else 0.5 if bar <= 16 else 0.8
    dnb_break(breaks, bar, rng, intensity=intensity, hats=42 if bar <= 16 else 51,
              fill=bar in (8, 12, 16, 20, 22, 24))
for bar in (9, 17):
    breaks.note(bar, 1, 49, 2, velocity=116)
riser.note(21, 1, 'C4', 16, velocity=96, articulation='rise')
breaks.note(25, 1, 49, 4, velocity=104)
for bar in range(25, 29):  # the ravine: the 808 at half time for four bars, then nothing
    drums.note(bar, 1, 36, 1, velocity=100 - 4 * (bar - 25))
    drums.note(bar, 3, 39, 1, velocity=90 - 5 * (bar - 25))

song.project['association'] = association(HERE, (
    'A crisp morning before sunrise: frost on a cabbage field, a girl in sandals with a long braid following a '
    'blueprint of a path, a kingfisher darting ahead through the pollen-grey air. The path runs faster and faster '
    'toward a ravine; at its edge everything slows and the kingfisher stops. Someone is down there with shears, '
    'snipping; a grater scrapes; a figure in the dark nods once.'), [
    {'level': 'form', 'what': 'the path to the ravine: an 8-bar cold intro, the drop, a busier braided b that slows '
     'to the edge (172 to 116 BPM), the worn hook, then three far notes of it', 'where': 'all'},
    {'level': 'harmony', 'what': 'G minor throughout (Gm, Eb, Cm, D), the ravine\'s Gm, Dm/F, Eb, Cm, then a G drone '
     'with an Ab rubbing; the last far note of the hook is the wrong one', 'where': 'all'},
    {'level': 'melody', 'what': 'the shears: in c every other note of the hook is cut out; the braid: a lower line of '
     'half notes woven round the hook in b; dotted figures and triplets in the drum-and-bass hook', 'where': 'lead, worn, braid'},
    {'level': 'sounds', 'what': 'the kingfisher: bell runs that dart up, and once fall slowly; crisp: a cold pad from '
     'the first bar; the worn lead wobbles like old tape', 'where': 'kingfisher, crisp, worn'},
])
song.project['style'] = {'primary': 'electronic/drum-and-bass', 'borrow': {'form': 'horror/drone-dread',
                                                                          'harmony': 'horror/drone-dread'}}
song.project['plan'] = {
    'identity': 'a cold G minor sparkle hook over drum and bass that is worn down and snipped on the way into a ravine',
    'high_point': {'section': 'b', 'means': 'the braided hook over the busiest break, before it slows to the edge'},
    'sections': [
        {'section': 'intro', 'sounds': ['crisp', 'kingfisher', 'sub', 'breaks']},
        {'section': 'a', 'sounds': ['crisp', 'pluck', 'kingfisher', 'lead', 'bass', 'sub', 'breaks'], 'leads': 'lead'},
        {'section': 'b', 'sounds': ['crisp', 'pluck', 'kingfisher', 'lead', 'braid', 'bass', 'sub', 'breaks', 'riser'],
         'leads': 'lead', 'differs': 'the braid, the busier break, the slowing'},
        {'section': 'c', 'sounds': ['crisp', 'pluck', 'kingfisher', 'worn', 'bass', 'drone', 'drums', 'breaks'],
         'leads': 'worn', 'differs': 'the ravine, 116 BPM, the worn and snipped hook'},
        {'section': 'd', 'sounds': ['worn', 'crisp', 'drone'], 'leads': 'worn', 'differs': 'eerie: the drone and three far notes'},
    ],
}
song.project['loop'] = {'start_bar': 0}
song.project['mix']['target_lufs'] = -16
song.project['mix']['mono_below_hz'] = 120
song.project['decisions'] = [
    'parallels: the lead meets the sub in passing on one downbeat; a line over a sub, not voices in counterpoint',
    'loop_seam.pitch: the G drone at the end turns to the field\'s G minor at the seam; its Bb comes with the cold pad',
    'loop_seam.tempo: the ravine is at 116 and the field at 172: the seam is the walk starting over, and both sides of it are beatless',
    'loop_seam.timbre: the seam climbs out of the ravine into the cold field, meant: the loop is the walk',
    'outside_chord.melody: the Ab at the end is the wrong note on purpose, the hook remembered wrong in the dark',
    "outside_chord.accompaniment: the cold pad's Ab rubs on the G drone, meant (horror/drone-dread)",
    'stiffness:pluck: off-beat stabs in c only; elsewhere the plucks run in sixteenths',
    'builtin_preset:sub: a plain sine sub under the bass, for weight alone',
    'low_intervals: the drone is a low-passed rumble under the last bars of the bass, meant',
]

expression.apply(song.project, {'drums': None, 'breaks': {'feel_ms': 0}, 'kingfisher': None, 'pluck': None,
                                'drone': None, 'riser': None, 'sub': None}, seed=SEED, drift='time')
song.save(HERE / 'song.json')
