"""The Giant Sleeps in the Courtyard (mix 5: doom into ambient). Third music pass, Chris 2026-11-21.

120 BPM written, doom in half time, drop C, C Phrygian. a: the giant trudges, a riff on the low C with its Db and the
Gb tritone. b: the shoulders sag, the riff stretched to half speed, the snare drops away. c: it sits down: the last
chord rings out under the first pads, the drums are gone. d: ambient, C minor pads weaving, balloons drifting up out of
the smog, one sour Db; a noise swell wakes the giant into the seam. 32 bars (64 s). Run: python compose.py"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from _common import CONFIG, association, hold_common, words  # noqa: E402
from musiclib.builder import Song  # noqa: E402
from musiclib.voicing import voice_lead  # noqa: E402
from musiclib import expression  # noqa: E402

SEED = words(HERE)['seed']
song = Song('The Giant Sleeps in the Courtyard (doom into ambient)', bars=40, tempo=120.0, meter=(4, 4),
            tail_seconds=12, config=CONFIG)
song.section('intro', 8, intent='the smog: a ringing drop-C chord swelling, the giant\'s steps on the floor tom, a sub')
song.section('a', 8, intent='the trudge: the riff at half speed, a chord a bar or two, the snare on 3')
song.section('b', 8, intent='the last push: the riff again with double kicks and fills, up to a crash on the tritone')
song.section('c', 8, intent='it sits: the last C rings out under the first pads; the drums are gone')
song.section('d', 8, intent='it sleeps: C minor pads weaving, balloons drifting up through the smog; a swell wakes it')
O = 8   # the ambient half starts 8 bars later than in the first draft

DROP_C = ['C2', 'G2', 'C3', 'F3', 'A3', 'D4']
FRET = {'C': 0, 'Db': 1, 'D': 2, 'Eb': 3, 'F': 5, 'Gb': 6, 'G': 7, 'Ab': 8, 'Bb': 10}

def guitar(ident, pan, drive):
    return song.part(ident, 'rhythm', 'fsbs_direct 0:0', strings=DROP_C,
                     mix={'level_dbfs': -19, 'pan': pan, 'highpass': 70, 'reverb_db': -16, 'space': 'hall',
                          'amp': {'voice': 'high_gain', 'drive': drive}})

gtr_l = guitar('gtr_l', -0.9, 0.97)
gtr_r = guitar('gtr_r', 0.9, 0.93)
bass = song.part('bass', 'bass', 'bass_darkblack 0:33',
                 mix={'level_dbfs': -18, 'reverb_db': None, 'highpass': 20, 'amp': {'voice': 'bass', 'drive': 0.75}})
sub = song.part('sub', 'bass', engine='synth', synth={'preset': 'sub_bass'}, keys=('A0', 'E2'),
                mix={'level_dbfs': -20, 'reverb_db': None, 'lowpass': 100})
drums = song.part('drums', 'drums', 'rusty 0:0', mix={'level_dbfs': -16, 'reverb_db': -12, 'space': 'hall'})
smog = song.part('smog', 'harmony', engine='surge', surge={'preset': 'databroth/pads/drifting_bodies'}, keys=('C3', 'C6'),
                 mix={'level_dbfs': -24, 'reverb_db': -8, 'space': 'hall', 'pan': -0.3})
weave = song.part('weave', 'harmony', engine='surge', surge={'preset': 'giana_brotherz/pads/deep_choir'}, keys=('C3', 'C6'),
                  mix={'level_dbfs': -26, 'reverb_db': -8, 'space': 'hall', 'pan': 0.3})
balloons = song.part('balloons', 'melody', engine='surge', surge={'preset': 'dan_maurer/pads/here_s_your_sine'},
                     keys=('C5', 'C7'), mix={'level_dbfs': -22, 'reverb_db': -6, 'space': 'hall',
                                             'delay': {'beats': 1.5, 'feedback': 0.35, 'send_db': -14, 'ping_pong': True,
                                                       'highpass': 600}})
wake = song.part('wake', 'effect', engine='noise', keys=('C4', 'C4'), mix={'level_dbfs': -26, 'reverb_db': -14})

def power(bar, beat, root, n, vel=120):
    f = FRET[root]
    for g in (gtr_l, gtr_r):
        g.shape(bar, beat, [(6, f), (5, f), (4, f)], n, velocity=vel)
    bass.note(bar, beat, 24 + f, n, velocity=min(vel, 114))
    sub.note(bar, beat, 24 + f, n, velocity=96)
    song.harmony(bar, beat, root + '5')

# ---- intro: one drop-C chord struck every two bars, louder each time; the steps on the floor tom; a rise ----
for k, bar in enumerate((1, 3, 5, 7)):
    for g in (gtr_l, gtr_r):
        g.shape(bar, 1, [(6, 0), (5, 0), (4, 0)], 8, velocity=70 + 14 * k)
    bass.note(bar, 1, 24, 8, velocity=70 + 12 * k)
    drums.note(bar, 1, 41, 1, velocity=84 + 8 * k)
    drums.note(bar + 1, 1, 41, 1, velocity=76 + 8 * k)
    drums.note(bar, 1, 57, 4, velocity=60 + 10 * k)
song.harmony(1, 1, 'C5')
sub.note(5, 1, 'C1', 16, velocity=90)
wake.note(7, 1, 'C4', 8, velocity=88, articulation='rise')

# ---- a and b: the riff at half speed (a chord a bar or two), b with double kicks and fills ----
RIFF = [  # (bar in four, beat, root, beats): the trudge, as first written
    (1, 1, 'C', 2), (1, 3, 'Db', 1), (1, 4, 'C', 1),
    (2, 1, 'Ab', 2), (2, 3, 'G', 2),
    (3, 1, 'C', 2), (3, 3, 'Db', 1), (3, 4, 'Eb', 1),
    (4, 1, 'F', 3), (4, 4, 'Gb', 1),
]
for start in (9, 17):
    for bar, beat, root, n in RIFF:
        t = ((bar - 1) * 4 + beat - 1) * 2
        power(start + t // 4, 1 + t % 4, root, n * 2, vel=126 if t % 4 == 0 else 118)
for bar in range(9, 25):
    drums.note(bar, 1, 36, 0.5, velocity=122)
    if bar >= 17:
        drums.note(bar, 1.5, 36, 0.5, velocity=110)
    drums.note(bar, 3, 38, 2, velocity=124)
    if bar % 2 == 1:
        drums.note(bar, 1, 52 if bar in (15, 23) else 49, 4, velocity=116)
    else:
        for beat in (2, 3, 4):
            drums.note(bar, beat, 51, 1, velocity=82)
for bar in (12, 16, 20):
    for k, tom in enumerate([45, 43, 41, 41]):
        drums.note(bar, 4 + 0.25 * k, tom, 0.25, velocity=100 + 4 * k)
for k, tom in enumerate([47, 47, 45, 45, 43, 43, 41, 41]):  # bar 24: the last push down the toms
    drums.note(24, 3 + 0.25 * k, tom, 0.25, velocity=104 + 2 * k)
power(25, 1, 'C', 16, vel=118)  # c: it sits, the last C rings four bars
drums.note(25, 1, 49, 4, velocity=110)
drums.note(25, 1, 36, 1, velocity=118)

# ---- the ambient: C minor colours held where a voice stays, two pads weaving a beat apart ----
AMB = ['Cm', 'Cm', 'Abmaj7', 'Abmaj7', 'Fm', 'Fm', 'Cm', 'Cm',
       'Cm', 'Cm', 'Abmaj7', 'Abmaj7', 'Fm', 'Db', 'G', 'G']
for i, sym in enumerate(AMB):
    if i >= 1:
        song.harmony(17 + O + i, 1, sym)
v1 = voice_lead(AMB, voices=3, low=55, high=72)
hold_common(smog, v1, 4, lambda i: 54 if i < 4 else 66, first_bar=17 + O)
hold_common(weave, voice_lead(AMB[4:], voices=2, low=63, high=79), 4, 58, stagger=1, first_bar=21 + O)

BALLOONS = [(25, 1, 'G5', 2), (25, 3, 'C6', 4), (26, 3, 'Eb6', 3), (27, 3, 'G6', 2), (28, 1, 'Eb6', 4),
            (29, 1, 'C6', 2), (29, 3, 'Ab5', 2), (30, 1, 'Db6', 2), (30, 3, 'F6', 2), (31, 1, 'D6', 2), (31, 3, 'G5', 2),
            (32, 1, 'B5', 4)]
for bar, beat, p, n in BALLOONS:
    balloons.note(bar + O, beat, p, n, velocity=64)

wake.note(31 + O, 1, 'C4', 8, velocity=90, articulation='rise')  # the giant stirs into the seam

song.project['association'] = association(HERE, (
    'A giant trudges across a sandstone courtyard in the smog, a pot of pickle stew on its sagging shoulder, a '
    'button popping off its coat. It slows, sits down in the middle of the courtyard and falls asleep; balloons '
    'drift up out of the smog, wind weaves through the tassels of its coat. Then it stirs.'), [
    {'level': 'form', 'what': 'the smog: an 8-bar intro of one chord swelling and the giant\'s steps; the trudge at '
     'half speed, its last push, one chord left ringing, then sleep', 'where': 'all'},
    {'level': 'harmony', 'what': 'C Phrygian doom (Db, Gb) settles into C minor pads; pickle: one sour Db chord before '
     'the G that leads back', 'where': 'a-b, c-d'},
    {'level': 'rhythm', 'what': 'the steps: a floor tom every bar in the intro; then the kick, the snare on 3 every bar, double kicks in the last push; then none',
     'where': 'drums'},
    {'level': 'melody', 'what': 'balloons: slow soft notes drifting up through the smog, a delay trailing them',
     'where': 'balloons, d'},
    {'level': 'sounds', 'what': 'smog and weave: two pads entering a beat apart; the wake: a noise swell into the seam',
     'where': 'smog, weave, wake'},
])
song.project['style'] = {'primary': 'rock/doom', 'borrow': {'form': 'electronic/ambient', 'timbre': 'electronic/ambient'}}
song.project['plan'] = {
    'identity': 'a drop-C doom trudge that slows and dissolves into ambient pads',
    'high_point': {'section': 'b', 'means': 'the last push: double kicks, the toms, the crash on the Gb tritone in bar 23'},
    'sections': [
        {'section': 'intro', 'sounds': ['gtr_l', 'gtr_r', 'bass', 'sub', 'drums', 'wake']},
        {'section': 'a', 'sounds': ['gtr_l', 'gtr_r', 'bass', 'sub', 'drums'], 'differs': 'the riff at half speed'},
        {'section': 'b', 'sounds': ['gtr_l', 'gtr_r', 'bass', 'sub', 'drums'], 'differs': 'double kicks, fills, the last push'},
        {'section': 'c', 'sounds': ['gtr_l', 'gtr_r', 'bass', 'sub', 'drums', 'smog', 'weave'],
         'differs': 'one ringing chord, the pads enter'},
        {'section': 'd', 'sounds': ['smog', 'weave', 'balloons', 'wake'], 'leads': 'balloons',
         'differs': 'ambient only, the balloons'},
    ],
}
song.project['loop'] = {'start_bar': 0}
song.project['mix']['target_lufs'] = -15
song.project['decisions'] = [
    'outside_chord.accompaniment: the pads enter with the minor third over the ringing C5: the third the doom never played',
    'pushes: the piece slows and falls asleep; it wants no drive',
    'loop_seam.pitch: the G chord and the wake swell lead back to the C riff',
    'builtin_preset:sub: a plain sine sub under the doom, for weight alone',
    'loop_seam.timbre: the noise swell wakes the giant and the riff starts again at the seam, meant',
    'highpass:gtr_l: the bass doubles the riff an octave below (rock-and-metal.md, The mix)',
    'highpass:gtr_r: as gtr_l',
]

expression.apply(song.project, {'drums': {'feel_ms': 0}, 'wake': None}, seed=SEED, drift='time')
song.save(HERE / 'song.json')
