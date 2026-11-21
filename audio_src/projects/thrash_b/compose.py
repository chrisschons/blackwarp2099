"""The Elephant in the Aquarium (thrash 2). Second music pass, Chris 2026-11-21.

Drop D, 168 BPM, D Phrygian (the game key's D with Eb). A galloping D pedal riff doubled by the kick; a gecko darting
up the low string in sixteenths; a half-time breakdown that leaks, one hit lost a bar; a quacking lead over the gallop.
Dry and matte. 32 bars (46 s), loops from bar 1. Run: python compose.py"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from _common import CONFIG, association, words  # noqa: E402
from musiclib.builder import Song  # noqa: E402
from musiclib import expression  # noqa: E402

SEED = words(HERE)['seed']
song = Song('The Elephant in the Aquarium (thrash)', bars=32, tempo=168.0, meter=(4, 4), tail_seconds=7, config=CONFIG)
song.section('a', 8, intent='the elephant: a gallop on the low D, the kick doubling it, F-Eb and the Ab tritone answering')
song.section('b', 8, intent='the gecko: the pedal, then a chromatic dart up the low string in sixteenths, thrash beat')
song.section('c', 8, intent='the snore and the leak: half-time chugs on 3+3+2, one hit lost each bar until one is left')
song.section('d', 8, intent='the duck: the gallop again under a lead that quacks and slides like butter')

DROP_D = ['D2', 'A2', 'D3', 'G3', 'B3', 'E4']
FRET = {'D': 0, 'Eb': 1, 'E': 2, 'F': 3, 'G': 5, 'Ab': 6, 'A': 7, 'Bb': 8, 'C': 10}
_chords = {}

def chord_sym(bar, beat, sym):
    if (bar, beat) not in _chords:
        _chords[(bar, beat)] = sym
        song.harmony(bar, beat, sym)

def guitar(ident, pan, drive):
    return song.part(ident, 'rhythm', 'fsbs_direct 0:0', strings=DROP_D,
                     mix={'level_dbfs': -20, 'pan': pan, 'highpass': 85, 'reverb_db': -34,
                          'eq': [[800, -3]], 'amp': {'voice': 'high_gain', 'drive': drive}})

gtr_l = guitar('gtr_l', -0.85, 0.88)
gtr_r = guitar('gtr_r', 0.85, 0.82)
bass = song.part('bass', 'bass', 'bass_darkblack 0:33',
                 mix={'level_dbfs': -19, 'reverb_db': None, 'highpass': 25, 'amp': {'voice': 'bass', 'drive': 0.6}})
lead = song.part('lead', 'melody', 'fsbs_direct 0:0', keys=('D3', 'D6'),
                 performance={'bend_range': 12, 'bend': []},
                 mix={'level_dbfs': -15, 'pan': -0.1, 'reverb_db': -22, 'amp': {'voice': 'lead', 'drive': 0.7}})
drums = song.part('drums', 'drums', 'rusty 0:0', mix={'level_dbfs': -17, 'reverb_db': -30})

def power(bar, beat, root, beats, vel=118, palm=False):
    f = FRET[root]
    for g in (gtr_l, gtr_r):
        g.shape(bar, beat, [(6, f), (5, f), (4, f)], beats, velocity=vel - (12 if palm else 0),
                mute='palm' if palm else None)
    bass.note(bar, beat, 26 + f, beats, velocity=108 if not palm else 100, gate=0.6 if palm else None)
    chord_sym(bar, beat, root + '5')

def pedal(bar, beat, beats, vel=110):
    for g in (gtr_l, gtr_r):
        g.fret(bar, beat, 6, 0, beats, velocity=vel, mute='palm')
    bass.note(bar, beat, 26, beats, velocity=100, gate=0.7)
    chord_sym(bar, beat, 'D5')

def gallop(bar, beat, kick=True):
    """An eighth and two sixteenths on the D pedal, the kick on each."""
    for off, n in ((0, 0.5), (0.5, 0.25), (0.75, 0.25)):
        pedal(bar, beat + off, n, vel=112 if off == 0 else 100)
        if kick:
            drums.note(bar, beat + off, 36, n, velocity=116 if off == 0 else 104)

# ---- a and d: the elephant's gallop, a two-bar riff ----
def elephant(bar, second):
    gallop(bar, 1)
    gallop(bar, 2)
    if not second:
        power(bar, 3, 'F', 0.5)
        power(bar, 3.5, 'Eb', 0.5)
        gallop(bar, 4)
    else:
        power(bar, 3, 'Ab', 1)          # the tritone
        power(bar, 4, 'G', 0.5)
        power(bar, 4.5, 'Eb', 0.5)

for start in (1, 25):
    for i in range(8):
        bar = start + i
        elephant(bar, i % 2 == 1)
        for beat in (2, 4):
            drums.note(bar, beat, 38, 1, velocity=118)
        for beat in (1, 2, 3, 4):
            drums.note(bar, beat, 51 if start == 1 else 57, 1, velocity=92)
        if i % 2 == 0:
            drums.note(bar, 3, 36, 0.5, velocity=110)
            drums.note(bar, 3.5, 36, 0.5, velocity=104)

# ---- b: the gecko, two beats of pedal eighths and a chromatic dart up the low string ----
DARTS = [range(0, 8), range(1, 9), range(0, 8), range(3, 11)]
for i in range(8):
    bar = 9 + i
    for k in range(4):
        pedal(bar, 1 + 0.5 * k, 0.5)
    frets = list(DARTS[i % 4])
    for k, f in enumerate(frets):
        for g in (gtr_l, gtr_r):
            g.fret(bar, 3 + 0.25 * k, 6, f, 0.25, velocity=108 if k % 4 == 0 else 98)
        if k % 2 == 0:
            bass.note(bar, 3 + 0.25 * k, 26 + f, 0.5, velocity=100)
    chord_sym(bar, 3, 'D5')
    for k in range(8):  # thrash beat; double kick under the dart in every fourth bar
        beat = 1 + 0.5 * k
        if not (i % 4 == 3 and beat >= 3 and k % 2 == 0):
            drums.note(bar, beat, 36 if k % 2 == 0 else 38, 0.5, velocity=114 if k % 2 == 0 else 110)
        drums.note(bar, beat, 51, 0.5, velocity=86 if k % 2 == 0 else 74)
    if i % 4 == 3:
        for k in range(8):
            drums.note(bar, 3 + 0.25 * k, 36, 0.25, velocity=100 if k % 2 else 108)
drums.note(9, 1, 49, 2, velocity=116)
drums.note(13, 1, 52, 1, velocity=112)

# ---- c: the leak. Half-time 3+3+2 chugs, kick with each, snare on 3; one hit drips away each bar ----
CHUGS = [1, 1.75, 2.5, 3, 3.75, 4.5]
for i in range(8):
    bar = 17 + i
    keep = CHUGS[:max(1, 6 - i)] if i < 7 else [1]
    for beat in keep:
        power(bar, beat, 'D', 0.5, vel=120, palm=True)
        drums.note(bar, beat, 36, 0.5, velocity=116)
    drums.note(bar, 3, 38, 1, velocity=122)
    drums.note(bar, 3, 52, 1, velocity=108)   # plywood cracking
    drums.note(bar, 1, 42, 0.5, velocity=80)
    drums.note(bar, 2, 42, 0.5, velocity=72)
    drums.note(bar, 4, 42, 0.5, velocity=72)
power(24, 2, 'Bb', 3, vel=124)               # the tank gives way: Bb rings into the gallop
drums.note(24, 2, 49, 3, velocity=118)
for k, tom in enumerate([47, 45, 43, 41]):
    drums.note(24, 4 + 0.25 * k, tom, 0.25, velocity=104 + 3 * k)

# ---- d: the duck, over the gallop. Quacks (a half-step bend up and back) and buttery slides ----
QUACKS = [  # (bar, beat, pitch, beats, kind) kind: q quack, s slide in, h held with vibrato
    (25, 1, 'A4', .5, 'q'), (25, 1.5, 'A4', .5, 'q'), (25, 2, 'C5', .5, 'q'), (25, 3, 'D5', 2, 's'),
    (26, 1, 'Eb5', 1, 's'), (26, 2, 'D5', .5, 'q'), (26, 2.5, 'C5', .5, 'q'), (26, 3, 'Ab4', 1, 'h'), (26, 4, 'G4', 1, 's'),
    (27, 1, 'A4', .5, 'q'), (27, 1.5, 'A4', .5, 'q'), (27, 2, 'C5', .5, 'q'), (27, 3, 'F5', 2, 's'),
    (28, 1, 'Eb5', 1, 's'), (28, 2, 'D5', .5, 'q'), (28, 2.5, 'Bb4', .5, 'q'), (28, 3, 'Ab4', 1, 's'), (28, 4, 'Eb5', 1, 's'),
    (29, 1, 'D5', .5, 'q'), (29, 1.5, 'D5', .5, 'q'), (29, 2, 'F5', .5, 'q'), (29, 3, 'A5', 2, 's'),
    (30, 1, 'Bb5', 1, 's'), (30, 2, 'A5', .5, 'q'), (30, 2.5, 'F5', .5, 'q'), (30, 3, 'Ab5', 1, 'h'), (30, 4, 'G5', 1, 's'),
    (31, 1, 'D6', 3, 'h'), (31, 4, 'C6', .5, 'q'), (31, 4.5, 'A5', .5, 'q'),
    (32, 1, 'G5', 1, 's'), (32, 2, 'F5', .5, 'q'), (32, 2.5, 'Eb5', .5, 'q'), (32, 3, 'Ab4', 1, 'h'), (32, 4, 'G4', 1, 's'),
]
bend = []
for bar, beat, p, n, kind in QUACKS:
    lead.note(bar, beat, p, n, velocity=108 if beat == 1 else 100)
    t = (bar - 1) * 4 + beat - 1
    if kind == 'q':
        bend += [[t, 0.0], [t + 0.12, 1.0], [t + 0.35, 0.0]]
    elif kind == 's':
        bend += [[t, -2.0], [t + 0.2, 0.0]]
    else:
        bend += [[t, 0.0]]
        v = t + 0.75
        while v < t + n - 0.3:
            bend += [[v, 0.0], [v + 0.1, 0.45]]
            v += 0.2
        bend += [[v, 0.0]]
lead.track['performance']['bend'] = bend
drums.note(25, 1, 49, 2, velocity=118)

song.project['association'] = association(HERE, (
    'In a basement lined with plywood an elephant in a denim jacket stomps round an aquarium crusted with barnacles. '
    'A gecko darts up the glass. The elephant falls asleep and snores; the tank starts to leak, a drip at a time, '
    'until it gives way. A duck swims out, quacking, slick as butter. The suede sofa is ruined; everything is matte.'), [
    {'level': 'rhythm', 'what': 'the elephant: a gallop on the low D with the kick doubling it; the snore: half time',
     'where': 'a, c, d'},
    {'level': 'melody', 'what': 'the gecko: a chromatic dart up the low string in sixteenths each bar',
     'where': 'b'},
    {'level': 'form', 'what': 'the leak: a 3+3+2 chug bar that loses one hit each bar until one is left, then the Bb '
     'rings as the tank gives way', 'where': 'c'},
    {'level': 'melody', 'what': 'the duck: the lead quacks (half-step bends up and back) and slides into its long notes '
     '(butter)', 'where': 'lead, d'},
    {'level': 'mix', 'what': 'matte and suede: dry guitars and drums, little reverb; barnacles: everything clings to '
     'the low D', 'where': 'all parts'},
])
song.project['style'] = 'rock/thrash'
song.project['plan'] = {
    'identity': 'a galloping drop-D pedal riff in D Phrygian with the kick doubling the gallop',
    'high_point': {'section': 'd', 'means': 'after the leak empties the breakdown, the gallop returns under the lead, '
                   'which reaches D6 in bar 31'},
    'sections': [
        {'section': 'a', 'sounds': ['gtr_l', 'gtr_r', 'bass', 'drums']},
        {'section': 'b', 'sounds': ['gtr_l', 'gtr_r', 'bass', 'drums'], 'differs': 'chromatic darts and the thrash beat'},
        {'section': 'c', 'sounds': ['gtr_l', 'gtr_r', 'bass', 'drums'], 'differs': 'half time, thinning bar by bar'},
        {'section': 'd', 'sounds': ['gtr_l', 'gtr_r', 'bass', 'lead', 'drums'], 'leads': 'lead',
         'differs': 'the lead over the a riff'},
    ],
}
song.project['loop'] = {'start_bar': 0}
song.project['mix']['target_lufs'] = -14
song.project['decisions'] = [
    'outside_chord.melody: the lead is D Phrygian over power chords; the Eb and Ab are the mode, left as metal leaves them',
    'loop_seam.timbre: the lead plays d only; the loop drops back to the bare gallop',
    'highpass:gtr_l: the bass doubles the riff an octave below, so the guitars give up their lowest fundamental (rock-and-metal.md, The mix)',
    'highpass:gtr_r: as gtr_l',
]

expression.apply(song.project, {'drums': {'feel_ms': 0}}, seed=SEED, drift='time')
song.save(HERE / 'song.json')
