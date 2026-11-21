"""Shadow on the Mesa (mix 1: drum and bass into doom). Reworked 2026-11-21 after Chris: the pop too happy, sounds thin,
doom not heavy, the change too abrupt; wants electronic / drum and bass, longer darker intros, more intensity before
the tone changes, more variation in timing. The first draft (pop into doom) is compose_v1.py.

172 BPM, B minor. intro (16): a dark pad and a helicopter pluck thrumming under a low-pass, the break teased through a
high-pass, a reese growing in. a (8): the drop, a chopped two-step break, reese and sub, a dark hook with a triplet.
b (8): the break busier, the hook higher, drop-B guitars ringing under it. c (8): the storm builds: palm-muted chugs,
fills every two bars, a snare roll and a noise rise, one guitar chord left feeding back. d (16): doom in drop B,
chords of one and two bars, kick on each bar and the snare on 3, the low B a bass octave below. The doom's last F#
leans back into the intro at the seam. 56 bars (78 s). Run: python compose.py"""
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
song = Song('Shadow on the Mesa (drum and bass into doom)', bars=56, tempo=172.0, meter=(4, 4), tail_seconds=10,
            config=CONFIG)
song.section('intro', 16, intent='the shadow on the sundial: a dark pad, the helicopter thrumming far off, the break teased')
song.section('a', 8, intent='the drop: chopped two-step break, reese and sub, the dark hook')
song.section('b', 8, intent='the loom of the storm: the break busier, the hook higher, guitars ringing under it')
song.section('c', 8, intent='the storm builds: chugs, fills, a snare roll and a noise rise, one chord feeding back')
song.section('d', 16, intent='the bison: doom in drop B, one- and two-bar chords, the snare on 3, the low B')

PROG8 = ['Bm', 'Bm', 'G', 'G', 'Em', 'Em', 'F#', 'F#']
PROG32 = [PROG8[i % 8] for i in range(40)]  # bars 1-40, the doom has its own
for i in range(0, 40, 2):
    song.harmony(1 + i, 1, PROG32[i])
ROOT = {'Bm': 'B1', 'G': 'G1', 'Em': 'E1', 'F#': 'F#1'}

DROP_B = ['B1', 'F#2', 'B2', 'E3', 'G#3', 'C#4']
FRET = {'B': 0, 'C': 1, 'C#': 2, 'D': 3, 'E': 5, 'F': 6, 'F#': 7, 'G': 8, 'A': 10}

pad = song.part('pad', 'harmony', engine='surge', surge={'preset': 'inigo_kennedy/pads/deep_space_1'}, keys=('C3', 'C6'),
                mix={'level_dbfs': -24, 'reverb_db': -10, 'space': 'hall',
                     'duck': {'by': 'drums', 'keys': [36, 38], 'depth_db': 4, 'attack_ms': 5, 'hold_ms': 20,
                              'release_ms': 180}})
heli = song.part('heli', 'rhythm', engine='surge', surge={'preset': 'slowboat/plucks/little_pluck'}, keys=('E3', 'C6'),
                 mix={'level_dbfs': -27, 'pan': 0.35, 'reverb_db': -16,
                      'filter_sweep': {'type': 'lowpass', 'points': [[0, 600], [64, 600], [96, 4000]], 'resonance': 0.4}})
lead = song.part('lead', 'melody', engine='surge', surge={'preset': 'nick_moritz/leads/some_lead'}, keys=('E4', 'G6'),
                 mix={'level_dbfs': -12, 'reverb_db': -14,
                      'delay': {'beats': 0.75, 'feedback': 0.3, 'send_db': -16, 'ping_pong': True, 'highpass': 500}})
reese = song.part('reese', 'bass', engine='surge', surge={'preset': 'vospi/basses/primitive_reese'}, keys=('E1', 'E3'),
                  mix={'level_dbfs': -21, 'reverb_db': None, 'saturate': 0.35, 'highpass': 70,
                       'filter_sweep': {'type': 'lowpass', 'points': [[32, 300], [63, 1200], [64, 3000]], 'resonance': 0.3}})
sub = song.part('sub', 'bass', engine='synth', synth={'preset': 'sub_bass'}, keys=('A0', 'E2'),
                mix={'level_dbfs': -20, 'reverb_db': None, 'lowpass': 110})
drums = song.part('drums', 'drums', 'rusty 0:0',
                  mix={'level_dbfs': -16, 'reverb_db': -22, 'saturate': 0.25,
                       'filter_sweep': {'type': 'highpass', 'points': [[0, 2500], [62, 1200], [64, 20]], 'resonance': 0.3}})
riser = song.part('riser', 'effect', engine='noise', keys=('C4', 'C4'), mix={'level_dbfs': -24, 'reverb_db': -14})

def heavy(ident, pan, drive):
    return song.part(ident, 'rhythm', 'fsbs_direct 0:0', strings=DROP_B,
                     mix={'level_dbfs': -20, 'pan': pan, 'highpass': 70, 'reverb_db': -18,
                          'amp': {'voice': 'high_gain', 'drive': drive}})

gtr_l = heavy('gtr_l', -0.9, 0.95)
gtr_r = heavy('gtr_r', 0.9, 0.92)
bass = song.part('bass', 'bass', 'bass_darkblack 0:33',
                 mix={'level_dbfs': -18, 'reverb_db': None, 'highpass': 20, 'amp': {'voice': 'bass', 'drive': 0.75}})

# ---- the pad: dark chords held where a voice stays, from bar 1 to the doom ----
hold_common(pad, voice_lead(PROG32[::2], voices=3, low=54, high=71), 8, lambda i: 56 if i < 8 else 64)

# ---- the helicopter: a pluck thrumming the chord, eighths far off, sixteenths from the drop ----
for i, v in enumerate(voice_lead(PROG32, voices=3, low=59, high=78)):
    bar = 1 + i
    v = sorted(v)
    for k in range(16):
        if bar <= 16 and k % 2:
            continue
        heli.note(bar, 1 + 0.25 * k, v[[0, 1, 2, 1][k % 4]], 0.25, velocity=(70 if k % 4 == 0 else 54) + (bar > 16) * 8,
                  gate=0.55)

# ---- the dark hook, a triplet in its fourth bar; b throws its second half up an octave ----
HOOK = [
    (1, 1, 'B4', 1.5), (1, 2.5, 'D5', .5), (1, 3, 'C#5', .75), (1, 3.75, 'B4', .75), (1, 4.5, 'F#4', .5),
    (2, 1, 'F#4', 2), (2, 3.5, 'A4', .5), (2, 4, 'B4', .5), (2, 4.5, 'D5', .5),
    (3, 1, 'D5', 1.5), (3, 2.5, 'B4', .5), (3, 3, 'G4', 1), (3, 4, 'B4', 1),
    (4, 1, 'A4', 2 / 3), (4, 1 + 2 / 3, 'B4', 2 / 3), (4, 2 + 1 / 3, 'D5', 2 / 3), (4, 3, 'B4', 2),
    (5, 1, 'G5', 1.5), (5, 2.5, 'F#5', .5), (5, 3, 'E5', .75), (5, 3.75, 'B4', .75), (5, 4.5, 'C5', .5),  # bar 1 sequenced
    (6, 1, 'B4', 3), (6, 4, 'A4', .5), (6, 4.5, 'G4', .5),
    (7, 1, 'A#4', 1.5), (7, 2.5, 'C#5', .5), (7, 3, 'E5', 1), (7, 4, 'D5', .5), (7, 4.5, 'C#5', .5),
    (8, 1, 'C#5', 2), (8, 3, 'A#4', 1), (8, 4, 'F#4', 1),
]
for start, up, vel in ((17, False, 92), (25, True, 100)):
    for bar, beat, p, n in HOOK:
        k = pitch_of(p, 'lead') + (12 if up and bar >= 5 else 0)
        lead.note(start + bar - 1, beat, k, n, velocity=vel + (8 if beat == 1 else 0))

# ---- reese and sub: a held reese growing in through the intro, then roots with pushes ----
for i in range(8, 40):
    bar = 1 + i
    r = pitch_of(ROOT[PROG32[i]], 'reese')
    if bar <= 16:
        if bar % 2 == 1:
            reese.note(bar, 1, r + 12, 8, velocity=80)
        continue
    for beat, n, off in ((1, 1.5, 0), (2.75, 1.25, 0), (4, 0.5, 12), (4.5, 0.5, 0)):
        reese.note(bar, beat, r + off, n, velocity=104 if beat == 1 else 92)
    sub.note(bar, 1, r, 4, velocity=100)

# ---- the break: teased through a high-pass in bars 9-16, then the drop; the roll and the riser in c ----
for bar in range(9, 37):
    intensity = 0.3 if bar <= 16 else 0.5 if bar <= 24 else 0.7 if bar <= 32 else 0.95
    fill = (bar % 4 == 0) if bar <= 32 else (bar % 2 == 0)
    dnb_break(drums, bar, rng, intensity=intensity, hats=42 if bar <= 24 else 51, fill=fill)
for bar in (17, 25, 33):
    drums.note(bar, 1, 49, 2, velocity=118)
for bar, step in ((37, 1), (38, 0.5), (39, 0.25), (40, 0.25)):  # the roll building into the doom
    for k in range(int(4 / step)):
        if bar == 40 and k >= 12:
            break
        drums.note(bar, 1 + step * k, 38, step, velocity=min(70 + (bar - 37) * 14 + k, 124))
    drums.note(bar, 1, 36, 1, velocity=110)
riser.note(37, 1, 'C4', 16, velocity=100, articulation='rise')

# ---- guitars: ringing chords in b and c's first half, palm-muted chugs, one chord feeding back into the doom ----
def power(bar, beat, root, n, vel=120, palm=False):
    f = FRET[root]
    for g in (gtr_l, gtr_r):
        g.shape(bar, beat, [(6, f), (5, f), (4, f)], n, velocity=vel - (14 if palm else 0), mute='palm' if palm else None)

for i, root in enumerate(['B', 'G', 'E', 'F#']):  # b: ringing chords under the drum and bass
    power(25 + 2 * i, 1, root, 8, vel=84)
for bar in range(33, 39):  # c: palm-muted chugs on each chord's root, eighths then sixteenths
    root = {'Bm': 'B', 'G': 'G', 'Em': 'E', 'F#': 'F#'}[PROG32[bar - 1]]
    step = 0.5 if bar < 37 else 0.25
    for k in range(int(4 / step)):
        power(bar, 1 + step * k, root, step, vel=118 if k % 2 == 0 else 110, palm=True)
power(39, 1, 'F#', 8, vel=122)  # one chord left feeding back into the doom

# ---- d: the doom, drop B ----
DOOM = [(bar + 8, beat, root, n) for bar, beat, root, n in [  # (bar, beat, root, beats), from bar 41
    (33, 1, 'B', 6), (34, 3, 'C', 2), (35, 1, 'B', 4), (36, 1, 'D', 2), (36, 3, 'C', 2),
    (37, 1, 'G', 8), (39, 1, 'F#', 4), (40, 1, 'F', 4),
    (41, 1, 'B', 6), (42, 3, 'C', 2), (43, 1, 'B', 4), (44, 1, 'D', 2), (44, 3, 'E', 2),
    (45, 1, 'F', 8), (47, 1, 'F#', 8)]]
for bar, beat, root, n in DOOM:
    power(bar, beat, root, n, vel=126 if beat == 1 else 118)
    song.harmony(bar, beat, root + '5')
    bass.note(bar, beat, 23 + FRET[root], n, velocity=114)
    sub.note(bar, beat, 23 + FRET[root], n, velocity=96)
for bar in range(41, 57):
    drums.note(bar, 1, 36, 1, velocity=122)
    drums.note(bar, 3, 38, 2, velocity=124)
    if bar % 2 == 1:
        drums.note(bar, 1, 52 if bar in (47, 53) else 49, 4, velocity=114)
    else:
        for beat in (1, 2, 3, 4):
            drums.note(bar, beat, 51, 1, velocity=80)
for bar in (44, 48, 52):
    for k, tom in enumerate([45, 43, 41, 41]):
        drums.note(bar, 4 + 0.25 * k, tom, 0.25, velocity=100 + 4 * k)
pad.note(49, 1, 'B3', 32, velocity=58)

song.project['association'] = association(HERE, (
    'A weekend camp on a mesa at dusk: cotton tents, a basket of licorice and onions. A helicopter thrums far off and '
    'the shadow of a stone sundial grows long across the camp. The storm looms in like cloth off a loom, the '
    'helicopter circles closer, and when it breaks a herd of bison thunders across the mesa, as slow and heavy as '
    'the rock, the rain chiselling the stone.'), [
    {'level': 'form', 'what': 'the sundial: a 16-bar dark intro, a drop, a busier b, a storm that builds through c, '
     'then the doom; each change prepared by the one before', 'where': 'all'},
    {'level': 'rhythm', 'what': 'the helicopter: a pluck thrumming eighths then sixteenths under a low-pass that opens; '
     'the break chopped bar by bar, then the doom\'s kick once a bar', 'where': 'heli, drums'},
    {'level': 'sounds', 'what': 'the loom: drop-B guitars ringing under the drum and bass before they take over; the '
     'bison: the low B on the bass a further octave down', 'where': 'gtr_l, gtr_r, bass'},
    {'level': 'melody', 'what': 'licorice: a dark B minor hook with a triplet and the Phrygian C; b throws its second '
     'half up an octave', 'where': 'lead'},
])
song.project['style'] = {'primary': 'electronic/drum-and-bass', 'borrow': {'timbre': 'rock/doom'}}
song.project['plan'] = {
    'identity': 'a dark B minor drum-and-bass build that collapses into drop-B doom',
    'high_point': {'section': 'd', 'means': 'the doom lands after the snare roll and the riser, on the low B in bar 41'},
    'sections': [
        {'section': 'intro', 'sounds': ['pad', 'heli', 'reese', 'drums']},
        {'section': 'a', 'sounds': ['pad', 'heli', 'lead', 'reese', 'sub', 'drums'], 'leads': 'lead'},
        {'section': 'b', 'sounds': ['pad', 'heli', 'lead', 'reese', 'sub', 'drums', 'gtr_l', 'gtr_r'], 'leads': 'lead',
         'differs': 'the break busier, guitars ringing in, the hook higher'},
        {'section': 'c', 'sounds': ['pad', 'heli', 'reese', 'sub', 'drums', 'gtr_l', 'gtr_r', 'riser'],
         'differs': 'chugs, fills every two bars, the roll and the riser'},
        {'section': 'd', 'sounds': ['gtr_l', 'gtr_r', 'bass', 'sub', 'drums', 'pad'],
         'differs': 'doom: the electronics gone but the sub and a pad drone'},
    ],
}
song.project['loop'] = {'start_bar': 0}
song.project['mix']['target_lufs'] = -14
song.project['mix']['mono_below_hz'] = 120
song.project['decisions'] = [
    'restatement:a: bar 5 sequences bar 1 a third up, and the whole eight-bar hook is restated in b; drum-and-bass leads run long lines',
    'restatement:b: b is the restatement of a, its second half an octave up',
    'vertical: the lead\'s C over the pad (the Phrygian second) and its D over F# (the flat ninth) fall on weak eighths and move on',
    'builtin_preset:sub: a plain sine sub under the reese and the doom bass, for weight alone',
    'outside_chord.accompaniment: the pad\'s low B is a pedal under the doom\'s second phrase, the F tritone and the F# included',
    'loop_seam.pitch: the doom ends on F#, the dominant, and the intro\'s B minor answers it at the seam',
    'loop_seam.timbre: the doom gives way to the dark intro at the seam: the loop starts the storm again',
    'highpass:gtr_l: the bass and sub double the riff below, so the guitars give up their lowest fundamental (rock-and-metal.md, The mix)',
    'highpass:gtr_r: as gtr_l',
]

expression.apply(song.project, {'heli': None, 'drums': {'feel_ms': 0}, 'riser': None, 'reese': {'feel_ms': 0},
                                'sub': None}, seed=SEED, drift='time')
song.save(HERE / 'song.json')
