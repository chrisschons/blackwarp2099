"""Tulips through the Silt (techno pop 1). Second music pass, Chris 2026-11-21.

Bright A Lydian (the D# of a B/A chord) at 124 BPM on a 909: an octave strut bass, a scalloped up-down arpeggio, a
hook etched in b, half erased in c, thrown up an octave in d. 32 bars (62 s), loops from bar 1. Run: python compose.py"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from _common import CONFIG, association, words  # noqa: E402
from musiclib.builder import Song, pitch_of  # noqa: E402
from musiclib.voicing import voice_lead  # noqa: E402
from musiclib import expression  # noqa: E402

SEED = words(HERE)['seed']
song = Song('Tulips through the Silt (techno pop)', bars=32, tempo=124.0, meter=(4, 4), tail_seconds=5, config=CONFIG)
song.section('a', 8, intent='the thaw: kick, strut bass and the scallop arpeggio, the chords opening like a sapling')
song.section('b', 8, intent='the hook etched: the lead enters, clap and sixteenth hats (the shutter)')
song.section('c', 8, intent='the eraser: the hook with half its notes rubbed out, chord stabs in the gaps, kick drops for the inlet')
song.section('d', 8, intent='saffron and lilac: the hook an octave up, everything in, the high point')

LOOP8 = ['A', 'B/A', 'C#m7', 'Dmaj7', 'A', 'B/A', 'F#m7', 'E']
LAST8 = ['A', 'B/A', 'C#m7', 'Dmaj7', 'F#m7', 'B/A', 'Esus4', 'E']
PROG = LOOP8 * 3 + LAST8
for i, sym in enumerate(PROG):
    song.harmony(1 + i, 1, sym)
BASS_ROOT = {'A': 'A1', 'B/A': 'A1', 'C#m7': 'C#2', 'Dmaj7': 'D2', 'F#m7': 'F#1', 'E': 'E1', 'Esus4': 'E1'}

drums = song.part('drums', 'drums', engine='drum_synth', drums=True, kit={'style': '909'},
                  mix={'level_dbfs': -17, 'reverb_db': -24})
duck = {'by': 'drums', 'keys': [36], 'depth_db': 7, 'attack_ms': 5, 'hold_ms': 30, 'release_ms': 200}
bass = song.part('bass', 'bass', engine='surge', surge={'preset': 'a_liv/basses/dynamo_square'}, keys=('E1', 'E3'),
                 mix={'level_dbfs': -21, 'reverb_db': None, 'saturate': 0.3, 'highpass': 35, 'duck': dict(duck, depth_db=5)})
arp = song.part('arp', 'rhythm', engine='surge', surge={'preset': 'factory/plucks/sync_pluck'}, keys=('C4', 'C6'),
                mix={'level_dbfs': -24, 'reverb_db': -18, 'pan': -0.25, 'duck': duck,
                     'delay': {'beats': 0.75, 'feedback': 0.25, 'send_db': -18, 'ping_pong': True, 'highpass': 400}})
chords = song.part('chords', 'harmony', engine='surge', surge={'preset': 'factory/pads/fm_pad'}, keys=('E3', 'E5'),
                   mix={'level_dbfs': -24, 'reverb_db': -16, 'pan': 0.2, 'duck': duck,
                        'filter_sweep': {'type': 'lowpass', 'points': [[0, 350], [32, 9000]], 'resonance': 0.35}})
lead = song.part('lead', 'melody', engine='surge', surge={'preset': 'kuniklo/leads/moogish'}, keys=('F4', 'B6'),
                 mix={'level_dbfs': -18, 'reverb_db': -16,
                      'delay': {'beats': 0.75, 'feedback': 0.3, 'send_db': -17, 'ping_pong': True, 'highpass': 500}})

# ---- the hook: 8 bars, (bar in phrase, beat, pitch, beats) ----
HOOK = [
    (1, 1, 'E5', .5), (1, 1.5, 'E5', .5), (1, 2, 'F#5', .75), (1, 2.75, 'E5', .75), (1, 3.5, 'C#5', .5), (1, 4, 'B4', 1),
    (2, 1, 'D#5', 1.5), (2, 2.5, 'C#5', .5), (2, 3, 'B4', .5), (2, 3.5, 'F#5', 1.5),
    (3, 1, 'E5', .5), (3, 1.5, 'E5', .5), (3, 2, 'G#5', .75), (3, 2.75, 'E5', .75), (3, 3.5, 'C#5', .5), (3, 4, 'B4', 1),
    (4, 1, 'C#5', 1), (4, 2, 'A4', .5), (4, 2.5, 'F#4', 1.5), (4, 4, 'A4', 1),
    (5, 1, 'E5', .5), (5, 1.5, 'E5', .5), (5, 2, 'F#5', .75), (5, 2.75, 'E5', .75), (5, 3.5, 'C#5', .5), (5, 4, 'B4', 1),
    (6, 1, 'D#5', 1.5), (6, 2.5, 'C#5', .5), (6, 3, 'B4', .5), (6, 3.5, 'F#5', 1.5),
    (7, 1, 'A5', .5), (7, 1.5, 'A5', .5), (7, 2, 'G#5', .75), (7, 2.75, 'F#5', .75), (7, 3.5, 'E5', .5), (7, 4, 'C#5', 1),
    (8, 1, 'B4', 2), (8, 3, 'G#4', .5), (8, 3.5, 'B4', .5), (8, 4, 'E5', 1),
]
D_END = [  # d's last three bars follow its own changes (F#m7 . B/A . Esus4 E) and turn down to A at the seam
    (5, 1, 'A5', .5), (5, 1.5, 'A5', .5), (5, 2, 'G#5', .75), (5, 2.75, 'F#5', .75), (5, 3.5, 'E5', .5), (5, 4, 'C#5', 1),
    (6, 1, 'D#6', 1.5), (6, 2.5, 'C#6', .5), (6, 3, 'B5', .5), (6, 3.5, 'F#6', 1.5),
    (7, 1, 'A6', 1.5), (7, 2.5, 'E6', .5), (7, 3, 'B5', 1), (7, 4, 'A5', 1),   # the sus4's A ...
    (8, 1, 'G#5', 2), (8, 3, 'B5', .5), (8, 3.5, 'E6', .5), (8, 4, 'B5', 1),  # ... falls to G#
]
written = {}
for bar, beat, p, n in HOOK:  # b: etched
    lead.note(8 + bar, beat, p, n, velocity=100 if beat == 1 else 88)
    written.setdefault(8 + bar, []).append(pitch_of(p, 'lead'))
for bar, beat, p, n in HOOK:  # c: erased, only the notes on the beat's front half survive, held into the gap
    if beat in (1, 2, 3.5):
        lead.note(16 + bar, beat, p, {1: 1, 2: 1.5, 3.5: 1.5}[beat], velocity=92)
        written.setdefault(16 + bar, []).append(pitch_of(p, 'lead'))
for bar, beat, p, n in [h for h in HOOK if h[0] <= 4] + D_END:  # d: an octave up, the last bars its own
    k = pitch_of(p, 'lead') + (12 if bar <= 4 else 0)
    lead.note(24 + bar, beat, k, n, velocity=108 if beat == 1 else 96)
    written.setdefault(24 + bar, []).append(k)

# ---- the chords: four voices under the lead, led smoothly; held through a, stabbed in b-d ----
against = [written.get(1 + i, []) for i in range(len(PROG))]
ceil = [max(min(a) - 2, 66) if a else 76 for a in against]
voicings = voice_lead(PROG, voices=3, low=52, high=76, against=against, ceilings=ceil)
for i, v in enumerate(voicings):
    bar = 1 + i
    if bar <= 8:
        chords.chord(bar, 1, v, 4, velocity=74)
    elif 17 <= bar <= 24:  # in c the stabs fill the erased gaps
        for beat in (1.5, 2.75, 4.5):
            chords.chord(bar, beat, v, 0.5, velocity=86)
    else:
        for beat in (1, 2.5, 4):
            chords.chord(bar, beat, v, 0.75, velocity=84 if beat == 1 else 76)

# ---- the scallop arpeggio: up and down the chord in sixteenths, 3+3+2 accents ----
SHAPE = [0, 1, 2, 3, 2, 1, 0, 1, 2, 3, 2, 1, 0, 1, 2, 3]
arp_voicings = voice_lead(PROG, voices=4, low=60, high=84)
for i, v in enumerate(arp_voicings):
    bar = 1 + i
    if 21 <= bar <= 24:
        continue  # the inlet: the arpeggio rests with the kick
    v = sorted(v)
    for k, idx in enumerate(SHAPE):
        arp.note(bar, 1 + 0.25 * k, v[idx], 0.25, velocity=86 if k in (0, 6, 12) else 66, gate=0.6)

# ---- the ostrich strut: octave bass on eighths, low on the beat, high on the off-beat ----
for i, sym in enumerate(PROG):
    bar, r = 1 + i, pitch_of(BASS_ROOT[sym], 'bass')
    for k in range(8):
        if 21 <= bar <= 23 and k % 2:
            continue  # thinner through the inlet
        bass.note(bar, 1 + 0.5 * k, r + (12 if k % 2 else 0), 0.5, velocity=100 if k % 2 == 0 else 84, gate=0.7)

# ---- drums: four on the floor; the shutter is the clap and the sixteenth hats ----
for bar in range(1, 33):
    inlet = 21 <= bar <= 24
    for beat in (1, 2, 3, 4):
        if not inlet:
            drums.note(bar, beat, 36, 0.5, velocity=112 if beat == 1 else 104)
        drums.note(bar, beat + 0.5, 46, 0.5, velocity=80 if not inlet else 64)
    if bar >= 5:
        for beat in (2, 4):
            drums.note(bar, beat, 39, 0.5, velocity=98)
    if bar >= 9 and not inlet:
        for k in range(16):
            if k % 4 != 2:
                drums.note(bar, 1 + 0.25 * k, 42, 0.25, velocity=62 if k % 2 else 72)
    if bar % 4 == 0 and not inlet:
        drums.note(bar, 4.75, 39, 0.25, velocity=70)  # a shutter click before the next phrase
for bar in (1, 9, 17, 25):
    drums.note(bar, 1, 49, 2, velocity=100)
for k in range(16):  # bar 24: a snare roll out of the inlet
    drums.note(24, 1 + 0.25 * k, 38, 0.25, velocity=50 + 3 * k)
for k, tom in enumerate([50, 48, 47, 45]):  # bar 32: a short tom run back to the top
    drums.note(32, 3 + 0.5 * k, tom, 0.5, velocity=90 + 4 * k)

song.project['association'] = association(HERE, (
    'Spring at a frozen inlet: the igloo melts into the silt and saffron and lilac tulips push up beside a sapling. '
    'An ostrich struts along the shore past scallop shells while a camera shutter clicks. Someone etches the tune '
    'into the ice, rubs half of it out with an eraser, and the thaw finishes it louder.'), [
    {'level': 'harmony', 'what': 'saffron and lilac: A Lydian, the D# of the B/A chord over the A pedal in the bass',
     'where': 'all, every 4 bars'},
    {'level': 'form', 'what': 'etch and eraser: the hook stated in b, half its notes rubbed out in c (stabs in the gaps), '
     'an octave up in d', 'where': 'lead, bars 9-32'},
    {'level': 'rhythm', 'what': 'the ostrich strut: octave bass on eighths; the scallop: an up-down arpeggio with '
     '3+3+2 accents; the shutter: clap and sixteenth hats', 'where': 'bass, arp, drums'},
    {'level': 'sounds', 'what': 'the sapling: the chords open from a 350 Hz low-pass in the first eight bars; silt: '
     'saturation on the bass', 'where': 'chords bars 1-8, bass'},
    {'level': 'form', 'what': 'the inlet: kick and arpeggio drop out for bars 21-24, a snare roll back in',
     'where': 'bars 21-24'},
])
song.project['style'] = {'primary': 'pop/synth-pop', 'borrow': {'rhythm': 'electronic/house'}}
song.project['plan'] = {
    'identity': 'a two-bar hook over A and B/A (the Lydian D#), an octave strut bass and a scalloped arpeggio',
    'high_point': {'section': 'd', 'means': 'the hook an octave up, reaching A6 in bar 31 over everything'},
    'sections': [
        {'section': 'a', 'sounds': ['drums', 'bass', 'arp', 'chords']},
        {'section': 'b', 'sounds': ['drums', 'bass', 'arp', 'chords', 'lead'], 'leads': 'lead'},
        {'section': 'c', 'sounds': ['drums', 'bass', 'arp', 'chords', 'lead'], 'leads': 'lead',
         'differs': 'the hook half erased, stabs in its gaps, the kick out for four bars'},
        {'section': 'd', 'sounds': ['drums', 'bass', 'arp', 'chords', 'lead'], 'leads': 'lead',
         'register': {'lead': 'higher'}, 'differs': 'the hook an octave up'},
    ],
}
song.project['loop'] = {'start_bar': 0}
song.project['mix']['target_lufs'] = -14
song.project['mix']['mono_below_hz'] = 120
song.project['decisions'] = [
    'outside_chord.melody: the G#5 held in c over F#m7 is its ninth, a colour the erased hook leaves hanging; it falls to F#5 when the hook comes back in d',
    'loop_seam.timbre: the lead rests through a, so the loop drops back to the thaw: the intro groove is the game\'s breather',
]

expression.apply(song.project, {'drums': None, 'arp': None, 'bass': {'feel_ms': 0}}, seed=SEED, drift='time')
song.save(HERE / 'song.json')
