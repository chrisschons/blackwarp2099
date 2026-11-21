"""Chalk at Dawn (mix 3: eerie ambient into techno pop). Third music pass, Chris 2026-11-21.

124 BPM. a: an empty schoolroom at night, A minor, no beat: a drone, chalk squeaks, a frog's croak in the bass. b: the
abacus starts counting (a rim in quarters, eighths, sixteenths), the croak falls into a pattern, a filter wipes the
pad open, the kick arrives. c: dawn, techno pop in C major (C-G-Am-F), four on the floor, the hook, a hiccup bar.
d: periwinkle sky, everything in. 32 bars (62 s), loops from bar 1. Run: python compose.py"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from _common import CONFIG, association, hold_common, words  # noqa: E402
from musiclib.builder import Song, pitch_of  # noqa: E402
from musiclib.voicing import voice_lead  # noqa: E402
from musiclib import expression  # noqa: E402

SEED = words(HERE)['seed']
song = Song('Chalk at Dawn (ambient into techno pop)', bars=32, tempo=124.0, meter=(4, 4), tail_seconds=10, config=CONFIG)
song.section('a', 8, intent='night in the schoolroom: A minor drone, chalk squeaks, a frog croaking in the cedar trough')
song.section('b', 8, intent='the abacus counts: clicks quicken, the croak becomes a bass line, the pad is wiped open')
song.section('c', 8, intent='dawn: C major techno pop, the hook over C-G-Am-F, a hiccup before d')
song.section('d', 8, intent='the periwinkle sky: everything in, the hook doubled an octave down')

PROG = (['Am', 'Am', 'F', 'F', 'Am', 'Am', 'Dm', 'E'] + ['Am', 'Am', 'F', 'F', 'Dm', 'Dm', 'G', 'G'] +
        ['C', 'G', 'Am', 'F'] * 4)
for i, sym in enumerate(PROG):
    song.harmony(1 + i, 1, sym)
ROOT = {'Am': 'A1', 'F': 'F1', 'Dm': 'D2', 'E': 'E1', 'G': 'G1', 'C': 'C2'}

drone = song.part('drone', 'texture', engine='surge', surge={'preset': 'inigo_kennedy/atmospheres/isolation_2'},
                  keys=('C1', 'C4'), mix={'level_dbfs': -22, 'reverb_db': -12, 'lowpass': 2000})
chalk = song.part('chalk', 'effect', engine='surge', surge={'preset': 'luna/atmospheres/alias_glass_voice_1'},
                  keys=('C6', 'C8'), mix={'level_dbfs': -26, 'reverb_db': -8, 'pan': 0.5})
pad = song.part('pad', 'harmony', engine='surge', surge={'preset': 'jacky_ligon/pads/aliaspace'}, keys=('C3', 'C6'),
                mix={'level_dbfs': -25, 'reverb_db': -12,
                     'filter_sweep': {'type': 'lowpass', 'points': [[0, 500], [32, 500], [64, 9000]], 'resonance': 0.4},
                     'duck': {'by': 'drums', 'keys': [36], 'depth_db': 7, 'attack_ms': 5, 'hold_ms': 30,
                              'release_ms': 200}})
croak = song.part('croak', 'bass', engine='surge', surge={'preset': 'emu/basses/acidy_fm_boy'}, keys=('E1', 'E3'),
                  mix={'level_dbfs': -20, 'reverb_db': -24, 'saturate': 0.2})
abacus = song.part('abacus', 'drums', engine='drum_synth', drums=True, kit={'style': '808', 'decay': 0.6},
                   mix={'level_dbfs': -26, 'reverb_db': -18, 'pan': -0.3})
drums = song.part('drums', 'drums', engine='drum_synth', drums=True, kit={'style': '909'},
                  mix={'level_dbfs': -17, 'reverb_db': -24})
arp = song.part('arp', 'rhythm', engine='surge', surge={'preset': 'factory/plucks/square_blinks'}, keys=('C4', 'C6'),
                mix={'level_dbfs': -25, 'reverb_db': -18, 'pan': 0.3,
                     'delay': {'beats': 0.75, 'feedback': 0.25, 'send_db': -18, 'ping_pong': True, 'highpass': 500}})
lead = song.part('lead', 'melody', engine='surge', surge={'preset': 'factory/leads/panda'}, keys=('C4', 'C6'),
                 mix={'level_dbfs': -16, 'reverb_db': -15,
                      'delay': {'beats': 0.75, 'feedback': 0.25, 'send_db': -18, 'highpass': 500}})

# ---- a: the drone (the night, 16 bars) and the chalk ----
drone.note(1, 1, 'A1', 64, velocity=72)
drone.note(1, 1, 'E2', 32, velocity=54)
CHALK = [(2, 1, 'G#6', 1.5), (4, 3, 'A6', 1), (5, 2.5, 'F7', 0.5), (6, 2, 'D#7', 1), (7, 4, 'E7', 1.5),
         (10, 1, 'G#6', 2), (12, 3, 'F7', 1), (14, 2.5, 'D#7', 0.5)]
for bar, beat, p, n in CHALK:
    chalk.note(bar, beat, p, n, velocity=64)

# ---- the croak: a frog's stray low notes, falling into a pattern in b, churning octaves from bar 13 ----
STRAY = [(2, 3.5, 'A1'), (3, 2, 'A1'), (3, 2.25, 'E1'), (5, 4.5, 'A1'), (6, 1.75, 'A1'), (7, 3, 'D2'),
         (8, 2.5, 'E1'), (8, 2.75, 'E1')]
for bar, beat, p in STRAY:
    croak.note(bar, beat, p, 0.25, velocity=86, gate=0.6)
for bar in range(9, 13):  # a pattern: 3+3+2 on the root
    r = ROOT[PROG[bar - 1]]
    for beat in (1, 1.75, 2.5):
        croak.note(bar, beat, r, 0.5, velocity=92, gate=0.6)
for bar in range(13, 33):  # the churn: octave eighths
    r = pitch_of(ROOT[PROG[bar - 1]], 'croak')
    for k in range(8):
        if bar == 24 and k >= 6:
            continue  # the hiccup
        croak.note(bar, 1 + 0.5 * k, r + (12 if k % 2 else 0), 0.5, velocity=100 if k % 2 == 0 else 86, gate=0.7)

# ---- the pad: the night's chords, held where a voice stays; the filter wipes it open through b ----
hold_common(pad, voice_lead(PROG, voices=3, low=55, high=74), 4, lambda i: 76 if i < 16 else 70)

# ---- the abacus: clicks in quarters, eighths, sixteenths, then a shaker under the dawn ----
for bar in range(9, 33):
    step = 1 if bar <= 10 else 0.5 if bar <= 12 else 0.25
    key = 37 if bar <= 16 else 70
    for k in range(int(4 / step)):
        if bar == 24 and k >= 12:
            continue
        abacus.note(bar, 1 + step * k, key, step, velocity=(80 if k % 4 == 0 else 60) + (bar - 9))

# ---- drums: the kick arrives in bar 15, four on the floor from c, the hiccup in bar 24 ----
for bar in range(15, 33):
    for beat in (1, 2, 3, 4):
        if bar == 24 and beat == 4:
            continue
        drums.note(bar, beat, 36, 0.5, velocity=(96 if bar < 17 else 112) if beat == 1 else (90 if bar < 17 else 104))
    if bar >= 17:
        for beat in (2, 4):
            if not (bar == 24 and beat == 4):
                drums.note(bar, beat, 39, 0.5, velocity=98)
        for beat in (1.5, 2.5, 3.5, 4.5):
            if not (bar == 24 and beat > 4):
                drums.note(bar, beat, 46, 0.5, velocity=80)
for k in range(4):  # the hiccup: four sixteenth kicks and claps, stuttering into d
    drums.note(24, 4 + 0.25 * k, 36 if k % 2 == 0 else 39, 0.25, velocity=100 + 4 * k)
drums.note(17, 1, 49, 2, velocity=104)
drums.note(25, 1, 49, 2, velocity=110)

# ---- the hook (c), then doubled an octave down (d) ----
HOOK = [
    (1, 1, 'E5', .5), (1, 1.5, 'G5', .5), (1, 2, 'C6', .75), (1, 2.75, 'B5', .75), (1, 3.5, 'G5', .5), (1, 4, 'E5', 1),
    (2, 1, 'D5', .5), (2, 1.5, 'G5', .5), (2, 2, 'B5', .75), (2, 2.75, 'A5', .75), (2, 3.5, 'G5', .5), (2, 4, 'D5', 1),
    (3, 1, 'C5', .5), (3, 1.5, 'E5', .5), (3, 2, 'A5', .75), (3, 2.75, 'G5', .75), (3, 3.5, 'E5', .5), (3, 4, 'C5', .5), (3, 4.5, 'E5', .5),
    (4, 1, 'F5', 1.5), (4, 2.5, 'A5', .5), (4, 3, 'G5', 1), (4, 4, 'C5', 1),
]
written = {}
for start in (17, 21, 25, 29):
    for bar, beat, p, n in HOOK:
        b = start + bar - 1
        if b == 24 and beat >= 4:  # the hiccup: the last note stutters in sixteenths
            for k in range(4):
                lead.note(24, 4 + 0.25 * k, p, 0.25, velocity=96)
            continue
        if b == 32 and bar == 4:
            continue
        vel = (92 if start < 25 else 104) + (6 if beat == 1 else 0)
        lead.note(b, beat, p, n, velocity=vel)
        written.setdefault(b, []).append(pitch_of(p, 'lead'))
        if start >= 25:
            lead.note(b, beat, pitch_of(p, 'lead') - 12, n, velocity=vel - 14)
lead.note(32, 1, 'F5', 2, velocity=100)  # the last bar holds F and lets the dawn go back to night
lead.note(32, 1, 'F4', 2, velocity=86)

# ---- the arp: up through the chord in sixteenths from c ----
for i, v in enumerate(voice_lead(PROG[16:], voices=4, low=60, high=79)):
    bar = 17 + i
    v = sorted(v)
    for k in range(16):
        if bar == 24 and k >= 12:
            continue
        arp.note(bar, 1 + 0.25 * k, v[[0, 1, 2, 3, 1, 2, 3, 2][k % 8]], 0.25, velocity=78 if k % 4 == 0 else 60, gate=0.55)

song.project['association'] = association(HERE, (
    'Night in an old schoolroom: chalk squeaks by itself on the board, an abacus sits on the cedar shelf, a frog '
    'croaks in a trough under the window and a gecko watches. At dawn someone wipes the board clean; the abacus '
    'beads start clicking, faster, into a beat; the frog\'s croak churns into a bass line; the frog hiccups once; '
    'the sky turns periwinkle, bright as an eyelash flutter.'), [
    {'level': 'form', 'what': 'night to dawn: no beat in a, the abacus counting in b (quarters, eighths, sixteenths), '
     'the kick arriving at bar 15, techno pop from c', 'where': 'all'},
    {'level': 'harmony', 'what': 'A minor night with an E at the end of a, turning by G to C major dawn (with Am kept '
     'in the loop as the memory of night)', 'where': 'a-b, c-d'},
    {'level': 'sounds', 'what': 'the wipe: a low-pass wiped open on the pad through b; chalk: glass squeaks a semitone '
     'off the chords', 'where': 'pad, chalk'},
    {'level': 'rhythm', 'what': 'the croak: stray low blips become a 3+3+2 pattern, then churning octaves; the hiccup: '
     'a stuttered bar 24', 'where': 'croak, drums, lead'},
])
song.project['style'] = {'primary': 'pop/synth-pop', 'borrow': {'form': 'electronic/ambient', 'harmony': 'horror/drone-dread'}}
song.project['plan'] = {
    'identity': 'a beatless A minor night that is counted into a C major techno-pop dawn',
    'high_point': {'section': 'd', 'means': 'the hook doubled at the octave over every part'},
    'sections': [
        {'section': 'a', 'sounds': ['drone', 'chalk', 'pad', 'croak']},
        {'section': 'b', 'sounds': ['drone', 'chalk', 'pad', 'croak', 'abacus', 'drums'],
         'differs': 'the counting begins and quickens, the filter opens, the kick arrives'},
        {'section': 'c', 'sounds': ['pad', 'croak', 'abacus', 'drums', 'arp', 'lead'], 'leads': 'lead',
         'differs': 'C major, the hook, four on the floor'},
        {'section': 'd', 'sounds': ['pad', 'croak', 'abacus', 'drums', 'arp', 'lead'], 'leads': 'lead',
         'differs': 'the hook doubled at the octave'},
    ],
}
song.project['loop'] = {'start_bar': 0}
song.project['mix']['target_lufs'] = -15
song.project['mix']['mono_below_hz'] = 120
song.project['decisions'] = [
    'outside_chord.accompaniment: the A drone holds through the night (a and b), under b\'s F, Dm and G too; it stops at dawn',
    'outside_chord.decoration: the chalk squeaks are a semitone off the chords on purpose',
    'loop_seam.timbre: the dawn ends and the night returns at the seam, beat and all gone: the loop is a day',
    'loop_seam.pitch: the same: C major back to the A minor night',
    'low_intervals: the drone is a soft, low-passed rumble under the bass, meant',
]

expression.apply(song.project, {'drone': None, 'chalk': None, 'abacus': None, 'drums': None, 'arp': None,
                                'croak': {'feel_ms': 0}}, seed=SEED, drift='time')
song.save(HERE / 'song.json')
