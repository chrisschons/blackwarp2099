"""Somersault on the Tundra (techno pop 2). Second music pass, Chris 2026-11-21.

F minor electropop at 128 BPM: Fm-Db-Bbm-C, a bass that leapfrogs octaves, a 3+3+2 cartwheel arpeggio, gravel hats;
a hook in b, a snoring breakdown and a pufferfish build in c, the hook and its somersault (upside down) in d.
32 bars (60 s), loops from bar 1. Run: python compose.py"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from _common import CONFIG, association, words  # noqa: E402
from musiclib.builder import Song, pitch_of  # noqa: E402
from musiclib.voicing import voice_lead  # noqa: E402
from musiclib import expression  # noqa: E402

SEED = words(HERE)['seed']
song = Song('Somersault on the Tundra (techno pop)', bars=32, tempo=128.0, meter=(4, 4), tail_seconds=5, config=CONFIG)
song.section('a', 8, intent='the circus warms up: gravel drums, the leapfrog bass, the cartwheel arpeggio')
song.section('b', 8, intent='the hook: the moose does a handstand')
song.section('c', 8, intent='the walrus snores (no kick, a breathing hoover), then the pufferfish inflates: the build')
song.section('d', 8, intent='the hook, then its somersault, upside down and an octave up: the high point')

LOOP4 = ['Fm', 'Db', 'Bbm', 'C']
PROG = LOOP4 * 8
for i, sym in enumerate(PROG):
    song.harmony(1 + i, 1, sym)
ROOT = {'Fm': 'F1', 'Db': 'Db2', 'Bbm': 'Bb1', 'C': 'C2'}

drums = song.part('drums', 'drums', engine='drum_synth', drums=True, kit={'style': '909', 'tune': -1},
                  mix={'level_dbfs': -17, 'reverb_db': -24, 'saturate': 0.3})
gravel = song.part('gravel', 'drums', engine='drum_synth', drums=True, kit={'style': '808', 'decay': 0.7},
                   mix={'level_dbfs': -26, 'reverb_db': -26, 'pan': 0.3,
                        'effects': [{'type': 'bitcrush', 'bits': 6, 'downsample': 4, 'mix': 0.5}]})
duck = {'by': 'drums', 'keys': [36], 'depth_db': 8, 'attack_ms': 5, 'hold_ms': 30, 'release_ms': 210}
bass = song.part('bass', 'bass', engine='surge', surge={'preset': 'luna/basses/better_fm_bass'}, keys=('E1', 'G3'),
                 mix={'level_dbfs': -19, 'reverb_db': None, 'saturate': 0.25, 'duck': dict(duck, depth_db=5)})
arp = song.part('arp', 'rhythm', engine='surge', surge={'preset': 'kyurumi/plucks/bandpass_pluck'}, keys=('C4', 'C6'),
                mix={'level_dbfs': -26, 'reverb_db': -18, 'pan': -0.3, 'duck': duck,
                     'filter_sweep': {'type': 'lowpass', 'points': [[0, 9000], [80, 9000], [80, 500], [96, 12000]],
                                      'resonance': 0.45}})
chords = song.part('chords', 'harmony', engine='surge', surge={'preset': 'zoozither/pads/coldness_2'}, keys=('E3', 'E5'),
                   mix={'level_dbfs': -25, 'reverb_db': -15, 'pan': 0.25, 'duck': duck,
                        'filter_sweep': {'type': 'lowpass', 'points': [[0, 12000], [80, 12000], [80, 400], [96, 12000]],
                                         'resonance': 0.4}})
snore = song.part('snore', 'texture', engine='surge', surge={'preset': 'kuniklo/basses/hoover'}, keys=('C2', 'C4'),
                  mix={'level_dbfs': -24, 'reverb_db': -14,
                       'wow_flutter': {'wow_cents': 30, 'wow_hz': 0.5, 'flutter_cents': 0, 'flutter_hz': 8},
                       'filter_sweep': {'type': 'lowpass', 'points': [
                           [64 + 2 * k, 300 if k % 2 == 0 else 1600] for k in range(9)], 'resonance': 0.3}})
nozzle = song.part('nozzle', 'effect', engine='noise', keys=('C4', 'C4'), mix={'level_dbfs': -26, 'reverb_db': -16})
lead = song.part('lead', 'melody', engine='surge', surge={'preset': 'rozzer/leads/delicious_square'}, keys=('F4', 'F6'),
                 mix={'level_dbfs': -18, 'reverb_db': -16,
                      'delay': {'beats': 0.5, 'feedback': 0.25, 'send_db': -18, 'ping_pong': True, 'highpass': 500}})

# ---- the hook (4 bars) and its somersault (the contour turned upside down), (bar in phrase, beat, pitch, beats) ----
HOOK = [
    (1, 1, 'C5', .5), (1, 1.75, 'C5', .25), (1, 2, 'Ab4', .5), (1, 2.5, 'C5', .5), (1, 3, 'F5', .75), (1, 3.75, 'Eb5', .75), (1, 4.5, 'C5', .5),
    (2, 1, 'Db5', 1), (2, 2, 'Ab4', .5), (2, 2.5, 'F4', .5), (2, 3, 'Ab4', .5), (2, 3.5, 'Db5', .5), (2, 4, 'F5', 1),
    (3, 1, 'Bb4', .5), (3, 1.75, 'Bb4', .25), (3, 2, 'Db5', .5), (3, 2.5, 'F5', .5), (3, 3, 'Bb5', .75), (3, 3.75, 'Ab5', .75), (3, 4.5, 'F5', .5),
    (4, 1, 'E5', 1.5), (4, 2.5, 'G5', .5), (4, 3, 'C5', 1), (4, 4, 'E5', .5), (4, 4.5, 'G5', .5),
]
SOMERSAULT = [
    (1, 1, 'C6', .5), (1, 1.75, 'C6', .25), (1, 2, 'F6', .5), (1, 2.5, 'C6', .5), (1, 3, 'Ab5', .75), (1, 3.75, 'C6', .75), (1, 4.5, 'F5', .5),
    (2, 1, 'F5', 1), (2, 2, 'Ab5', .5), (2, 2.5, 'Db6', .5), (2, 3, 'Ab5', .5), (2, 3.5, 'F5', .5), (2, 4, 'Db5', 1),
    (3, 1, 'F5', .5), (3, 1.75, 'F5', .25), (3, 2, 'Db5', .5), (3, 2.5, 'Bb4', .5), (3, 3, 'F4', .75), (3, 3.75, 'Ab4', .75), (3, 4.5, 'Bb4', .5),
    (4, 1, 'G5', 1.5), (4, 2.5, 'E5', .5), (4, 3, 'G5', 1), (4, 4, 'E5', .5), (4, 4.5, 'C5', .5),
]
written = {}
def play(phrase, first_bar, vel):
    for bar, beat, p, n in phrase:
        k = pitch_of(p, 'lead')
        lead.note(first_bar + bar - 1, beat, k, n, velocity=vel + (10 if beat == 1 else 0))
        written.setdefault(first_bar + bar - 1, []).append(k)

play(HOOK, 9, 88)
play(HOOK, 13, 90)
play(HOOK, 25, 94)
play(SOMERSAULT, 29, 98)

# ---- chords: three voices, an off-beat stab in a, b and d; long in the snore; eighths in the build ----
against = [written.get(1 + i, []) for i in range(len(PROG))]
voicings = voice_lead(PROG, voices=3, low=53, high=74, against=against,
                      ceilings=[max(min(a) - 2, 65) if a else 74 for a in against])
for i, v in enumerate(voicings):
    bar = 1 + i
    if 17 <= bar <= 20:
        chords.chord(bar, 1, v, 4, velocity=64)
    elif 21 <= bar <= 24:
        for k in range(8):
            chords.chord(bar, 1 + 0.5 * k, v, 0.4, velocity=70 + 2 * (bar - 21) + k)
    else:
        for beat in (1.5, 2.5, 3.5, 4.5):
            chords.chord(bar, beat, v, 0.4, velocity=82 if beat == 1.5 else 72)

# ---- the cartwheel: 3+3+2 through the chord's tones, turning over twice a bar ----
WHEEL = [0, 1, 2, 1, 2, 3, 2, 3]
for i, v in enumerate(voice_lead(PROG, voices=4, low=60, high=84)):
    bar = 1 + i
    if 17 <= bar <= 20:
        continue
    v = sorted(v)
    for k in range(16):
        arp.note(bar, 1 + 0.25 * k, v[WHEEL[k % 8]], 0.25, velocity=88 if k % 8 in (0, 3, 6) else 64, gate=0.55)

# ---- leapfrog bass: low and high octaves alternating on 3+3+2 sixteenths ----
STEPS = [0, 3, 6, 8, 11, 14]
for i, sym in enumerate(PROG):
    bar, r = 1 + i, pitch_of(ROOT[sym], 'bass')
    if 17 <= bar <= 20:
        bass.note(bar, 1, r, 4, velocity=86)  # the snore: one long root a bar
        continue
    for j, st in enumerate(STEPS):
        bass.note(bar, 1 + 0.25 * st, r + (12 if j % 2 else 0), 0.5 if j % 2 == 0 else 0.25,
                  velocity=104 if j % 2 == 0 else 88, gate=0.75)

# ---- the snore: a hoover breathing on F, in and out every two beats ----
snore.note(17, 1, 'F3', 8, velocity=90)
snore.note(19, 1, 'F3', 4, velocity=86)
snore.note(20, 1, 'E3', 4, velocity=86)  # the leading tone of the C chord, snorting

# ---- the nozzle: a noise rise through the build ----
nozzle.note(21, 1, 'C4', 16, velocity=100, articulation='rise')

# ---- drums ----
for bar in range(1, 33):
    snoring, build = 17 <= bar <= 20, 21 <= bar <= 24
    if not snoring:
        for beat in (1, 2, 3, 4):
            drums.note(bar, beat, 36, 0.5, velocity=114 if beat == 1 else 106)
    if not snoring and not build:
        for beat in (2, 4):
            drums.note(bar, beat, 39, 0.5, velocity=100)
            drums.note(bar, beat, 38, 0.5, velocity=74)
        for beat in (1.5, 2.5, 3.5, 4.5):
            drums.note(bar, beat, 46, 0.5, velocity=78)
    if not snoring:  # the gravel: crushed sixteenth hats
        for k in range(16):
            gravel.note(bar, 1 + 0.25 * k, 42, 0.25, velocity=78 if k % 4 == 0 else 58 if k % 2 else 66)
    if snoring:
        drums.note(bar, 3, 39, 0.5, velocity=84)  # half time, sleepy
for bar in range(21, 25):  # the pufferfish inflates: snare quarters, eighths, sixteenths
    step = {21: 1, 22: 0.5, 23: 0.25, 24: 0.25}[bar]
    for k in range(int(4 / step)):
        drums.note(bar, 1 + step * k, 38, step, velocity=min(60 + 10 * (bar - 21) + 2 * k, 120))
for bar in (1, 9, 25):
    drums.note(bar, 1, 49, 2, velocity=104)
drums.note(17, 1, 49, 4, velocity=88)
drums.note(16, 4.5, 39, 0.5, velocity=96)
for k, tom in enumerate([50, 47, 45, 43]):  # the last bar cartwheels down the toms
    drums.note(32, 3 + 0.5 * k, tom, 0.5, velocity=96 + 4 * k)

song.project['association'] = association(HERE, (
    'A circus on the tundra: a moose does a handstand on the gravel, a walrus cartwheels, the seals leapfrog each '
    'other and somersault. Halfway through the walrus falls asleep and snores; then a pufferfish is pumped up from a '
    'nozzle until it is round, and the whole troupe comes back in, the moose now upside down. Somebody brought '
    'avocados.'), [
    {'level': 'melody', 'what': 'somersault: the hook\'s contour turned upside down and an octave up, answering the hook in d',
     'where': 'lead bars 29-32'},
    {'level': 'rhythm', 'what': 'leapfrog: a bass jumping octaves on 3+3+2 sixteenths; cartwheel: an arpeggio turning '
     'over in 3+3+2', 'where': 'bass, arp'},
    {'level': 'form', 'what': 'the snore: kick out, one long root a bar, a hoover breathing through a filter; the '
     'pufferfish: everything filtered down and swelling back, a snare build', 'where': 'bars 17-24'},
    {'level': 'sounds', 'what': 'gravel: bitcrushed sixteenth hats and saturated drums; the nozzle: a noise rise; '
     'tundra: a cold pad', 'where': 'gravel, drums, nozzle, chords'},
])
song.project['style'] = {'primary': 'pop/synth-pop', 'borrow': {'rhythm': 'electronic/house', 'form': 'electronic/house'}}
song.project['plan'] = {
    'identity': 'a syncopated F minor hook over Fm-Db-Bbm-C, with a bass that leapfrogs octaves',
    'high_point': {'section': 'd', 'means': 'the somersault: the hook upside down, reaching F6 in bar 29 after the build'},
    'sections': [
        {'section': 'a', 'sounds': ['drums', 'gravel', 'bass', 'arp', 'chords']},
        {'section': 'b', 'sounds': ['drums', 'gravel', 'bass', 'arp', 'chords', 'lead'], 'leads': 'lead'},
        {'section': 'c', 'sounds': ['drums', 'gravel', 'bass', 'arp', 'chords', 'snore', 'nozzle'],
         'differs': 'the snore (no kick, long notes) and the build (filters open, snare roll)'},
        {'section': 'd', 'sounds': ['drums', 'gravel', 'bass', 'arp', 'chords', 'lead'], 'leads': 'lead',
         'register': {'lead': 'higher'}, 'differs': 'the hook answered by its somersault'},
    ],
}
song.project['loop'] = {'start_bar': 0}
song.project['mix']['target_lufs'] = -14
song.project['mix']['mono_below_hz'] = 120
song.project['decisions'] = [
    'parallels: the bass leaps octaves under the hook, and the arpeggio crosses the somersault once; neither is a voice in counterpoint',
    'stiffness:chords: off-beat stabs pumped by the kick are the house/synth-pop chord, the block is the sound; the snore holds them long',
    'loop_seam.timbre: the lead rests through a, so the loop drops back to the groove, the breather',
]

expression.apply(song.project, {'drums': None, 'gravel': None, 'arp': None, 'nozzle': None, 'bass': {'feel_ms': 0}},
                 seed=SEED, drift='time')
song.save(HERE / 'song.json')
