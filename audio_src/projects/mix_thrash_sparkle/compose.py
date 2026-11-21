"""The Magpie in the Spider's Cabin (mix 2: thrash, then sparkle pop). Third music pass, Chris 2026-11-21: "start
thrash, introduce sparkle pop".

176 BPM. a: E minor thrash, a palm-muted pedal riff on the thrash beat, a grater bar of tremolo. b: the same, and the
magpie flies in: bell glints and a whisking arpeggio in E minor on top. c: the cove, sparkle pop: E major, half time,
ringing major power chords, a bright hook, glitter pad. d: both, the thrash beat back under the sparkle hook, the riff
bouncing between its lines. 32 bars (44 s), loops from bar 1. Run: python compose.py"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from _common import CONFIG, association, hold_common, words  # noqa: E402
from musiclib.builder import Song, pitch_of  # noqa: E402
from musiclib.voicing import voice_lead  # noqa: E402
from musiclib import expression  # noqa: E402

SEED = words(HERE)['seed']
song = Song('The Magpie in the Spider\'s Cabin (thrash into sparkle pop)', bars=32, tempo=176.0, meter=(4, 4),
            tail_seconds=12, config=CONFIG)
song.section('a', 8, intent='the spider\'s burlap cabin: E minor thrash, the pedal riff, a grater bar of tremolo')
song.section('b', 8, intent='the magpie flies in: bell glints and a whisking arpeggio over the same thrash')
song.section('c', 8, intent='the cove: sparkle pop in E major, half time, the bright hook, guitars ringing major chords')
song.section('d', 8, intent='the magpie\'s backpack: the thrash beat back under the sparkle hook, the riff rebounding')

STANDARD = ['E2', 'A2', 'D3', 'G3', 'B3', 'E4']
FRET = {'E': 0, 'F': 1, 'F#': 2, 'G': 3, 'A': 5, 'B': 7, 'C': 8, 'C#': 9, 'D': 10}
_chords = {}

def chord_sym(bar, beat, sym):
    if (bar, beat) not in _chords:
        _chords[(bar, beat)] = sym
        song.harmony(bar, beat, sym)

def guitar(ident, pan, drive):
    return song.part(ident, 'rhythm', 'fsbs_direct 0:0', strings=STANDARD,
                     mix={'level_dbfs': -21, 'pan': pan, 'highpass': 90, 'reverb_db': -28, 'eq': [[750, -3]],
                          'amp': {'voice': 'high_gain', 'drive': drive}})

gtr_l = guitar('gtr_l', -0.9, 0.86)
gtr_r = guitar('gtr_r', 0.9, 0.8)
bass = song.part('bass', 'bass', 'bass_darkblack 0:33',
                 mix={'level_dbfs': -19, 'reverb_db': None, 'highpass': 30, 'amp': {'voice': 'bass', 'drive': 0.55}})
drums = song.part('drums', 'drums', 'rusty 0:0', mix={'level_dbfs': -17, 'reverb_db': -22})
magpie = song.part('magpie', 'texture', engine='surge', surge={'preset': 'rozzer/bells/enchanted'}, keys=('C5', 'C8'),
                   mix={'level_dbfs': -25, 'reverb_db': -10, 'pan': 0.5,
                        'delay': {'beats': 0.75, 'feedback': 0.3, 'send_db': -16, 'ping_pong': True, 'highpass': 800}})
whisk = song.part('whisk', 'rhythm', engine='surge', surge={'preset': 'factory/plucks/mr_sparkle'}, keys=('C4', 'C7'),
                  mix={'level_dbfs': -25, 'reverb_db': -16, 'pan': -0.4})
glitter = song.part('glitter', 'harmony', engine='surge', surge={'preset': 'cybersoda/pads/strings'}, keys=('C3', 'C6'),
                    mix={'level_dbfs': -26, 'reverb_db': -12})
lead = song.part('lead', 'melody', engine='surge', surge={'preset': 'giana_brotherz/leads/saw_rings'}, keys=('E4', 'A6'),
                 mix={'level_dbfs': -13, 'reverb_db': -14,
                      'delay': {'beats': 0.75, 'feedback': 0.25, 'send_db': -18, 'ping_pong': True, 'highpass': 600}})

def stab(bar, beat, root, n, vel=120):
    f = FRET[root]
    for g in (gtr_l, gtr_r):
        g.shape(bar, beat, [(6, f), (5, f + 2), (4, f + 2)], n, velocity=vel)
    bass.note(bar, beat, 28 + f, n, velocity=110)

def pedal(bar, beat, n=0.5, vel=108):
    for g in (gtr_l, gtr_r):
        g.fret(bar, beat, 6, 0, n, velocity=vel, mute='palm')
    bass.note(bar, beat, 28, n, velocity=100, gate=0.7)

def thrash_beat(bar, cym=51):
    for k in range(8):
        drums.note(bar, 1 + 0.5 * k, 36 if k % 2 == 0 else 38, 0.5, velocity=114 if k % 2 == 0 else 110)
        drums.note(bar, 1 + 0.5 * k, cym, 0.5, velocity=88 if k % 2 == 0 else 74)

# ---- a and b: the spider's riff, E minor; the grater (tremolo on E5) every eighth bar ----
RIFF = [['p', 'p', 'D', 'p', 'p', 'C', 'p', 'B'], ['p', 'p', 'D', 'p', 'E', 'F', 'p', 'p']]
for bar in range(1, 17):
    if bar % 8 == 0:
        for k in range(16):
            for g in (gtr_l, gtr_r):
                g.shape(bar, 1 + 0.25 * k, [(6, 0), (5, 2)], 0.25, velocity=112 if k % 4 == 0 else 98)
        for k in range(8):
            bass.note(bar, 1 + 0.5 * k, 28, 0.5, velocity=104)
        chord_sym(bar, 1, 'E5')
    else:
        for k, c in enumerate(RIFF[(bar - 1) % 2]):
            if c == 'p':
                pedal(bar, 1 + 0.5 * k)
                chord_sym(bar, 1 + 0.5 * k, 'E5')
            else:
                stab(bar, 1 + 0.5 * k, c, 0.5)
                chord_sym(bar, 1 + 0.5 * k, c + '5')
    thrash_beat(bar)
for bar in (1, 9):
    drums.note(bar, 1, 49, 2, velocity=118)

# b: the magpie's glints (E minor pentatonic, high, on off-beats) and the whisk (eighths through Em add9)
GLINTS = [(9, 2.5, 'B6'), (9, 4.5, 'E7'), (10, 3.5, 'G6'), (11, 1.5, 'D7'), (11, 4.5, 'B6'), (12, 2.5, 'A6'),
          (13, 2.5, 'E7'), (13, 4.5, 'G7'), (14, 1.5, 'B6'), (14, 3.5, 'D7'), (15, 2.5, 'G6'), (15, 4.5, 'B6'),
          (16, 1.5, 'E7'), (16, 2.5, 'D7'), (16, 3.5, 'B6'), (16, 4.5, 'A6')]
for bar, beat, p in GLINTS:
    magpie.note(bar, beat, p, 0.5, velocity=72)
WHISK_MINOR = ['E5', 'B5', 'G5', 'F#6', 'E6', 'B5', 'G5', 'B5']
for bar in range(11, 17):
    for k, p in enumerate(WHISK_MINOR):
        whisk.note(bar, 1 + 0.5 * k, p, 0.5, velocity=74 if k % 4 == 0 else 60, gate=0.6)

# ---- c and d: sparkle pop in E major, two bars a chord ----
MAJOR = ['E', 'B', 'C#m', 'A']
for half in (17, 25):
    for i, sym in enumerate(MAJOR):
        chord_sym(half + 2 * i, 1, sym)
HOOK = [
    (1, 1, 'E6', 1), (1, 2, 'B5', 1), (1, 3, 'G#5', .5), (1, 3.5, 'B5', .5), (1, 4, 'E6', 1),
    (2, 1, 'F#6', 2), (2, 3, 'E6', 1), (2, 4, 'B5', 1),
    (3, 1, 'D#6', 1), (3, 2, 'B5', 1), (3, 3, 'F#5', .5), (3, 3.5, 'B5', .5), (3, 4, 'D#6', 1),
    (4, 1, 'F#6', 1), (4, 2, 'D#6', 1), (4, 3, 'B5', 1), (4, 4, 'D#6', 1),
    (5, 1, 'C#6', 1), (5, 2, 'G#5', 1), (5, 3, 'E5', .5), (5, 3.5, 'G#5', .5), (5, 4, 'C#6', 1),
    (6, 1, 'E6', 2), (6, 3, 'D#6', 1), (6, 4, 'C#6', 1),
    (7, 1, 'C#6', 1), (7, 2, 'A5', 1), (7, 3, 'E5', .5), (7, 3.5, 'A5', .5), (7, 4, 'C#6', 1),
    (8, 1, 'B5', 2), (8, 3, 'A5', 1), (8, 4, 'C#6', 1),
]
D_LAST = [(8, 1, 'E6', 1), (8, 2, 'C#6', 1), (8, 3, 'A5', 2)]  # d's last bar lifts to E6 and falls to B, the seam's E5
written = {}
for start, vel in ((17, 90), (25, 100)):
    for bar, beat, p, n in HOOK:
        if start == 25 and bar == 8:
            continue
        lead.note(start + bar - 1, beat, p, n, velocity=vel + (8 if beat == 1 else 0))
        written.setdefault(start + bar - 1, []).append(pitch_of(p, 'lead'))
for bar, beat, p, n in D_LAST:
    lead.note(32, beat, p, n, velocity=108 if beat == 1 else 100)
    written.setdefault(32, []).append(pitch_of(p, 'lead'))

PROG16 = [s for s in MAJOR for _ in range(2)] * 2
against = [written.get(17 + i, []) for i in range(16)]
pad_v = voice_lead(PROG16, voices=3, low=56, high=76, against=against, ceilings=[max(min(a) - 3, 68) for a in against])
hold_common(glitter, pad_v[::2], 8, 62, first_bar=17)
for n in glitter.track['notes']:  # let it go at bar 32: the patch rings long
    n['duration'] = min(n['duration'], 124 - n['on'])
WHISK = {'E': ['E5', 'G#5', 'B5', 'E6'], 'B': ['D#5', 'F#5', 'B5', 'D#6'], 'C#m': ['E5', 'G#5', 'C#6', 'E6'],
         'A': ['E5', 'A5', 'C#6', 'E6']}
for i, sym in enumerate(PROG16):
    bar = 17 + i
    tones = WHISK[sym]
    for k in range(8):
        whisk.note(bar, 1 + 0.5 * k, tones[[0, 1, 2, 3, 2, 1, 2, 3][k]], 0.5, velocity=72 if k % 4 == 0 else 58, gate=0.6)
    if bar >= 25 and bar % 2 == 1:
        magpie.note(bar, 4.5, pitch_of(tones[3], 'm') + 12, 0.5, velocity=70)

# c guitars: ringing major power chords, two bars each; bass on eighths
for i, sym in enumerate(MAJOR):
    root = sym.rstrip('m')
    stab(17 + 2 * i, 1, root, 8, vel=112)
for i, sym in enumerate(PROG16[:8]):
    root = sym.rstrip('m')
    for k in range(1, 8) if i % 2 == 0 else range(8):
        bass.note(17 + i, 1 + 0.5 * k, 28 + FRET[root] + (12 if FRET[root] < 5 else 0), 0.5, velocity=92, gate=0.8)
# d guitars: the riff rebounds, the E pedal with stabs on each chord's root
for i, sym in enumerate(PROG16[8:]):
    bar, root = 25 + i, sym.rstrip('m')
    for k, c in enumerate(['p', 'p', 'R', 'p', 'p', 'R', 'p', 'R']):
        if c == 'p':
            pedal(bar, 1 + 0.5 * k)
        else:
            stab(bar, 1 + 0.5 * k, root, 0.5, vel=118)

# c drums: half-time pop (kick 1 and the and of 2, snare on 3, eighth hats); d: the thrash beat on the crash
for bar in range(17, 25):
    drums.note(bar, 1, 36, 0.5, velocity=112)
    drums.note(bar, 2.5, 36, 0.5, velocity=100)
    drums.note(bar, 3, 38, 1, velocity=114)
    for k in range(8):
        drums.note(bar, 1 + 0.5 * k, 42, 0.5, velocity=80 if k % 2 == 0 else 64)
drums.note(17, 1, 49, 4, velocity=112)
drums.note(21, 1, 57, 4, velocity=108)
for k in range(8):
    drums.note(24, 3 + 0.25 * k, 38, 0.25, velocity=84 + 4 * k) if k > 0 else None
for bar in range(25, 33):
    thrash_beat(bar, cym=57 if bar % 2 else 51)
drums.note(25, 1, 49, 2, velocity=118)

song.project['association'] = association(HERE, (
    'A spider in a burlap cabin weaves a web between a cabbage and a cheese grater, and the whole cabin scrapes. '
    'A magpie sniffs out the shine, flies in with its ruffled feathers full of glitter, whisks the spider into its '
    'backpack and flies off to a bright cove. The spider\'s riff rebounds off the waves.'), [
    {'level': 'form', 'what': 'the magpie flies in: sparkle (bell glints, a whisking arpeggio) enters over the thrash in '
     'b, takes over in c, and both play together in d', 'where': 'bars 9-32'},
    {'level': 'harmony', 'what': 'the cove: E minor (D, C, B and the F half step) turns to E major (E, B, C#m, A)',
     'where': 'a-b, then c-d'},
    {'level': 'sounds', 'what': 'the grater: a bar of tremolo-picked E5 every eight bars; ruffles of glitter: bell, '
     'sparkle pluck and star pad', 'where': 'bars 8, 16; magpie, whisk, glitter'},
    {'level': 'rhythm', 'what': 'rebound: in d the riff\'s pedal bounces between stabs on each chord\'s root, under '
     'the sparkle hook', 'where': 'd'},
])
song.project['style'] = {'primary': 'rock/thrash', 'borrow': {'melody': 'jpop/idol-pop', 'timbre': 'jpop/idol-pop',
                                                               'harmony': 'jpop/idol-pop'}}
song.project['plan'] = {
    'identity': 'an E minor thrash riff that a bright E major sparkle hook flies into',
    'high_point': {'section': 'd', 'means': 'the thrash beat and riff back under the sparkle hook, everything at once'},
    'sections': [
        {'section': 'a', 'sounds': ['gtr_l', 'gtr_r', 'bass', 'drums']},
        {'section': 'b', 'sounds': ['gtr_l', 'gtr_r', 'bass', 'drums', 'magpie', 'whisk'],
         'differs': 'the sparkle enters on top'},
        {'section': 'c', 'sounds': ['gtr_l', 'gtr_r', 'bass', 'drums', 'whisk', 'glitter', 'lead'], 'leads': 'lead',
         'differs': 'E major, half time, the hook'},
        {'section': 'd', 'sounds': ['gtr_l', 'gtr_r', 'bass', 'drums', 'magpie', 'whisk', 'glitter', 'lead'],
         'leads': 'lead', 'differs': 'the thrash beat and riff back under the hook'},
    ],
}
song.project['loop'] = {'start_bar': 0}
song.project['mix']['target_lufs'] = -14
song.project['decisions'] = [
    'outside_chord.accompaniment: in d the riff keeps its palm-muted E pedal under B, C#m and A, a pedal-tone riff as thrash plays it (rock-and-metal.md)',
    'outside_chord.bass: the bass doubles that E pedal',
    'outside_chord.decoration: in b the whisk floats an E minor add9 arpeggio over the riff\'s passing stabs (D, C, B), sparkle laid over the thrash on purpose',
    'parallels: the whisk doubles the bass and the hook at the octave in places; doubled lines, not voices in counterpoint',
    'loop_seam.timbre: the sparkle leaves at the seam and the spider\'s cabin comes back: the loop restarts the story',
    'loop_seam.pitch: E major back to E minor at the seam, meant',
    'highpass:gtr_l: the bass doubles the riff an octave below (rock-and-metal.md, The mix)',
    'highpass:gtr_r: as gtr_l',
]

expression.apply(song.project, {'drums': {'feel_ms': 0}, 'whisk': None, 'magpie': None}, seed=SEED, drift='time')
song.save(HERE / 'song.json')
