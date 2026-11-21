"""Chalk at Dawn (mix 3: eerie ambient into drum and bass). Reworked 2026-11-21 after Chris: the ambient night is
great; the techno pop was too happy and thin; wants electronic / drum and bass, more intensity before the change, more
variation in timing. The first draft (ambient into C major techno pop) is compose_v1.py.

a: an empty schoolroom at night, A minor, 124 BPM, no beat (kept from the first draft): a drone, chalk squeaks, a
frog's croak in the bass. b: the abacus starts counting and the music speeds up with it, a bar at a time from 124 to
172 BPM; the croak falls into a pattern, a filter wipes the pad open, the kick arrives. c: dawn is a cold one: drum and
bass in A minor, a chopped break, the croak churning over a sub. d: the hook, dotted and in triplets, the break busier.
e: the break falls away, the night's drone comes back, so the seam returns to the dark.
40 bars (about 64 s), loops from bar 1. Run: python compose.py"""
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
ACCEL = [124, 130, 137, 144, 151, 158, 165, 172]   # one step a bar through b, as the abacus counts faster
DECEL = [158, 144, 132, 124]                        # e's last four bars: the night slows the room down again
TEMPO = ([[0, 124]] + [[(8 + j) * 4, bpm] for j, bpm in enumerate(ACCEL) if j > 0] +
         [[(36 + j) * 4, bpm] for j, bpm in enumerate(DECEL)])
song = Song('Chalk at Dawn (ambient into drum and bass)', bars=40, tempo=TEMPO, meter=(4, 4), tail_seconds=12,
            config=CONFIG)
song.section('a', 8, intent='night in the schoolroom: A minor drone, chalk squeaks, a frog croaking in the cedar trough')
song.section('b', 8, intent='the abacus counts and the night speeds up with it; the croak becomes a bass line, the pad opens')
song.section('c', 8, intent='a cold dawn: drum and bass, the chopped break, the croak churning over the sub')
song.section('d', 8, intent='the hook, dotted and in triplets, over a busier break')
song.section('e', 8, intent='the break falls away, the drone returns: back toward the night')

DNB = ['Am', 'Am', 'F', 'F', 'Dm', 'Dm', 'E', 'E']
PROG = ['Am', 'Am', 'F', 'F', 'Am', 'Am', 'Dm', 'E'] + DNB * 4
for i, sym in enumerate(PROG):
    if i == 0 or sym != PROG[i - 1]:
        song.harmony(1 + i, 1, sym)
ROOT = {'Am': 'A1', 'F': 'F1', 'Dm': 'D2', 'E': 'E1'}

drone = song.part('drone', 'texture', engine='surge', surge={'preset': 'inigo_kennedy/atmospheres/isolation_2'},
                  keys=('C1', 'C4'), mix={'level_dbfs': -22, 'reverb_db': -12, 'lowpass': 2000})
chalk = song.part('chalk', 'effect', engine='surge', surge={'preset': 'luna/atmospheres/alias_glass_voice_1'},
                  keys=('C6', 'C8'), mix={'level_dbfs': -26, 'reverb_db': -8, 'pan': 0.5})
pad = song.part('pad', 'harmony', engine='surge', surge={'preset': 'jacky_ligon/pads/aliaspace'}, keys=('C3', 'C6'),
                mix={'level_dbfs': -25, 'reverb_db': -12,
                     'filter_sweep': {'type': 'lowpass', 'points': [[0, 500], [32, 500], [64, 6000], [128, 6000],
                                                                    [160, 900]], 'resonance': 0.4},
                     'duck': {'by': 'drums', 'keys': [36, 38], 'depth_db': 5, 'attack_ms': 5, 'hold_ms': 20,
                              'release_ms': 180}})
croak = song.part('croak', 'bass', engine='surge', surge={'preset': 'emu/basses/acidy_fm_boy'}, keys=('E1', 'E3'),
                  mix={'level_dbfs': -21, 'reverb_db': -24, 'saturate': 0.3, 'highpass': 60})
sub = song.part('sub', 'bass', engine='synth', synth={'preset': 'sub_bass'}, keys=('A0', 'E2'),
                mix={'level_dbfs': -20, 'reverb_db': None, 'lowpass': 110})
abacus = song.part('abacus', 'drums', engine='drum_synth', drums=True, kit={'style': '808', 'decay': 0.6},
                   mix={'level_dbfs': -26, 'reverb_db': -18, 'pan': -0.3})
drums = song.part('drums', 'drums', 'rusty 0:0', mix={'level_dbfs': -16, 'reverb_db': -22, 'saturate': 0.25})
lead = song.part('lead', 'melody', engine='surge', surge={'preset': 'nick_moritz/leads/some_lead'}, keys=('E4', 'C6'),
                 mix={'level_dbfs': -11, 'reverb_db': -14,
                      'delay': {'beats': 0.75, 'feedback': 0.3, 'send_db': -16, 'highpass': 500}})

# ---- a: the drone (the night) and the chalk; the drone returns in e ----
drone.note(1, 1, 'A1', 64, velocity=72)
drone.note(1, 1, 'E2', 32, velocity=54)
drone.note(33, 1, 'A1', 32, velocity=64)
CHALK = [(2, 1, 'G#6', 1.5), (4, 3, 'A6', 1), (5, 2.5, 'F7', 0.5), (6, 2, 'D#7', 1), (7, 4, 'E7', 1.5),
         (10, 1, 'G#6', 2), (12, 3, 'F7', 1), (14, 2.5, 'D#7', 0.5),
         (19, 3, 'G#6', 1), (23, 1, 'F7', 2), (31, 2.5, 'D#7', 1), (34, 1, 'G#6', 2), (36, 3, 'A6', 1),
         (38, 2, 'F7', 1.5)]
for bar, beat, p, n in CHALK:
    chalk.note(bar, beat, p, n, velocity=64)

# ---- the croak: stray low notes, a 3+3+2 pattern in b, then a churning drum-and-bass line ----
STRAY = [(2, 3.5, 'A1'), (3, 2, 'A1'), (3, 2.25, 'E1'), (5, 4.5, 'A1'), (6, 1.75, 'A1'), (7, 3, 'D2'),
         (8, 2.5, 'E1'), (8, 2.75, 'E1')]
for bar, beat, p in STRAY:
    croak.note(bar, beat, p, 0.25, velocity=86, gate=0.6)
for bar in range(9, 17):
    r = ROOT[PROG[bar - 1]]
    for beat in ((1, 1.75, 2.5) if bar < 13 else (1, 1.75, 2.5, 3.5, 4.25)):
        croak.note(bar, beat, r, 0.5, velocity=92, gate=0.6)
CHURN = [(1, 1.5, 0), (2.75, 0.75, 0), (3.5, 0.5, 12), (4, 0.25, 0), (4.5, 0.5, 7)]
for bar in range(17, 37):
    r = pitch_of(ROOT[PROG[bar - 1]], 'croak')
    for beat, n, off in CHURN:
        if off == 7 and r + 7 > 52:
            off = -5
        croak.note(bar, beat, r + off, n, velocity=104 if beat == 1 else 90, gate=0.8)
    sub.note(bar, 1, r, 4, velocity=96)

# ---- the pad: the night's chords held where a voice stays; the filter opens through b and closes in e ----
hold_common(pad, voice_lead(PROG, voices=3, low=55, high=74), 4, lambda i: 76 if i < 16 else 68)

# ---- the abacus: clicks in quarters, eighths, sixteenths as the tempo climbs; then the hats' shaker ----
for bar in range(9, 37):
    step = 1 if bar <= 10 else 0.5 if bar <= 12 else 0.25
    key = 37 if bar <= 16 else 70
    for k in range(int(4 / step)):
        abacus.note(bar, 1 + step * k, key, step, velocity=(80 if k % 4 == 0 else 60) + min(bar - 9, 10))

# ---- drums: a kick counting in bars 15-16, the break from c, busier in d, falling away in e ----
for bar in (15, 16):
    for beat in (1, 2, 3, 4) if bar == 15 else (1, 2, 3, 3.5, 4, 4.5):
        drums.note(bar, beat, 36 if beat < 4 or bar == 15 else 38, 0.5, velocity=100 + 4 * (beat > 2))
for bar in range(17, 37):
    intensity = 0.45 if bar <= 24 else 0.85 if bar <= 32 else 0.5 - 0.1 * (bar - 33)
    dnb_break(drums, bar, rng, intensity=max(intensity, 0.2), hats=42 if bar <= 24 or bar > 32 else 51,
              fill=bar in (20, 24, 28, 30, 32))
for bar in (17, 25):
    drums.note(bar, 1, 49, 2, velocity=118)
drums.note(37, 1, 49, 4, velocity=96)   # a last crash and the beat is gone

# ---- the hook in d: dotted figures and triplets, restated over Dm ----
HOOK = [
    (1, 1, 'E5', .75), (1, 1.75, 'E5', .75), (1, 2.5, 'C5', .5), (1, 3, 'A4', 1), (1, 4, 'B4', .5), (1, 4.5, 'C5', .5),
    (2, 1, 'E5', 2), (2, 3, 'D5', 2 / 3), (2, 3 + 2 / 3, 'C5', 2 / 3), (2, 4 + 1 / 3, 'B4', 2 / 3),
    (3, 1, 'A4', .75), (3, 1.75, 'C5', .75), (3, 2.5, 'F5', 1.5), (3, 4, 'E5', 1),
    (4, 1, 'C5', 3), (4, 4, 'A4', 1),
    (5, 1, 'D5', .75), (5, 1.75, 'F5', .75), (5, 2.5, 'A5', 1.5), (5, 4, 'G5', .5), (5, 4.5, 'F5', .5),
    (6, 1, 'F5', 2), (6, 3, 'E5', 2 / 3), (6, 3 + 2 / 3, 'D5', 2 / 3), (6, 4 + 1 / 3, 'A4', 2 / 3),
    (7, 1, 'G#4', .75), (7, 1.75, 'B4', .75), (7, 2.5, 'D5', .5), (7, 3, 'F5', 1), (7, 4, 'E5', 1),
    (8, 1, 'E5', 4),
]
for bar, beat, p, n in HOOK:
    lead.note(24 + bar, beat, p, n, velocity=100 if beat == 1 else 92)
for bar, beat, p, n in HOOK[:13]:   # e: the hook's first bars once more, fading into the night
    lead.note(32 + bar, beat, p, n, velocity=76 - 2 * bar)

# (the arp that entered with the drop at bar 17, about 0:29, is gone: Chris 2026-11-21)

song.project['association'] = association(HERE, (
    'Night in an old schoolroom: chalk squeaks by itself on the board, an abacus sits on the cedar shelf, a frog '
    'croaks in a trough under the window and a gecko watches. Toward dawn the abacus beads start clicking, faster and '
    'faster, and the room speeds up with them; the dawn that comes is cold and grey, the frog\'s croak churning, the '
    'gecko darting; then the beads stop and the night closes back in, quick as an eyelash.'), [
    {'level': 'form', 'what': 'the abacus counting: the tempo climbs a step a bar from 124 to 172 BPM through b while '
     'the clicks go from quarters to sixteenths', 'where': 'b'},
    {'level': 'harmony', 'what': 'A minor night and a cold A minor dawn (Am, F, Dm, E with its F); no bright key',
     'where': 'all'},
    {'level': 'sounds', 'what': 'the wipe: a low-pass opened on the pad through b and closed again in e; chalk: glass '
     'squeaks a semitone off the chords throughout', 'where': 'pad, chalk'},
    {'level': 'rhythm', 'what': 'the croak: stray low blips, a 3+3+2 pattern, then a churning drum-and-bass line over '
     'a sub; the gecko: dotted figures and triplets in the hook', 'where': 'croak, lead'},
])
song.project['style'] = {'primary': 'electronic/drum-and-bass', 'borrow': {'form': 'electronic/ambient',
                                                                          'harmony': 'horror/drone-dread'}}
song.project['plan'] = {
    'identity': 'a beatless A minor night that is counted, faster and faster, into cold drum and bass',
    'high_point': {'section': 'd', 'means': 'the hook over the busiest break, after the climb in tempo and the drop'},
    'sections': [
        {'section': 'a', 'sounds': ['drone', 'chalk', 'pad', 'croak']},
        {'section': 'b', 'sounds': ['drone', 'chalk', 'pad', 'croak', 'abacus', 'drums'],
         'differs': 'the counting and the tempo climb, the filter opens, the kick arrives'},
        {'section': 'c', 'sounds': ['chalk', 'pad', 'croak', 'sub', 'abacus', 'drums'],
         'differs': 'drum and bass at 172'},
        {'section': 'd', 'sounds': ['chalk', 'pad', 'croak', 'sub', 'abacus', 'drums', 'lead'], 'leads': 'lead',
         'differs': 'the hook, the busier break'},
        {'section': 'e', 'sounds': ['drone', 'chalk', 'pad', 'croak', 'sub', 'abacus', 'drums', 'lead'],
         'leads': 'lead', 'differs': 'the break thinning, the drone back, everything stops by bar 37'},
    ],
}
song.project['loop'] = {'start_bar': 0}
song.project['mix']['target_lufs'] = -15
song.project['mix']['mono_below_hz'] = 120
song.project['decisions'] = [
    'outside_chord.accompaniment: the A drone holds through the night (a and b) and again in e, under the F, Dm and E too',
    'outside_chord.decoration: the chalk squeaks are a semitone off the chords on purpose',
    'loop_seam.timbre: e lets the beat fall away so the seam returns to the night; its last bars slow back to 124',
    'loop_seam.pitch: the E chord at the end turns to the night\'s A minor at the seam, its C included',
    'builtin_preset:sub: a plain sine sub under the croak, for weight alone',
    'low_intervals: the drone is a soft, low-passed rumble under the bass, meant',
]

expression.apply(song.project, {'drone': None, 'chalk': None, 'abacus': None, 'drums': {'feel_ms': 0},
                                'croak': {'feel_ms': 0}, 'sub': None}, seed=SEED, drift='time')
song.save(HERE / 'song.json')
