"""Shadow on the Mesa (mix 1: pop into doom). Third music pass, Chris 2026-11-21: "mix the genres, start pop,
transition to doom".

120 BPM throughout. a and b: bright F major pop (clean strummed guitar, bass, a bright synth hook, a pluck thrumming in
sixteenths like a helicopter). c: the sundial's shadow: half time, the relative minor, the hook slowed to half speed,
distorted guitars ringing in under it while the pop peels away layer by layer. d: doom in D Phrygian, drop D. The last
beat snaps back to the pop at the seam. 32 bars (64 s). Run: python compose.py"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from _common import CONFIG, association, words  # noqa: E402
from musiclib.builder import Song  # noqa: E402
from musiclib.voicing import voice_lead  # noqa: E402
from musiclib import expression  # noqa: E402

SEED = words(HERE)['seed']
song = Song('Shadow on the Mesa (pop into doom)', bars=32, tempo=120.0, meter=(4, 4), tail_seconds=8, config=CONFIG)
song.section('a', 8, intent='the weekend picnic: F major pop verse, strummed clean guitar, the helicopter pluck, the hook')
song.section('b', 8, intent='the chorus, the hook higher; the sundial\'s shadow is already moving (the A chord at the end)')
song.section('c', 8, intent='the shadow: half time, D minor, the hook at half speed; distortion enters, the pop peels off')
song.section('d', 8, intent='the bison storm: doom in D Phrygian, drop-D riff, kick in pairs; snaps back at the seam')

PROG = (['F', 'C', 'Dm', 'Bb'] * 2 + ['Bb', 'C', 'Dm', 'Dm', 'Bb', 'C', 'A', 'A'] +
        ['Dm', 'Dm', 'Bb', 'Bb', 'Gm', 'Gm', 'A', 'A'])
for i, sym in enumerate(PROG):
    song.harmony(1 + i, 1, sym)

STANDARD = ['E2', 'A2', 'D3', 'G3', 'B3', 'E4']
DROP_D = ['D2', 'A2', 'D3', 'G3', 'B3', 'E4']
SHAPES = {  # (string, fret), standard tuning
    'F': [(6, 1), (5, 3), (4, 3), (3, 2), (2, 1), (1, 1)], 'C': [(5, 3), (4, 2), (3, 0), (2, 1), (1, 0)],
    'Dm': [(4, 0), (3, 2), (2, 3), (1, 1)], 'Bb': [(5, 1), (4, 3), (3, 3), (2, 3), (1, 1)],
    'A': [(5, 0), (4, 2), (3, 2), (2, 2), (1, 0)], 'Gm': [(6, 3), (5, 5), (4, 5), (3, 3), (2, 3), (1, 3)],
}
ROOT = {'F': 'F1', 'C': 'C2', 'Dm': 'D2', 'Bb': 'Bb1', 'A': 'A1', 'Gm': 'G1'}

clean = song.part('clean', 'rhythm', 'fsbs_direct 0:0', strings=STANDARD,
                  mix={'level_dbfs': -23, 'pan': -0.35, 'reverb_db': -18, 'amp': {'voice': 'clean', 'drive': 0.3}})
heli = song.part('heli', 'rhythm', engine='surge', surge={'preset': 'slowboat/plucks/little_pluck'}, keys=('C4', 'C6'),
                 mix={'level_dbfs': -27, 'pan': 0.35, 'reverb_db': -18})
lead = song.part('lead', 'melody', engine='surge', surge={'preset': 'luna/leads/big_brightness'}, keys=('F4', 'D6'),
                 mix={'level_dbfs': -18, 'reverb_db': -15,
                      'delay': {'beats': 0.75, 'feedback': 0.25, 'send_db': -18, 'highpass': 500}})

def heavy(ident, pan, drive):
    return song.part(ident, 'rhythm', 'fsbs_direct 0:0', strings=DROP_D,
                     mix={'level_dbfs': -20, 'pan': pan, 'highpass': 95, 'reverb_db': -26,
                          'amp': {'voice': 'high_gain', 'drive': drive}})

gtr_l = heavy('gtr_l', -0.9, 0.85)
gtr_r = heavy('gtr_r', 0.9, 0.8)
bass = song.part('bass', 'bass', 'bass_darkblack 0:33',
                 mix={'level_dbfs': -19, 'reverb_db': None, 'highpass': 20, 'amp': {'voice': 'bass', 'drive': 0.4}})
drums = song.part('drums', 'drums', 'rusty 0:0', mix={'level_dbfs': -17, 'reverb_db': -20})

# ---- the hook: a verse statement (a), the chorus (b), the slowed shadow (c) ----
HOOK_A = [
    (1, 1, 'A4', .5), (1, 1.5, 'C5', .5), (1, 2, 'F5', 1), (1, 3, 'E5', .5), (1, 3.5, 'D5', .5), (1, 4, 'C5', 1),
    (2, 1, 'G4', .5), (2, 1.5, 'C5', .5), (2, 2, 'E5', 1.5), (2, 3.5, 'D5', .5), (2, 4, 'C5', 1),
    (3, 1, 'A4', .5), (3, 1.5, 'D5', .5), (3, 2, 'F5', 1), (3, 3, 'E5', .5), (3, 3.5, 'F5', .5), (3, 4, 'A5', 1),
    (4, 1, 'G5', 1.5), (4, 2.5, 'F5', .5), (4, 3, 'D5', 1), (4, 4, 'Bb4', 1),
]
for bar, beat, p, n in HOOK_A:
    lead.note(bar, beat, p, n, velocity=88 if beat == 1 else 80)
for bar, beat, p, n in HOOK_A[:-4]:
    lead.note(bar + 4, beat, p, n, velocity=90 if beat == 1 else 82)
lead.note(8, 1, 'F5', 2, velocity=88)
lead.note(8, 3, 'D5', 2, velocity=80)
CHORUS = [
    (9, 1, 'D5', .5), (9, 1.5, 'F5', .5), (9, 2, 'Bb5', 1.5), (9, 3.5, 'A5', .5), (9, 4, 'F5', 1),
    (10, 1, 'E5', .5), (10, 1.5, 'G5', .5), (10, 2, 'C6', 1.5), (10, 3.5, 'Bb5', .5), (10, 4, 'G5', 1),
    (11, 1, 'A5', 2), (11, 3, 'F5', 1), (11, 4, 'D5', 1),
    (12, 1, 'F5', 1), (12, 2, 'E5', 1), (12, 3, 'D5', 2),
    (13, 1, 'D5', .5), (13, 1.5, 'F5', .5), (13, 2, 'Bb5', 1.5), (13, 3.5, 'A5', .5), (13, 4, 'F5', 1),
    (14, 1, 'E5', .5), (14, 1.5, 'G5', .5), (14, 2, 'C6', 1.5), (14, 3.5, 'Bb5', .5), (14, 4, 'G5', 1),
    (15, 1, 'C#6', 2), (15, 3, 'A5', 1), (15, 4, 'E5', 1),
    (16, 1, 'C#5', 2), (16, 3, 'E5', 1), (16, 4, 'A4', 1),
]
for bar, beat, p, n in CHORUS:
    lead.note(bar, beat, p, n, velocity=98 if beat == 1 else 90)
SHADOW = [  # the hook's head at half speed in D minor, quieter each phrase: the pop leaving
    (17, 1, 'A4', 1), (17, 2, 'D5', 1), (17, 3, 'F5', 2), (18, 1, 'E5', 1), (18, 2, 'D5', 1), (18, 3, 'A4', 2),
    (19, 1, 'Bb4', 1), (19, 2, 'D5', 1), (19, 3, 'F5', 2), (20, 1, 'D5', 2), (20, 3, 'Bb4', 2),
    (21, 1, 'G4', 1), (21, 2, 'Bb4', 1), (21, 3, 'D5', 2), (22, 1, 'C5', 1), (22, 2, 'Bb4', 1), (22, 3, 'G4', 2),
    (23, 1, 'A4', 4), (24, 1, 'C#5', 4),
]
for k, (bar, beat, p, n) in enumerate(SHADOW):
    lead.note(bar, beat, p, n, velocity=86 - k)

# ---- the clean guitar: D . D U . U D U strums in a and b, whole chords dying out in c ----
STRUM = [(1, .5), (2, .5), (2.5, .5), (3.5, .5), (4, .5), (4.5, .5)]
for i, sym in enumerate(PROG[:16]):
    bar = 1 + i
    for beat, n in (STRUM if bar <= 8 else [(1 + 0.5 * k, .5) for k in range(8)]):  # b strums every eighth
        clean.shape(bar, beat, SHAPES[sym], n, velocity=(88 if beat in (1, 2, 4) else 70) + (8 if bar > 8 else 0))
for i, sym in enumerate(PROG[16:20]):
    clean.shape(17 + i, 1, SHAPES[sym], 4, velocity=80 - 8 * i)

# ---- the helicopter: a pluck thrumming the chord in sixteenths, slowing through c (eighths, quarters, gone) ----
for i, v in enumerate(voice_lead(PROG[:24], voices=3, low=62, high=81)):
    bar = 1 + i
    step = 0.25 if bar <= 16 else 0.5 if bar <= 20 else 1.0
    for k in range(int(4 / step)):
        heli.note(bar, 1 + step * k, sorted(v)[k % 3], step, velocity=(74 if k % 4 == 0 else 56) - (bar > 16) * 6,
                  gate=0.6)

# ---- the heavy guitars: ringing power chords from bar 19, the doom riff in d ----
FRET = {'D': 0, 'Eb': 1, 'E': 2, 'F': 3, 'G': 5, 'Ab': 6, 'A': 7, 'Bb': 8, 'C': 10}

def power(bar, beat, root, n, vel=120, palm=False):
    f = FRET[root]
    for g in (gtr_l, gtr_r):
        g.shape(bar, beat, [(6, f), (5, f), (4, f)], n, velocity=vel - (14 if palm else 0), mute='palm' if palm else None)

for bar, root in ((19, 'Bb'), (21, 'G'), (23, 'A')):
    power(bar, 1, root, 8, vel=108 if bar == 19 else 118)
RIFF = [  # (bar, beat, root, beats): the hook's long-short rhythm, slowed into the riff; Eb the Phrygian half step
    (25, 1, 'D', 2), (25, 3, 'Eb', 1), (25, 4, 'D', 1), (26, 1, 'Bb', 3), (26, 4, 'A', 1),
    (27, 1, 'D', 2), (27, 3, 'Eb', 1), (27, 4, 'F', 1), (28, 1, 'Ab', 2), (28, 3, 'G', 2),
    (29, 1, 'Bb', 4), (30, 1, 'A', 4), (31, 1, 'G', 2), (31, 3, 'Eb', 2), (32, 1, 'D', 3),
]
for bar, beat, root, n in RIFF:
    power(bar, beat, root, n, vel=124 if beat == 1 else 114)
    song.harmony(bar, beat, root + '5')
    bass.note(bar, beat, 26 + FRET[root], n, velocity=112)

# ---- bass: rock eighths on the root in a and b, whole notes in c ----
for i, sym in enumerate(PROG[:24]):
    bar = 1 + i
    r = ROOT[sym]
    if bar <= 16:
        for k in range(8):
            bass.note(bar, 1 + 0.5 * k, r, 0.5, velocity=96 if k % 2 == 0 else 82, gate=0.8)
    elif (bar - 17) % 2 == 0:
        bass.note(bar, 1, r, 8, velocity=104)

# ---- drums ----
for bar in range(1, 17):  # pop: kick 1 and 3 (and the and of 2), snare 2 and 4, eighth hats; crash and ride in b
    for beat, v in ((1, 112), (2.5, 96), (3, 106)) + (((4.5, 100),) if bar > 8 else ()):
        drums.note(bar, beat, 36, 0.5, velocity=v)
    for beat in ((2,) if bar == 16 else (2, 4)):
        drums.note(bar, beat, 38, 1, velocity=110)
    cym = 42 if bar <= 8 else 51
    for k in range(8):
        drums.note(bar, 1 + 0.5 * k, cym, 0.5, velocity=82 if k % 2 == 0 else 66)
drums.note(1, 1, 49, 2, velocity=104)
drums.note(9, 1, 49, 2, velocity=110)
for k in range(8):  # bar 16: a snare fill into the shadow
    drums.note(16, 3 + 0.25 * k, 38, 0.25, velocity=78 + 4 * k)
for bar in range(17, 25):  # half time: kick on 1, snare on 3; the bison's floor toms from bar 21
    drums.note(bar, 1, 36, 1, velocity=114)
    drums.note(bar, 3, 38, 1, velocity=114)
    if bar >= 21:
        for k in range(8):
            if k not in (0, 4):
                drums.note(bar, 1 + 0.5 * k, 41, 0.5, velocity=84 + 3 * (bar - 21))
    else:
        for beat in (1, 2, 3, 4):
            drums.note(bar, beat, 51, 1, velocity=78)
drums.note(17, 1, 49, 4, velocity=110)
drums.note(19, 1, 49, 4, velocity=112)
for bar in range(25, 33):  # doom: two kicks a bar (the bison), the snare on 3, crash and china
    if bar == 32:
        break
    drums.note(bar, 1, 36, 0.5, velocity=118)
    drums.note(bar, 1.5, 36, 0.5, velocity=106)
    drums.note(bar, 3, 38, 1, velocity=122)
    drums.note(bar, 1, 52 if bar in (28, 31) else 49, 2, velocity=112)
    for beat in (2, 3, 4):
        drums.note(bar, beat, 51, 1, velocity=84)
drums.note(32, 1, 36, 1, velocity=120)
drums.note(32, 1, 49, 3, velocity=116)
for k in range(4):  # the snap back: a sixteenth snare pickup at full pop speed into bar 1
    drums.note(32, 4 + 0.25 * k, 38, 0.25, velocity=96 + 6 * k)

song.project['association'] = association(HERE, (
    'A weekend picnic on a mesa: a cotton blanket, a basket of licorice and onion rolls, flax-haired kids, a '
    'helicopter thrumming past. The shadow of a stone sundial creeps across the blanket; the sky looms dark, the '
    'picnic is peeled away layer by layer like an onion, and a herd of bison thunders up the mesa in the storm, the '
    'rain chiselling the rock.'), [
    {'level': 'form', 'what': 'the sundial and the onion: the pop is peeled off a layer at a time in c (strums stop, '
     'the helicopter slows, the hook fades) while distortion grows in', 'where': 'bars 17-24'},
    {'level': 'melody', 'what': 'the shadow: the hook\'s head slowed to half speed in D minor; then its long-short '
     'rhythm becomes the doom riff', 'where': 'lead bars 17-24, guitars bars 25-32'},
    {'level': 'rhythm', 'what': 'the helicopter: a pluck thrumming sixteenths that slow to eighths, quarters and stop; '
     'the bison: floor toms, then two kicks a bar', 'where': 'heli, drums'},
    {'level': 'harmony', 'what': 'licorice: F major turns to its relative D minor, then D Phrygian with the Eb and '
     'the Ab tritone', 'where': 'all'},
])
song.project['style'] = {'primary': 'pop/uptempo', 'borrow': {'timbre': 'rock/doom', 'rhythm': 'rock/doom',
                                                               'harmony': 'rock/doom'}}
song.project['plan'] = {
    'identity': 'one hook that starts as F major pop and is slowed into a doom riff',
    'high_point': {'section': 'd', 'means': 'the doom riff arrives in full after the half-time shadow, on the Bb in bar 29'},
    'sections': [
        {'section': 'a', 'sounds': ['clean', 'heli', 'lead', 'bass', 'drums'], 'leads': 'lead'},
        {'section': 'b', 'sounds': ['clean', 'heli', 'lead', 'bass', 'drums'], 'leads': 'lead',
         'register': {'lead': 'higher'}, 'differs': 'the chorus, the hook higher, the ride'},
        {'section': 'c', 'sounds': ['clean', 'heli', 'lead', 'gtr_l', 'gtr_r', 'bass', 'drums'], 'leads': 'lead',
         'differs': 'half time, D minor, the hook slowed, distortion enters'},
        {'section': 'd', 'sounds': ['gtr_l', 'gtr_r', 'bass', 'drums'],
         'differs': 'doom: the pop parts gone, the riff alone'},
    ],
}
song.project['loop'] = {'start_bar': 0}
song.project['mix']['target_lufs'] = -14
song.project['decisions'] = [
    'loop_seam.timbre: the seam is the snap back from doom to the pop picnic, meant: a sixteenth snare pickup and a cut',
    'stiffness:clean: a strummed open-chord guitar; the strum spreads each chord down and up, the block is the instrument',
    'loop_seam.pitch: the same snap: D Phrygian to F major, by design',
    'highpass:gtr_l: the bass doubles the riff an octave below, so the guitars give up their lowest fundamental (rock-and-metal.md, The mix)',
    'highpass:gtr_r: as gtr_l',
]

expression.apply(song.project, {'clean': {'strum': 5}, 'heli': None, 'drums': {'feel_ms': 0}}, seed=SEED, drift='time')
song.save(HERE / 'song.json')
