"""Brooch in the Sewer (wreck loop): PLAN.md M3 starters 1-3 as one piece in three layers.

base  = starter 1, empty wreck: drone + pad (almost silent, stands alone)
swarm = starter 2: + pulse + bass
surge = starter 3: + lead + chords + drums (the bright, euphoric version)

D minor, 120 BPM, 16 bars (32 s), loops from bar 1. Run: python compose.py (writes song.json)."""
import json
import sys
from pathlib import Path

SKILL = Path.home() / '.claude/plugins/cache/music-skill/music-skill/0.9.0/skills/music-production/scripts'
sys.path.insert(0, str(SKILL))
from musiclib.builder import Song  # noqa: E402
from musiclib.voicing import voice_lead  # noqa: E402
from musiclib import expression  # noqa: E402

HERE = Path(__file__).resolve().parent
SEED = 3825434575

song = Song('Brooch in the Sewer (wreck loop)', bars=16, tempo=120.0, meter=(4, 4), tail_seconds=12,
            config=Path.home() / 'Dev/music-tools/local-config.json')

song.section('a', 8, intent='the stitch: Dm-Bb-F-C under a held D pedal; the lasso motif thrown low')
song.section('b', 8, intent='the brooch: Gm-Bb-C-A, the motif thrown higher to D6, the A chord turns back to Dm')

# Two bars a chord. The A at the end is the jagged one (C# against the drone's D) and leads round to Dm.
PROG = ['Dm', 'Bb', 'F', 'C', 'Gm', 'Bb', 'C', 'A']
for i, sym in enumerate(PROG):
    song.harmony(1 + 2 * i, 1, sym)

ROOTS = {'Dm': 38, 'Bb': 34, 'F': 41, 'C': 36, 'Gm': 43, 'A': 33}  # bass roots, D2 area
FIFTHS = {'Dm': 45, 'Bb': 41, 'F': 48, 'C': 43, 'Gm': 50, 'A': 40}

drone = song.part('drone', 'texture', engine='surge', surge={'preset': 'inigo_kennedy/pads/pure_2'},
                  keys=('C1', 'C4'), mix={'level_dbfs': -30, 'reverb_db': -14, 'lowpass': 2500})
pad = song.part('pad', 'harmony', engine='surge', surge={'preset': 'altenberg/pads/alone', 'macros': {'3': 0.25}},
                keys=('D3', 'D5'), mix={'level_dbfs': -29, 'reverb_db': -10, 'pan': 0.0})
pulse = song.part('pulse', 'rhythm', engine='surge', surge={'preset': 'factory/sequences/sine_sequencer_1'},
                  keys=('G3', 'A5'), mix={'level_dbfs': -26, 'reverb_db': -18, 'pan': 0.15,
                                          'delay': {'beats': 0.75, 'feedback': 0.3, 'send_db': -16, 'ping_pong': True}})
bass = song.part('bass', 'bass', engine='surge', surge={'preset': 'bluelight/basses/bass_13'},
                 keys=('E1', 'G3'), mix={'level_dbfs': -23, 'reverb_db': None})
lead = song.part('lead', 'melody', engine='surge', surge={'preset': 'a_liv/leads/novuo'},
                 keys=('F4', 'F6'), mix={'level_dbfs': -19, 'reverb_db': -14})
chords = song.part('chords', 'harmony', engine='surge', surge={'preset': 'factory/polysynths/japanese_unison'},
                   keys=('C3', 'C6'), mix={'level_dbfs': -23, 'reverb_db': -16, 'bus': 'lead',
                                           'duck': {'by': 'drums', 'keys': [36], 'depth_db': 8,
                                                    'attack_ms': 5, 'hold_ms': 40, 'release_ms': 220}})
drums = song.part('drums', 'drums', engine='drum_synth', drums=True, kit={'style': '909'},
                  mix={'level_dbfs': -20, 'reverb_db': -22})

# ---- base: drone (the cicadas in the hull) and pad (the exhale) ----
drone.note(1, 1, 'D2', 64, velocity=70)  # one held D octave under all 16 bars: the stitch
drone.note(1, 1, 'D3', 64, velocity=58)

# The pad holds a common tone over the change instead of striking a new block: each voice runs on while its pitch stays.
pad_voicings = voice_lead(PROG, voices=3, low=50, high=74)
held = []  # per voice: [start chord index, pitch, length in chords]
for i, v in enumerate(pad_voicings):
    for k, p in enumerate(v):
        if i > 0 and k < len(held) and held[k][1] == p:
            held[k][2] += 1
        else:
            if i > 0 and k < len(held):
                s, hp, n = held[k]
                pad.note(1 + 2 * s, 1, hp, 8 * n, velocity=52)
            if k < len(held):
                held[k] = [i, p, 1]
            else:
                held.append([i, p, 1])
for s, hp, n in held:
    pad.note(1 + 2 * s, 1, hp, 8 * n, velocity=52)

# ---- swarm: pulse (stitching eighths) and bass (3+3+2) ----
def stitch(sym, octave_root):
    """In and out of the cloth: root, fifth, root, octave, root, fifth, root, third."""
    r = octave_root
    third = 3 if sym.endswith('m') else 4
    return [r, r + 7, r, r + 12, r, r + 7, r, r + third]

PULSE_ROOT = {'Dm': 62, 'Bb': 58, 'F': 65, 'C': 60, 'Gm': 55, 'A': 57}
for i, sym in enumerate(PROG):
    for b in range(2):
        bar = 1 + 2 * i + b
        for k, p in enumerate(stitch(sym, PULSE_ROOT[sym])):
            pulse.note(bar, 1 + 0.5 * k, p, 0.5, velocity=84 if k % 2 == 0 else 66, gate=0.7)

for i, sym in enumerate(PROG):
    r, f = ROOTS[sym], FIFTHS[sym]
    bar = 1 + 2 * i
    bass.note(bar, 1, r, 1.5, velocity=92)
    bass.note(bar, 2.5, r, 1.5, velocity=80)
    bass.note(bar, 4, r, 1, velocity=74)
    bass.note(bar + 1, 1, r, 1.5, velocity=90)
    bass.note(bar + 1, 2.5, r, 1.5, velocity=78)
    bass.note(bar + 1, 4, f if sym != 'A' else 37, 1, velocity=76)  # bar 16: C#2 walks up to D2 at the seam

# ---- surge: lead (the lasso), chords (the spray), drums ----
MELODY = [  # (bar, beat, pitch, beats): each two-bar phrase throws the line up and lets it fall back
    (1, 1, 'A4', 1), (1, 2, 'D5', .5), (1, 2.5, 'E5', .5), (1, 3, 'F5', 1.5), (1, 4.5, 'E5', .5),
    (2, 1, 'D5', 2), (2, 3, 'A4', 2),
    (3, 1, 'Bb4', 1), (3, 2, 'D5', .5), (3, 2.5, 'F5', .5), (3, 3, 'G5', 1.5), (3, 4.5, 'F5', .5),
    (4, 1, 'D5', 3),
    (5, 1, 'A4', 1), (5, 2, 'C5', .5), (5, 2.5, 'F5', .5), (5, 3, 'A5', 1.5), (5, 4.5, 'G5', .5),
    (6, 1, 'F5', 2), (6, 3, 'C5', 2),
    (7, 1, 'G4', 1), (7, 2, 'C5', .5), (7, 2.5, 'E5', .5), (7, 3, 'G5', 1.5), (7, 4.5, 'F5', .5),
    (8, 1, 'E5', 3),
    (9, 1, 'Bb4', 1), (9, 2, 'D5', .5), (9, 2.5, 'G5', .5), (9, 3, 'Bb5', 1.5), (9, 4.5, 'A5', .5),
    (10, 1, 'G5', 2), (10, 3, 'D5', 2),
    (11, 1, 'D5', 1), (11, 2, 'F5', .5), (11, 2.5, 'A5', .5), (11, 3, 'D6', 2),  # the high point
    (12, 1, 'C6', 1), (12, 2, 'Bb5', 1), (12, 3, 'A5', 2),
    (13, 1, 'G5', 1), (13, 2, 'E5', .5), (13, 2.5, 'C5', .5), (13, 3, 'E5', 1.5), (13, 4.5, 'G5', .5),
    (14, 1, 'C6', 2), (14, 3, 'G5', 2),
    (15, 1, 'A4', 1), (15, 2, 'C#5', .5), (15, 2.5, 'E5', .5), (15, 3, 'A5', 1.5), (15, 4.5, 'G5', .5),
    (16, 1, 'F5', 1), (16, 2, 'E5', 1), (16, 3, 'C#5', 2),  # F leans on E; C# leads back to the D5 of bar 1
]
for bar, beat, p, beats in MELODY:
    hi = 11 <= bar <= 12
    lead.note(bar, beat, p, beats, velocity=100 if hi else 88 if beat == 1 else 80)

from musiclib.builder import pitch_of  # noqa: E402
against = [[pitch_of(p, 'melody') for b, _, p, _ in MELODY if 1 + 2 * i <= b <= 2 + 2 * i] for i in range(len(PROG))]
ceilings = [min(a) - 1 for a in against]
chord_voicings = voice_lead(PROG, voices=4, low=52, high=79, against=against, ceilings=ceilings)
for i, v in enumerate(chord_voicings):
    for b in range(2):
        chords.chord(1 + 2 * i + b, 1, v, 4, velocity=86)

for bar in range(1, 17):
    for beat in (1, 2, 3, 4):
        drums.note(bar, beat, 36, 0.5, velocity=110 if beat == 1 else 100)
        drums.note(bar, beat + 0.5, 46, 0.5, velocity=78)
    for beat in (2, 4):
        if not (bar == 16 and beat == 4):
            drums.note(bar, beat, 39, 0.5, velocity=96)
    for beat in (1.75, 2.75, 3.75, 4.75):  # a ghost closed hat before each beat
        drums.note(bar, beat, 42, 0.25, velocity=48)
drums.note(1, 1, 49, 2, velocity=96)
drums.note(9, 1, 49, 2, velocity=96)
for k in range(8):  # bar 16: a snare run into the seam, a meant restart
    drums.note(16, 3 + 0.25 * k, 38, 0.25, velocity=60 + 6 * k)

# ---- the project's other fields ----
association = json.loads((HERE / 'association.json').read_text())
song.project['association'] = {
    'source': association['source'], 'seed': association['seed'], 'words': association['words'],
    'whole': ('A badger scavenger squeezes through the jagged sewer pipes of a wreck while cicadas hum in the hull. '
              'It stitches a torn sail with ink-dark thread, finds a brooch that sprays juice-bright light, throws a '
              'lasso up toward the stars and exhales; when the surge comes, everything is coloured in like crayon.'),
    'gives': [
        {'level': 'harmony', 'what': 'the stitch: a D pedal held under every chord; the jagged A chord rubs C# on it',
         'where': 'drone, all bars; bars 15-16'},
        {'level': 'melody', 'what': 'the lasso: each two-bar phrase thrown up a sixth and falling back',
         'where': 'lead, all bars'},
        {'level': 'rhythm', 'what': 'the pulse stitches in and out of the root in eighths; the bass 3+3+2',
         'where': 'pulse, bass'},
        {'level': 'sounds', 'what': 'ink-dark pads for base (pure_2, alone); crayon-bright lead and spray chords for surge',
         'where': 'all parts'},
        {'level': 'mix', 'what': 'the sewer: base sends deep into the hall, pulse echoes ping-pong down the pipe',
         'where': 'drone, pad, pulse'},
    ],
}
song.project['style'] = {'primary': 'game/dungeon',
                         'borrow': {'timbre': 'electronic/synthwave', 'rhythm': 'electronic/trance'}}
song.project['plan'] = {
    'identity': 'a held D pedal with a two-bar lasso motif that is thrown higher in b; three layers that each stand',
    'high_point': {'section': 'b', 'means': 'the lead reaches D6 over Bb in bar 11, the only time it passes C6'},
    'sections': [
        {'section': 'a', 'sounds': ['drone', 'pad', 'pulse', 'bass', 'lead', 'chords', 'drums'], 'leads': 'lead'},
        {'section': 'b', 'sounds': ['drone', 'pad', 'pulse', 'bass', 'lead', 'chords', 'drums'], 'leads': 'lead',
         'register': {'lead': 'higher'},
         'differs': 'subdominant side (Gm) and the motif thrown higher; ends on A to turn back'},
    ],
}
song.project['loop'] = {'start_bar': 0, 'layers': {
    'base': ['drone', 'pad'], 'swarm': ['pulse', 'bass'], 'surge': ['lead', 'chords', 'drums']}}
song.project['decisions'] = [
    'outside_chord.accompaniment: the D pedal against the A chord is the jagged moment, meant; it resolves when A turns to Dm at the seam',
    'low_intervals: the D pedal sits under the bass on purpose (the stitch); the drone is a soft, low-passed pad, a rumble that is meant',
    'clash:lead.lead_b016_t000_p77+pad.pad_b013_t000_p64: the lead leans F5 onto E5 over the A chord, an appoggiatura resolved by step that brings F to the seam',
    'clash:chords.chords_b016_t000_p64+lead.lead_b016_t000_p77: the same F5 appoggiatura, over the chords E4; it resolves to E5 on beat 2',
    'vertical: the rest are the D pedal against the bass walk-up (C#2 into the seam) and the bar-16 appoggiatura, all meant',
    'stiffness:chords: the surge chords are trance-style supersaw blocks pumped by the kick sidechain; the block is the sound',
]

expression.apply(song.project, {'pulse': None, 'drums': None, 'drone': None}, seed=SEED, drift='time')
song.save(HERE / 'song.json')
