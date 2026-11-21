"""The Hare in the Hexagon (thrash 1). Second music pass, Chris 2026-11-21.

E standard, 192 BPM. A palm-muted E pedal riff with chromatic and tritone stabs on the thrash beat; a six-eighth
hexagon cell over 4/4 on the double kick; clog stomps under a lead's necklace of eighths; tremolo-picked chords
frying in d. 32 bars (40 s), loops from bar 1. Run: python compose.py"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from _common import CONFIG, association, words  # noqa: E402
from musiclib.builder import Song  # noqa: E402
from musiclib import expression  # noqa: E402

SEED = words(HERE)['seed']
song = Song('The Hare in the Hexagon (thrash)', bars=32, tempo=192.0, meter=(4, 4), tail_seconds=7, config=CONFIG)
song.section('a', 8, intent='the hare bolts: the E pedal riff with G, Bb and A stabs on the thrash beat')
song.section('b', 8, intent='the hexagon: a six-eighth cell turning against the bar, double kick under it')
song.section('c', 8, intent='the clogs stomp: unison stops, and the lead strings its necklace through the gaps')
song.section('d', 8, intent='the oven: tremolo-picked chords fry, the lead screams a bent G over them, back to the top')

_chords = {}
def chord_sym(bar, beat, sym):
    """The riff's chords follow it eighth by eighth: the pedal is E5, each stab its own power chord."""
    if (bar, beat) not in _chords:
        _chords[(bar, beat)] = sym
        song.harmony(bar, beat, sym)

STANDARD = ['E2', 'A2', 'D3', 'G3', 'B3', 'E4']
FRET = {'E': 0, 'F': 1, 'G': 3, 'Ab': 4, 'A': 5, 'Bb': 6, 'C': 8, 'D': 10}

def guitar(ident, pan, drive):
    return song.part(ident, 'rhythm', 'fsbs_direct 0:0', strings=STANDARD,
                     mix={'level_dbfs': -20, 'pan': pan, 'highpass': 90, 'reverb_db': -30,
                          'eq': [[750, -4]],
                          'amp': {'voice': 'high_gain', 'drive': drive}})

gtr_l = guitar('gtr_l', -0.9, 0.9)
gtr_r = guitar('gtr_r', 0.9, 0.85)
bass = song.part('bass', 'bass', 'bass_darkblack 0:33',
                 mix={'level_dbfs': -19, 'reverb_db': None, 'highpass': 30, 'amp': {'voice': 'bass', 'drive': 0.6}})
lead = song.part('lead', 'melody', 'fsbs_direct 0:0', keys=('E3', 'D6'),
                 performance={'bend_range': 12, 'bend': []},
                 mix={'level_dbfs': -15, 'pan': 0.1, 'reverb_db': -18,
                      'delay': {'beats': 0.75, 'feedback': 0.2, 'send_db': -20, 'highpass': 500},
                      'amp': {'voice': 'lead', 'drive': 0.75}})
drums = song.part('drums', 'drums', 'rusty 0:0', mix={'level_dbfs': -17, 'reverb_db': -24})

# ---- the rhythm guitars, played by string ----
def stab(bar, beat, root, beats, vel=120):
    f = FRET[root]
    for g in (gtr_l, gtr_r):
        g.shape(bar, beat, [(6, f), (5, f + 2), (4, f + 2)], beats, velocity=vel)
    bass.note(bar, beat, 28 + f, beats, velocity=110)
    chord_sym(bar, beat, root + '5')

def pedal(bar, beat, beats=0.5, vel=108):
    for g in (gtr_l, gtr_r):
        g.fret(bar, beat, 6, 0, beats, velocity=vel, mute='palm')
    bass.note(bar, beat, 28, beats, velocity=100)
    chord_sym(bar, beat, 'E5')

# a: two-bar riff, E pedal in eighths, stabs on the off-beats; bar 8 the tritone falls Bb-A-G-F
RIFF_A = [
    ['p', 'p', 'G', 'p', 'p', 'Bb', 'p', 'A'],
    ['p', 'p', 'G', 'p', 'p', 'F', 'p', 'p'],
]
for bar in range(1, 9):
    cells = RIFF_A[(bar - 1) % 2] if bar != 8 else ['p', 'Bb', 'Bb', 'A', 'A', 'G', 'G', 'F']
    for k, c in enumerate(cells):
        if c == 'p':
            pedal(bar, 1 + 0.5 * k)
        else:
            stab(bar, 1 + 0.5 * k, c, 0.5)

# b: the hexagon, six eighths (p p G p Bb A) repeating across the bar line, 32 eighths = five cells and two over
HEX = ['p', 'p', 'G', 'p', 'Bb', 'A']
for e in range(64):
    bar, beat = 9 + e // 8, 1 + 0.5 * (e % 8)
    c = HEX[e % 6] if e < 60 else ['C', 'C', 'D', 'D'][e - 60]  # the last bar climbs out on C and D
    if c == 'p':
        pedal(bar, beat)
    else:
        stab(bar, beat, c, 0.5)

# c: the clogs: two stomps a bar (beat 1, the and of 2), silence between for the lead
CLOG = ['E', 'E', 'G', 'F', 'E', 'E', 'Bb', 'A']
for i, root in enumerate(CLOG):
    bar = 17 + i
    stab(bar, 1, root, 1, vel=124)
    stab(bar, 2.5, root, 0.5, vel=118)

# d: the oven, tremolo sixteenths frying on E5, F5, G5 and Bb5 (two bars each); the last bar pedals back to the top
for i, root in enumerate(['E', 'F', 'G', 'Bb']):
    for b in range(2):
        bar = 25 + 2 * i + b
        chord_sym(bar, 1, root + '5')
        last = bar == 32
        for k in range(16 if not last else 8):
            f = FRET[root]
            for g in (gtr_l, gtr_r):
                g.shape(bar, 1 + 0.25 * k, [(6, f), (5, f + 2)], 0.25, velocity=112 if k % 4 == 0 else 98)
        for k in range(8 if not last else 4):
            bass.note(bar, 1 + 0.5 * k, 28 + FRET[root], 0.5, velocity=104)
        if last:
            for k in range(4):
                pedal(32, 3 + 0.5 * k, vel=112)

# ---- the lead: the necklace in c (beads of eighths in E minor with the flat fifth), a bent scream in d ----
NECKLACE = [  # (bar, beat, pitch, beats)
    (17, 3, 'E4', .5), (17, 3.5, 'G4', .5), (17, 4, 'A4', .5), (17, 4.5, 'Bb4', .5),
    (18, 1.5, 'B4', .5), (18, 3, 'D5', .5), (18, 3.5, 'B4', .5), (18, 4, 'A4', .5), (18, 4.5, 'G4', .5),
    (19, 1.5, 'A4', .5), (19, 3, 'B4', .5), (19, 3.5, 'D5', .5), (19, 4, 'E5', .5), (19, 4.5, 'G5', .5),
    (20, 1.5, 'F#5', 1), (20, 3, 'E5', .5), (20, 3.5, 'D5', .5), (20, 4, 'B4', .5), (20, 4.5, 'Bb4', .5),
    (21, 1.5, 'A4', .5), (21, 3, 'E5', .5), (21, 3.5, 'G5', .5), (21, 4, 'A5', .5), (21, 4.5, 'Bb5', .5),
    (22, 1.5, 'B5', 1.5), (22, 3, 'A5', .5), (22, 3.5, 'G5', .5), (22, 4, 'E5', .5), (22, 4.5, 'D5', .5),
    (23, 1.5, 'E5', .5), (23, 3, 'Bb4', .5), (23, 3.5, 'B4', .5), (23, 4, 'D5', .5), (23, 4.5, 'E5', .5),
    (24, 1.5, 'G5', .5), (24, 3, 'A5', .5), (24, 3.5, 'Bb5', .5), (24, 4, 'B5', 1),
]
for bar, beat, p, n in NECKLACE:
    lead.note(bar, beat, p, n, velocity=104 if beat in (1, 1.5, 3) else 96)
SCREAM = [(25, 1, 'G5', 7), (27, 1, 'A5', 3.5), (27, 4.5, 'G5', .5), (28, 1, 'E5', 4),
          (29, 1, 'B5', 7), (31, 1, 'D6', 4), (32, 1, 'B5', 2)]
for bar, beat, p, n in SCREAM:
    lead.note(bar, beat, p, n, velocity=110)
# bends (absolute beats from 0): each long note bent up a whole step into pitch, vibrato on the long ones
bend = []
for bar, beat, p, n in SCREAM:
    t = (bar - 1) * 4 + beat - 1
    bend += [[t, -2.0], [t + 0.35, 0.0]]
    if n >= 3:
        v = t + 1.0
        while v < t + n - 0.5:
            bend += [[v, 0.0], [v + 0.125, 0.4]]
            v += 0.25
        bend += [[v, 0.0]]
    bend += [[t + n - 0.01, 0.0]]
lead.track['performance']['bend'] = bend

# ---- drums ----
def thrash_beat(bar):
    for k in range(8):
        beat = 1 + 0.5 * k
        drums.note(bar, beat, 36 if k % 2 == 0 else 38, 0.5, velocity=114 if k % 2 == 0 else 112)
        drums.note(bar, beat, 51, 0.5, velocity=90 if k % 2 == 0 else 78)

for bar in range(1, 9):
    thrash_beat(bar)
for bar in range(9, 17):  # double kick in sixteenths, snare on 2 and 4, crash on quarters
    for k in range(16):
        drums.note(bar, 1 + 0.25 * k, 36, 0.25, velocity=108 if k % 2 == 0 else 96)
    for beat in (2, 4):
        drums.note(bar, beat, 38, 1, velocity=118)
    for beat in (1, 2, 3, 4):
        drums.note(bar, beat, 57 if beat % 2 else 49, 1, velocity=96)
for bar in range(17, 25):  # stomps with the guitars, hat counting quarters between
    drums.note(bar, 1, 36, 1, velocity=120)
    drums.note(bar, 1, 49, 1, velocity=110)
    drums.note(bar, 2.5, 36, 0.5, velocity=116)
    drums.note(bar, 2.5, 52, 0.5, velocity=108)
    drums.note(bar, 2.5, 38, 0.5, velocity=110)
    for beat in (2, 3, 4):
        drums.note(bar, beat, 42, 0.5, velocity=72)
for bar in range(25, 32):
    thrash_beat(bar)
drums.note(32, 1, 36, 0.5, velocity=116)
drums.note(32, 1, 49, 1, velocity=110)
for k, tom in enumerate([38, 38, 47, 47, 45, 45, 43, 43, 41, 41, 38, 38]):  # fill into the seam
    drums.note(32, 2 + 0.25 * k, tom, 0.25, velocity=100 + k)
for bar in (1, 9, 25):
    drums.note(bar, 1, 49, 2, velocity=118)
drums.note(8, 1, 52, 1, velocity=112)

song.project['association'] = association(HERE, (
    'A hare in a parka bolts from an oven where something is frying, across a croquet lawn laid out in hexagons. '
    'A steel ball bearing ricochets round a bowl; clogs stomp after the hare down a corridor of trunks. Pollen hangs '
    'in the air like beads of a necklace.'), [
    {'level': 'rhythm', 'what': 'the hare: 192 BPM on the thrash beat; the hexagon: a six-eighth cell turning against '
     'the bar on the double kick', 'where': 'a, b'},
    {'level': 'harmony', 'what': 'the bearing ricochets: an E pedal with G, Bb and A stabs, the Bb the tritone, the F '
     'the flat II', 'where': 'a, b'},
    {'level': 'form', 'what': 'the clogs: two unison stomps a bar with silence between; the oven: tremolo chords '
     'frying', 'where': 'c, d'},
    {'level': 'melody', 'what': 'the necklace: the lead strings even eighth beads through the stomps\' gaps, climbing '
     'to B5; then bent screams in d', 'where': 'lead bars 17-32'},
])
song.project['style'] = 'rock/thrash'
song.project['plan'] = {
    'identity': 'a palm-muted E pedal riff with tritone stabs, played fast on the thrash beat',
    'high_point': {'section': 'd', 'means': 'tremolo-picked chords climbing E-F-G-Bb under the lead\'s bend into D6'},
    'sections': [
        {'section': 'a', 'sounds': ['gtr_l', 'gtr_r', 'bass', 'drums']},
        {'section': 'b', 'sounds': ['gtr_l', 'gtr_r', 'bass', 'drums'], 'differs': 'the hexagon cell and the double kick'},
        {'section': 'c', 'sounds': ['gtr_l', 'gtr_r', 'bass', 'lead', 'drums'], 'leads': 'lead',
         'differs': 'stops, the lead enters'},
        {'section': 'd', 'sounds': ['gtr_l', 'gtr_r', 'bass', 'lead', 'drums'], 'leads': 'lead',
         'register': {'lead': 'higher'}, 'differs': 'tremolo picking, the lead holds bent notes'},
    ],
}
song.project['loop'] = {'start_bar': 0}
song.project['mix']['target_lufs'] = -14
song.project['decisions'] = [
    'outside_chord.melody: the lead is E minor pentatonic with the flat fifth over power chords, left unresolved as rock and metal leads are (Temperley 2007)',
    'loop_seam.timbre: the lead plays c and d only; the loop drops back to the bare riff',
    'highpass:gtr_l: the bass doubles the riff an octave below, so the guitars give up their lowest fundamental (rock-and-metal.md, The mix)',
    'highpass:gtr_r: as gtr_l',
]

expression.apply(song.project, {'drums': {'feel_ms': 0}}, seed=SEED, drift='time')
song.save(HERE / 'song.json')
