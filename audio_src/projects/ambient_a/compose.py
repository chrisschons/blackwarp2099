"""Balloon over the Coral (ambient, eerie 1). Second music pass, Chris 2026-11-21.

A C# pedal under a knitted pad; a glassy line hoisted one note a bar from G#3 to D#6 and dropped back at the seam, so it
never arrives; a bell that steals the line's notes. 60 BPM, 16 bars (64 s), loops from bar 1. Run: python compose.py"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from _common import CONFIG, association, words  # noqa: E402
from musiclib.builder import Song, pitch_of  # noqa: E402
from musiclib.voicing import voice_lead  # noqa: E402
from musiclib import expression  # noqa: E402

SEED = words(HERE)['seed']
song = Song('Balloon over the Coral (ambient)', bars=16, tempo=60.0, meter=(4, 4), tail_seconds=14, config=CONFIG)
song.section('a', 8, intent='the reef: the C# pedal, the knitted pad, the balloon rising out of the cider-dark water')
song.section('b', 8, intent='the hoist: the balloon climbs past the reef, the harmony slides off the pedal toward G#')

# Two bars a chord, all over a C# pedal: the D chord is the flat II rubbing on it, the G# at the end lifts and lets go.
PROG = ['C#m', 'D', 'C#m', 'Amaj7', 'F#m', 'D', 'Bm', 'G#']
for i, sym in enumerate(PROG):
    song.harmony(1 + 2 * i, 1, sym)

drone = song.part('drone', 'texture', engine='surge', surge={'preset': 'inigo_kennedy/pads/hangars_5'},
                  keys=('C1', 'C4'), mix={'level_dbfs': -27, 'reverb_db': -14, 'lowpass': 1800})
pad = song.part('pad', 'harmony', engine='surge', surge={'preset': 'landosonic/pads/hydrasynth_what_2'},
                keys=('C3', 'C6'), mix={'level_dbfs': -26, 'reverb_db': -10, 'lowpass': 4000, 'space': 'hall'})
balloon = song.part('balloon', 'melody', engine='surge', surge={'preset': 'luna/atmospheres/alias_glass_voice_2'},
                    keys=('E3', 'F6'), mix={'level_dbfs': -23, 'reverb_db': -10, 'space': 'hall'})
magpie = song.part('magpie', 'texture', engine='surge', surge={'preset': 'kinsey_dulcet/bells/bell_labs'},
                   keys=('C5', 'C8'), mix={'level_dbfs': -28, 'reverb_db': -8, 'space': 'hall', 'pan': 0.45,
                                           'delay': {'beats': 1.5, 'feedback': 0.35, 'send_db': -14,
                                                     'ping_pong': True, 'highpass': 600}})

# ---- the pedal: one C# octave for the whole loop (the coral the rest grows on) ----
drone.note(1, 1, 'C#2', 64, velocity=72)
drone.note(1, 1, 'C#3', 64, velocity=52)

# ---- the balloon: one note a bar, always up; the seam drops it back to G#3 ----
BALLOON = ['G#3', 'C#4', 'D4', 'F#4', 'G#4', 'G#4', 'A4', 'B4',
           'C#5', 'C#5', 'D5', 'F#5', 'F#5', 'B5', 'C6', 'D#6']
held = []
for bar, p in enumerate(BALLOON, start=1):
    if held and held[-1][1] == p:
        held[-1][2] += 4
    else:
        held.append([bar, p, 4])
for bar, p, n in held:
    balloon.note(bar, 1, p, n, velocity=70 + 2 * bar)

# ---- the knitted pad: three voices led smoothly, each entering a beat after the one below (stitch by stitch) ----
against = [[pitch_of(BALLOON[2 * i], 'b'), pitch_of(BALLOON[2 * i + 1], 'b')] for i in range(len(PROG))]
voicings = voice_lead(PROG, voices=3, low=52, high=71, against=against)
runs = []  # per voice: [first chord, pitch, chords held]
for i, v in enumerate(voicings):
    for k, p in enumerate(sorted(v)):
        if k < len(runs) and runs[k][-1][1] == p:
            runs[k][-1][2] += 1
        elif k < len(runs):
            runs[k].append([i, p, 1])
        else:
            runs.append([[i, p, 1]])
for k, voice in enumerate(runs):
    for s, p, n in voice:
        start_beat = 1 + 2 * s * 4 + (k if s > 0 else 0)  # the knit: voice k changes k beats late
        end_beat = min(1 + 2 * (s + n) * 4 + k, 64 + 1)
        bar, beat = 1 + (start_beat - 1) // 4, 1 + (start_beat - 1) % 4
        pad.note(bar, beat, p, end_beat - start_beat, velocity=56)

CHORD_PCS = {'C#m': {1, 4, 8}, 'D': {2, 6, 9}, 'Amaj7': {9, 1, 4, 8}, 'F#m': {6, 9, 1}, 'Bm': {11, 2, 6},
             'G#': {8, 0, 3}}

# ---- the magpie: short glints that steal the balloon's pitch two octaves up, at odd places ----
GLINTS = [(2, 3.5, 2), (4, 2.5, 3), (6, 4, 2), (7, 1.5, 1), (10, 3, 3), (12, 2.5, 2), (13, 4.5, 1), (15, 2, 3)]
for bar, beat, count in GLINTS:
    base = pitch_of(BALLOON[bar - 1], 'magpie') + 24
    while base > 96:
        base -= 12
    tones = CHORD_PCS[PROG[(bar - 1) // 2]]
    p = base
    for j in range(count):  # the stolen note, then down the chord's own tones
        magpie.note(bar, beat + 0.5 * j, p, 0.5, velocity=62 - 6 * j)
        p -= 1
        while p % 12 not in tones:
            p -= 1

song.project['association'] = association(HERE, (
    'A balloon tied to a child\'s lunchbox is hoisted up through cider-dark water over a drowned reef station. '
    'Coral has grown over a bicycle reflector and knitted itself through the fringe of a sunken palette; a magpie '
    'that should not be down here picks shiny things off the coral: a pitcher handle, the cap of a flask, a glint '
    'of the balloon. The balloon never reaches the surface.'), [
    {'level': 'form', 'what': 'the hoist: one balloon note a bar, always rising, G#3 to D#6, dropped back at the seam, '
     'so the line never arrives', 'where': 'balloon, all bars'},
    {'level': 'harmony', 'what': 'the coral: a C# pedal under the whole loop, with the flat-II D chord and a G# chord '
     'whose B# rubs on it', 'where': 'drone, pad'},
    {'level': 'rhythm', 'what': 'knit: each pad voice changes a beat after the one below, stitch by stitch',
     'where': 'pad'},
    {'level': 'melody', 'what': 'the magpie: bell glints that steal the balloon\'s current note two octaves up',
     'where': 'magpie'},
    {'level': 'sounds', 'what': 'cider-dark water: low-passed pad and drone, a glass voice for the balloon, a bell '
     'for the reflector glint', 'where': 'all parts'},
])
song.project['style'] = {'primary': 'electronic/ambient', 'borrow': {'harmony': 'horror/drone-dread'}}
song.project['plan'] = {
    'identity': 'a C# pedal and a glass line that rises one note a bar and never arrives',
    'high_point': {'section': 'b', 'means': 'the balloon reaches D#6 over the G# chord in bar 16, then drops at the seam'},
    'sections': [
        {'section': 'a', 'sounds': ['drone', 'pad', 'balloon', 'magpie'], 'leads': 'balloon'},
        {'section': 'b', 'sounds': ['drone', 'pad', 'balloon', 'magpie'], 'leads': 'balloon',
         'register': {'balloon': 'higher'}, 'differs': 'the harmony leaves the C# minor colour for F#m, Bm and G#'},
    ],
}
song.project['loop'] = {'start_bar': 0}
song.project['mix']['target_lufs'] = -18
song.project['decisions'] = [
    'melody_durations:balloon: the balloon is one held note a bar, always rising: the hoist is the line, and the magpie carries the short notes',
    'loop_seam.pitch: the seam is the balloon dropping: G# to C#m, the E arrives with the tonic as it should',
    'vertical: the D against the C# pedal is the flat II on the coral, meant (bars 3-4, 11-12)',
    'outside_chord.accompaniment: the C# pedal holds under every chord, the G# at the end included (horror/drone-dread)',
]

expression.apply(song.project, {'drone': None}, seed=SEED, drift='time')
song.save(HERE / 'song.json')
