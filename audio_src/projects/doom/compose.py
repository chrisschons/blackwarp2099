"""Gondola over the Pit (swarm room, doom): PLAN.md M3 starter 2, redone as doom metal (Chris, 2026-11-20).

D minor, 120 BPM written, half time and slower; 16 bars (32 s), loops from bar 1. Drop-D guitars through a high-gain
amp, a five-string bass on the same riff, a rock kit. Run: python compose.py (writes song.json)."""
import json
import sys
from pathlib import Path

SKILL = Path.home() / '.claude/plugins/cache/music-skill/music-skill/0.9.0/skills/music-production/scripts'
sys.path.insert(0, str(SKILL))
from musiclib.builder import Song  # noqa: E402
from musiclib import expression  # noqa: E402

HERE = Path(__file__).resolve().parent
association = json.loads((HERE / 'association.json').read_text())

song = Song('Gondola over the Pit (swarm room, doom)', bars=16, tempo=120.0, meter=(4, 4), tail_seconds=9,
            config=Path.home() / 'Dev/music-tools/local-config.studio.json')
song.section('a', 8, intent='the winch: the riff on the low D, its half step and the tritone drawn like a bingo ball')
song.section('b', 8, intent='it unfurls into ringing chords, slower still, then buckles into 3+3+2 chugs and turns on A')

DROP_D = ['D2', 'A2', 'D3', 'G3', 'B3', 'E4']
FRET = {'D': 0, 'Eb': 1, 'F': 3, 'G': 5, 'Ab': 6, 'A': 7, 'Bb': 8, 'C': 10}

# The riff: (bar, beat, root, beats, accent, palm). One-finger power chords on the three low strings in drop D.
RIFF_A = [
    (1, 1, 'D', 2, True, False), (1, 3, 'D', 1, False, False), (1, 4, 'Eb', 1, False, False),
    (2, 1, 'D', 3, True, False), (2, 4, 'F', 1, False, False),
    (3, 1, 'D', 2, True, False), (3, 3, 'Eb', 1, False, False), (3, 4, 'D', 1, False, False),
    (4, 1, 'Ab', 2, True, False), (4, 3, 'G', 2, False, False),   # bingo: the tritone drawn
]
RIFF = list(RIFF_A) + [(b + 4, beat, r, n, acc, pm) for b, beat, r, n, acc, pm in RIFF_A[:-2]] + [
    (8, 1, 'Bb', 2, True, False), (8, 3, 'A', 2, False, False),
    (9, 1, 'Bb', 8, True, False),                                  # unfurl: rings two bars
    (11, 1, 'A', 4, True, False), (12, 1, 'G', 4, True, False),    # the winch lowers it
    (13, 1, 'Eb', 4, True, False),
] + [(bar, beat, 'D', n, beat == 1, True)                          # buckle: palm-muted 3+3+2
     for bar in (14, 15) for beat, n in ((1, 1.5), (2.5, 1.5), (4, 1))] + [
    (16, 1, 'A', 4, True, False),                                  # turns on A, back to D at the seam
]
for bar, beat, root, n, acc, pm in RIFF:
    song.harmony(bar, beat, root + '5')

def guitar(ident, pan, drive):
    return song.part(ident, 'rhythm', 'fsbs_direct 0:0', strings=DROP_D,
                     mix={'level_dbfs': -20, 'pan': pan, 'highpass': 95, 'reverb_db': -26,
                          'amp': {'voice': 'high_gain', 'drive': drive}})

gtr_l = guitar('gtr_l', -0.9, 0.85)
gtr_r = guitar('gtr_r', 0.9, 0.8)
bass = song.part('bass', 'bass', 'bass_darkblack 0:33',
                 mix={'level_dbfs': -19, 'reverb_db': None, 'highpass': 18, 'amp': {'voice': 'bass', 'drive': 0.55}})
drums = song.part('drums', 'drums', 'rusty 0:0', mix={'level_dbfs': -17, 'reverb_db': -20})

for g in (gtr_l, gtr_r):
    for bar, beat, root, n, acc, pm in RIFF:
        f = FRET[root]
        g.shape(bar, beat, [(6, f), (5, f), (4, f)], n, velocity=(124 if acc else 112) - (14 if pm else 0),
                mute='palm' if pm else None)
for bar, beat, root, n, acc, pm in RIFF:
    bass.note(bar, beat, 26 + FRET[root], n, velocity=112 if acc else 100, gate=0.5 if pm else None)

# ---- drums: hooves in a, slower still in b, the buckle with the chugs, a tom fill into the seam ----
def ride(bar, beats=(1, 2, 3, 4), v=84):
    for b in beats:
        drums.note(bar, b, 51, 1, velocity=v if b % 2 == 1 else v - 8)

for bar in range(1, 9):  # half time: two kicks (the hooves), the snare on 3
    drums.note(bar, 1, 36, 0.5, velocity=116)
    drums.note(bar, 1.5, 36, 0.5, velocity=104)
    drums.note(bar, 3, 38, 1, velocity=118)
    if bar in (1, 5):
        drums.note(bar, 1, 49, 2, velocity=110)
    elif bar in (4, 8):
        drums.note(bar, 1, 52, 2, velocity=112)  # the china on the tritone
    else:
        ride(bar)
for bar in (9, 11):  # slower still: the kick in one bar, the snare in the next
    drums.note(bar, 1, 36, 1, velocity=118)
    drums.note(bar, 1, 49, 4, velocity=112)
    drums.note(bar + 1, 1, 38, 1, velocity=120)
    drums.note(bar + 1, 1, 57, 4, velocity=104)
    for b in (2, 3, 4):
        drums.note(bar, b, 41, 1, velocity=82)
        drums.note(bar + 1, b, 41, 1, velocity=78)
drums.note(13, 1, 36, 1, velocity=118)
drums.note(13, 1, 49, 4, velocity=112)
drums.note(13, 3, 38, 1, velocity=118)
for bar in (14, 15):  # the buckle: kick with the chugs, snare on 3, closed hats
    for beat in (1, 2.5, 4):
        drums.note(bar, beat, 36, 0.5, velocity=114 if beat == 1 else 106)
    drums.note(bar, 3, 38, 1, velocity=118)
    for k in range(8):
        drums.note(bar, 1 + 0.5 * k, 42, 0.5, velocity=86 if k % 2 == 0 else 74)
drums.note(16, 1, 36, 1, velocity=118)
drums.note(16, 1, 49, 2, velocity=110)
for k, tom in enumerate([47, 47, 45, 45, 43, 43, 41, 41]):  # down the toms into the seam
    drums.note(16, 3 + 0.25 * k, tom, 0.25, velocity=96 + 3 * k)

song.project['association'] = {
    'source': association['source'], 'seed': association['seed'], 'words': association['words'],
    'whole': ('A gondola hangs from a rusted pulley over the pit of the wreck, a suitcase buckled to it, lit by one '
              'flickering bulb. It is winched down a turn at a time. Something with hooves and a beak hovers below; '
              'it unfurls its wings. Under the microscope, the rust is a number, drawn like a bingo ball.'),
    'gives': [
        {'level': 'melody', 'what': 'the winch: the riff steps down Bb-A-G-Eb a turn at a time', 'where': 'all parts, bars 8-13'},
        {'level': 'harmony', 'what': 'the microscope: the half step D-Eb; bingo: the Ab tritone drawn with the china',
         'where': 'bars 1-8'},
        {'level': 'rhythm', 'what': 'hooves: two kicks each bar; the buckle: 3+3+2 palm-muted chugs',
         'where': 'drums bars 1-8; bars 14-15'},
        {'level': 'form', 'what': 'unfurl: b opens into ringing chords with the kick in one bar and the snare in the next',
         'where': 'bars 9-13'},
    ],
}
song.project['style'] = 'rock/doom'
song.project['plan'] = {
    'identity': 'a drop-D riff on the low D with its half step and tritone, guitars and bass as one',
    'high_point': {'section': 'b', 'means': 'the Bb unfurls and rings for two bars over the slowest beat'},
    'sections': [
        {'section': 'a', 'sounds': ['gtr_l', 'gtr_r', 'bass', 'drums']},
        {'section': 'b', 'sounds': ['gtr_l', 'gtr_r', 'bass', 'drums'], 'harmony': 'slower',
         'differs': 'the riff stops moving and rings, the beat halves again, then the chugs'},
    ],
}
song.project['loop'] = {'start_bar': 0}
song.project['decisions'] = [
    'highpass:gtr_l: the bass doubles the riff an octave below, so the guitars give up their lowest fundamental (rock-and-metal.md, The mix)',
    'highpass:gtr_r: as gtr_l',
]

expression.apply(song.project, {}, seed=association['seed'], drift='time')
song.save(HERE / 'song.json')
