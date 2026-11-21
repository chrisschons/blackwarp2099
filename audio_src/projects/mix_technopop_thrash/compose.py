"""The Steamroller on Mailbox Street (mix 4: drum and bass into thrash). Reworked 2026-11-21 after Chris: the techno pop
too happy and thin; wants electronic / drum and bass, longer darker intros, more intensity before the change, more
variation in timing. The first draft (techno pop into thrash) is compose_v1.py.

172 BPM, E minor with the Phrygian F. One riff all the way (E pedal, G, the Bb tritone, A). intro (8): the riff on a
reese under a closed low-pass, the break teased through a high-pass, bitcrushed ticks. a (8): the drop, chopped
two-step break, reese and sub. b (8): the grit double, a dark hook with triplets, palm-muted guitars creeping in.
c (8): the steamroller gathers: fills every two bars, the guitars louder, a snare roll; bar 32 is the hinge, the riff
alone in unison. d (8): thrash, the guitars take the riff on the thrash beat. e (8): double kick with the break's
snare chops layered over it and the hook once more, then a drop to the intro's darkness at the seam.
48 bars (67 s), loops from bar 1. Run: python compose.py"""
import random
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from _common import CONFIG, association, dnb_break, words  # noqa: E402
from musiclib.builder import Song, pitch_of  # noqa: E402
from musiclib import expression  # noqa: E402

SEED = words(HERE)['seed']
rng = random.Random(SEED)
song = Song('The Steamroller on Mailbox Street (drum and bass into thrash)', bars=48, tempo=172.0, meter=(4, 4),
            tail_seconds=8, config=CONFIG)
song.section('intro', 8, intent='the street at night: the riff on a closed reese, the break teased, bitcrushed ticks')
song.section('a', 8, intent='the drop: chopped two-step break, the reese riff over a sub')
song.section('b', 8, intent='gritty: the bitcrushed double, the dark hook, guitars creeping in palm-muted')
song.section('c', 8, intent='the steamroller gathers: fills, louder guitars, a roll; bar 32 the hinge, the riff alone')
song.section('d', 8, intent='the steamroller: thrash, guitars on the riff, the thrash beat')
song.section('e', 8, intent='the brawl in the mud: double kick, the break\'s snares chopped over it, the hook once more')

CHORDS4 = ['Em', 'Em', 'C', 'D']
STANDARD = ['E2', 'A2', 'D3', 'G3', 'B3', 'E4']
FRET = {'E': 0, 'F': 1, 'G': 3, 'A': 5, 'Bb': 6, 'B': 7, 'C': 8, 'D': 10}
RIFF = ['E', 'E', 'G', 'E', 'E', 'Bb', 'A', 'G']    # eighths; 'E' is the pedal
for bar in range(1, 49):
    if bar == 1 or CHORDS4[(bar - 1) % 4] != CHORDS4[(bar - 2) % 4]:
        song.harmony(bar, 1, CHORDS4[(bar - 1) % 4])

reese = song.part('reese', 'bass', engine='surge', surge={'preset': 'vospi/basses/primitive_reese'}, keys=('C1', 'C4'),
                  mix={'level_dbfs': -19, 'reverb_db': None, 'saturate': 0.35, 'highpass': 60,
                       'filter_sweep': {'type': 'lowpass', 'points': [[0, 350], [31, 900], [32, 5000]], 'resonance': 0.35}})
sub = song.part('sub', 'bass', engine='synth', synth={'preset': 'sub_bass'}, keys=('A0', 'E2'),
                mix={'level_dbfs': -20, 'reverb_db': None, 'lowpass': 110})
grit = song.part('grit', 'rhythm', engine='surge', surge={'preset': 'giana_brotherz/basses/tech_cabinet'},
                 keys=('C2', 'C5'), mix={'level_dbfs': -25, 'reverb_db': -26, 'saturate': 0.5, 'highpass': 200,
                                         'effects': [{'type': 'bitcrush', 'bits': 5, 'downsample': 6, 'mix': 0.7}]})
pad = song.part('pad', 'harmony', engine='surge', surge={'preset': 'bluelight/pads/white_room'}, keys=('C3', 'C6'),
                mix={'level_dbfs': -26, 'reverb_db': -10, 'space': 'hall'})
def guitar(ident, pan, drive):
    return song.part(ident, 'rhythm', 'fsbs_direct 0:0', strings=STANDARD,
                     mix={'level_dbfs': -21, 'pan': pan, 'highpass': 90, 'reverb_db': -30, 'eq': [[750, -3]],
                          'amp': {'voice': 'high_gain', 'drive': drive}})

doom = song.part('doom', 'melody', 'fsbs_direct 0:0', strings=STANDARD,
                 mix={'level_dbfs': -15, 'pan': 0.0, 'highpass': 80, 'reverb_db': -12, 'space': 'hall',
                      'amp': {'voice': 'high_gain', 'drive': 0.97}})
gtr_l = guitar('gtr_l', -0.9, 0.9)
gtr_r = guitar('gtr_r', 0.9, 0.85)
bass = song.part('bass', 'bass', 'bass_darkblack 0:33',
                 mix={'level_dbfs': -19, 'reverb_db': None, 'highpass': 30, 'amp': {'voice': 'bass', 'drive': 0.65}})
drums = song.part('drums', 'drums', 'rusty 0:0',
                  mix={'level_dbfs': -16, 'reverb_db': -24, 'saturate': 0.2,
                       'filter_sweep': {'type': 'highpass', 'points': [[0, 2200], [30, 900], [32, 20]], 'resonance': 0.3}})
ticks = song.part('ticks', 'drums', engine='drum_synth', drums=True, kit={'style': '808', 'decay': 0.5},
                  mix={'level_dbfs': -27, 'reverb_db': -20, 'pan': 0.35,
                       'effects': [{'type': 'bitcrush', 'bits': 6, 'downsample': 5, 'mix': 0.6}]})

# ---- the riff bar by bar: reese (intro-c), grit (b-c, e), guitars (palm-muted from b, open from d) ----
def riff_bar(bar, use_reese, gritty, guitars, real_bass):
    sym = CHORDS4[(bar - 1) % 4]
    cells = RIFF if sym == 'Em' else [sym.rstrip('m')] * 8
    for k, root in enumerate(cells):
        beat = 1 + 0.5 * k
        f = FRET[root]
        if use_reese:
            reese.note(bar, beat, 28 + f + (12 if root != 'E' and sym == 'Em' else 0), 0.5,
                       velocity=106 if root != 'E' else 94, gate=0.8)
        if gritty:
            grit.note(bar, beat, 40 + f, 0.5, velocity=94, gate=0.6)
        if guitars:
            for g in (gtr_l, gtr_r):
                if root == 'E' and sym == 'Em':
                    g.fret(bar, beat, 6, 0, 0.5, velocity=guitars - 6, mute='palm')
                else:
                    g.shape(bar, beat, [(6, f), (5, f + 2), (4, f + 2)], 0.5,
                            velocity=guitars - (0 if k % 2 == 0 else 6), mute='palm' if guitars < 112 else None)
        if real_bass:
            bass.note(bar, beat, 28 + f, 0.5, velocity=106, gate=0.75 if root == 'E' else None)

for bar in range(1, 49):
    sec = 'iabcde'[(bar - 1) // 8]
    riff_bar(bar, use_reese=sec in 'iabc', gritty=sec in 'bce',
             guitars=None if sec in 'ia' else 96 if sec == 'b' else 108 if sec == 'c' else 122,
             real_bass=sec in 'de' or bar == 32)
    if sec in 'abc':
        sub.note(bar, 1, 28 + FRET[CHORDS4[(bar - 1) % 4].rstrip('m')], 4, velocity=96)

# ---- the pad: dark, long, under the intro and the drum and bass ----
PAD = {'Em': ['E4', 'G4'], 'C': ['E4', 'G4', 'C5'], 'D': ['D4', 'F#4', 'A4']}  # no B: the riff's Bb rubs on it
for start in range(1, 17, 4):   # the pad gives way when the doom guitar enters
    pad.chord(start, 1, PAD['Em'], 8, velocity=60)
    pad.chord(start + 2, 1, PAD['C'], 4, velocity=58)
    pad.chord(start + 3, 1, PAD['D'], 4, velocity=58)

# ---- bitcrushed ticks: the intro's clock, in uneven groups (3+3+2, then 3+3+3+3+2+2) ----
for bar in range(1, 25):
    steps = [0, 3, 6, 8, 11, 14] if bar <= 8 else [0, 3, 6, 9, 12, 14]
    for s in steps:
        ticks.note(bar, 1 + 0.25 * s, 37, 0.25, velocity=72 if s == 0 else 58)

# ---- the break: teased (high-passed) in the intro, the drop in a, busier through c; the roll and the hinge ----
for bar in range(1, 31):
    intensity = 0.3 if bar <= 8 else 0.5 if bar <= 16 else 0.7 if bar <= 24 else 0.95
    fill = bar % 4 == 0 if bar <= 24 else bar % 2 == 0
    dnb_break(drums, bar, rng, intensity=intensity, hats=42 if bar <= 16 else 51, fill=fill)
for bar in (9, 17, 25):
    drums.note(bar, 1, 49, 2, velocity=118)
for k in range(16):   # bar 31: a sixteenth snare roll into the hinge
    drums.note(31, 1 + 0.25 * k, 38, 0.25, velocity=min(70 + 3 * k, 124))
for k in range(8):    # bar 32, the hinge: kick and snare on the riff's eighths, together
    drums.note(32, 1 + 0.5 * k, 36 if RIFF[k] == 'E' else 38, 0.5, velocity=120)

# ---- d and e: the thrash beat; double kick in e with the break's snares chopped over it ----
for bar in range(33, 49):
    for k in range(8):
        drums.note(bar, 1 + 0.5 * k, 51 if bar < 41 else 57 if k % 2 == 0 else 51, 0.5, velocity=88 if k % 2 == 0 else 74)
    if bar < 41:
        for k in range(8):
            drums.note(bar, 1 + 0.5 * k, 36 if k % 2 == 0 else 38, 0.5, velocity=114 if k % 2 == 0 else 110)
    else:
        for k in range(16):
            drums.note(bar, 1 + 0.25 * k, 36, 0.25, velocity=108 if k % 2 == 0 else 96)
        _, snares, ghosts = rng.choice([((), (4, 12), (7, 15)), ((), (4, 9, 12), (14,)), ((), (4, 12), (2, 10))])
        for s in snares + ghosts:
            drums.note(bar, 1 + 0.25 * s, 38, 0.25, velocity=120 if s in (4, 12) else 84)
for bar in (33, 41):
    drums.note(bar, 1, 49, 2, velocity=120)
drums.note(37, 1, 52, 1, velocity=112)
drums.note(48, 4.5, 52, 0.5, velocity=112)

# ---- where the melody was: long dark doom chords on a third guitar, in b and again over the thrash in e ----
DOOM = [  # (bar in eight, beat, root, beats): one and two bars a chord, the Phrygian F and the Bb tritone
    (1, 1, 'E', 8), (3, 1, 'C', 4), (4, 1, 'D', 4),
    (5, 1, 'E', 6), (6, 3, 'F', 2), (7, 1, 'C', 4), (8, 1, 'Bb', 3), (8, 4, 'A', 1),
]
for start, vel in ((17, 112), (41, 124)):
    for bar, beat, root, n in DOOM:
        f = FRET[root]
        doom.shape(start + bar - 1, beat, [(5, f + 7), (3, f + 9)],
                   n, velocity=vel if beat == 1 else vel - 6)
bend = []
for start in (17, 41):   # a slow quarter-tone sag at the end of each long chord, then back
    for bar, beat, root, n in DOOM:
        if n >= 4:
            t = (start + bar - 2) * 4 + beat - 1
            bend += [[t, 0.0], [t + n - 1.5, 0.0], [t + n - 0.25, -0.5], [t + n - 0.02, 0.0]]
doom.track['performance']['bend'] = sorted(bend)
doom.track['performance']['bend_range'] = 2

song.project['association'] = association(HERE, (
    'Mailbox Street at night: ruler-straight, igloo-white houses, tassels on the porch lamps, pinecones and basil in '
    'square pots, a waffle-iron light ticking in every window. A steamroller idles at the end of the street, its '
    'engine growing; it swings in on a broken hinge, flattens it all into gritty mud, and the street becomes a hockey '
    'brawl.'), [
    {'level': 'form', 'what': 'the steamroller idling, then gathering: an 8-bar dark intro, the drop, the grit, the '
     'build with a roll, the hinge bar (the riff alone in unison), then thrash', 'where': 'all'},
    {'level': 'melody', 'what': 'one riff (E pedal, G, the Bb tritone, A) on the reese, then the bitcrushed double, '
     'then the guitars', 'where': 'reese, grit, gtr_l, gtr_r'},
    {'level': 'rhythm', 'what': 'the waffle-iron ticks in uneven 3+3+2 groups; the break chopped bar by bar; the '
     'brawl: double kick with the break\'s snares chopped over it', 'where': 'ticks, drums'},
    {'level': 'sounds', 'what': 'gritty: a bitcrushed double of the riff; the reese opening from a closed low-pass '
     'through the first four sections', 'where': 'grit, reese'},
])
song.project['style'] = {'primary': 'electronic/drum-and-bass', 'borrow': {'rhythm': 'rock/thrash', 'timbre': 'rock/thrash'}}
song.project['plan'] = {
    'identity': 'one E-pedal riff with a tritone, carried from a reese bass in drum and bass to thrash guitars',
    'high_point': {'section': 'e', 'means': 'double kick and chopped snares under the long doom chords'},
    'sections': [
        {'section': 'intro', 'sounds': ['reese', 'pad', 'ticks', 'drums']},
        {'section': 'a', 'sounds': ['reese', 'sub', 'pad', 'ticks', 'drums']},
        {'section': 'b', 'sounds': ['reese', 'sub', 'grit', 'ticks', 'drums', 'gtr_l', 'gtr_r', 'doom'],
         'leads': 'doom', 'differs': 'the grit, long doom chords, palm-muted guitars'},
        {'section': 'c', 'sounds': ['reese', 'sub', 'grit', 'drums', 'gtr_l', 'gtr_r', 'bass'],
         'differs': 'busier, louder guitars, the roll, the hinge'},
        {'section': 'd', 'sounds': ['gtr_l', 'gtr_r', 'bass', 'drums'], 'differs': 'thrash'},
        {'section': 'e', 'sounds': ['gtr_l', 'gtr_r', 'bass', 'grit', 'drums', 'doom'], 'leads': 'doom',
         'differs': 'double kick, chopped snares, the doom chords over it'},
    ],
}
song.project['loop'] = {'start_bar': 0}
song.project['mix']['target_lufs'] = -14
song.project['mix']['mono_below_hz'] = 120
song.project['decisions'] = [
    'outside_chord.melody: the doom chords\' F (the Phrygian second over the E pedal) and Bb (the tritone, leading into the next section) are meant',
    'vertical: the doom chords hold E over the riff\'s chromatic stabs and the F over the E pedal: the rub of doom over a moving riff, meant',
    'low_intervals: the sub holds the root under the reese\'s riff; a drum-and-bass low end, its rub meant and low-passed',
    'vertical: the hook\'s C and F over the pad are the Phrygian colours on weak eighths, moving on',
    'low_intervals: the sub holds the root under the reese\'s riff; a drum-and-bass low end, its rub meant and low-passed',
    'stiffness:pad: a held dark bed under the break; its block chords are the bed, the riff and the hook move',
    'outside_chord.accompaniment: the riff\'s G, Bb and A stabs over the E pedal are thrash\'s chromatic, tritone riff over the Em bar (rock-and-metal.md)',
    'outside_chord.bass: the reese and the bass double that riff',
    'parallels: the riff parts double each other on purpose',
    'loop_seam.timbre: the brawl cuts back to the street at night at the seam: the loop starts the story again',
    'builtin_preset:sub: a plain sine sub under the reese, for weight alone',
    'highpass:gtr_l: the bass doubles the riff an octave below (rock-and-metal.md, The mix)',
    'highpass:gtr_r: as gtr_l',
]

expression.apply(song.project, {'drums': {'feel_ms': 0}, 'ticks': None, 'grit': None, 'reese': {'feel_ms': 0},
                                'sub': None}, seed=SEED, drift='time')
song.save(HERE / 'song.json')
