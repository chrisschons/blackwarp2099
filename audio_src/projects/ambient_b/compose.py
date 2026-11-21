"""The Gingerbread Pylon (ambient, eerie 2). Second music pass, Chris 2026-11-21.

A music-box waltz in A minor that skips like a worn cylinder, over a vent's hum a tritone away (Eb), a winch ticking
on the beat and a slow heartbeat. 3/4, 72 BPM, 24 bars (60 s), loops from bar 1. Run: python compose.py"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from _common import CONFIG, association, hold_common, words  # noqa: E402
from musiclib.builder import Song, pitch_of  # noqa: E402
from musiclib.voicing import voice_lead  # noqa: E402
from musiclib import expression  # noqa: E402

SEED = words(HERE)['seed']
song = Song('The Gingerbread Pylon (ambient)', bars=24, tempo=72.0, meter=(3, 4), tail_seconds=12, config=CONFIG)
song.section('a', 8, intent='the vent hums, the winch ticks; the music box plays its tune from the gingerbread house')
song.section('b', 8, intent='the tune leapfrogs: wide leaps, and the cylinder skips, a note caught and repeated')
song.section('c', 8, intent='the tune folded back on itself (the taco): played backwards, slowing, two wasabi stings')

# A bar a chord. The hum's Eb sits a tritone from A under all of it.
PROG8 = ['Am', 'Am', 'F', 'Dm', 'Am', 'E', 'Am', 'E']
PROG = PROG8 + ['Am', 'Dm', 'F', 'E', 'Am', 'Bdim', 'F', 'E'] + ['F', 'Dm', 'Am', 'E', 'F', 'Dm', 'E', 'E']
for i, sym in enumerate(PROG):
    song.harmony(1 + i, 1, sym)

hum = song.part('hum', 'texture', engine='surge', surge={'preset': 'nick_moritz/pads/scary_pad'},
                keys=('C1', 'C4'), mix={'level_dbfs': -28, 'reverb_db': -14, 'lowpass': 1500})
moss = song.part('moss', 'harmony', engine='surge', surge={'preset': 'vospi/pads/stillness_in_time'},
                 keys=('C3', 'C6'), mix={'level_dbfs': -29, 'reverb_db': -10, 'space': 'hall'})
box = song.part('box', 'melody', engine='surge', surge={'preset': 'cybersoda/leads/music_box_lead'},
                keys=('C5', 'C8'), mix={'level_dbfs': -21, 'reverb_db': -9, 'space': 'hall', 'pan': -0.2,
                                        'wow_flutter': {'wow_cents': 18, 'wow_hz': 0.4, 'flutter_cents': 4, 'flutter_hz': 7}})
sting = song.part('sting', 'effect', engine='surge', surge={'preset': 'luna/bells/tubular_bellsish'},
                  keys=('C4', 'C7'), mix={'level_dbfs': -28, 'reverb_db': -6, 'space': 'hall', 'pan': 0.5})
winch = song.part('winch', 'drums', engine='drum_synth', drums=True, kit={'style': '808', 'decay': 0.6},
                  mix={'level_dbfs': -30, 'reverb_db': -12, 'pan': 0.3, 'highpass': 300})
heart = song.part('heart', 'drums', engine='drum_synth', drums=True, kit={'style': '808', 'tune': -5, 'decay': 1.3},
                  mix={'level_dbfs': -26, 'reverb_db': -18, 'lowpass': 400})

# ---- the vent: Eb held under everything, a tritone from the tonic; drops to D in c so the E chords pull ----
hum.note(1, 1, 'Eb2', 16 * 3, velocity=70)
hum.note(17, 1, 'Eb2', 8 * 3, velocity=66)

# ---- the music box tune (a): (bar, beat, pitch, beats) over two 4-bar phrases ----
TUNE = [
    (1, 1, 'E6', 1), (1, 2, 'C6', 1), (1, 3, 'A5', 1), (2, 1, 'B5', 1.5), (2, 2.5, 'C6', 0.5), (2, 3, 'A5', 1),
    (3, 1, 'A6', 1), (3, 2, 'F6', 1), (3, 3, 'C6', 1), (4, 1, 'D6', 2), (4, 3, 'F6', 1),
    (5, 1, 'E6', 1), (5, 2, 'C6', 1), (5, 3, 'A5', 1), (6, 1, 'G#5', 1.5), (6, 2.5, 'B5', 0.5), (6, 3, 'D6', 1),
    (7, 1, 'C6', 1), (7, 2, 'B5', 1), (7, 3, 'A5', 1), (8, 1, 'B5', 2), (8, 3, 'E5', 1),
]
for bar, beat, p, n in TUNE:
    box.note(bar, beat, p, n, velocity=74 if beat == 1 else 64)

# ---- b: leapfrog. The same rhythm, each note thrown an octave away where the chord allows; bar 12 skips ----
LEAP = [
    (9, 1, 'E5', 1), (9, 2, 'C7', 1), (9, 3, 'A5', 1), (10, 1, 'D5', 1.5), (10, 2.5, 'F6', 0.5), (10, 3, 'A5', 1),
    (11, 1, 'A6', 1), (11, 2, 'F5', 1), (11, 3, 'C7', 1),
    (12, 1, 'G#5', 0.5), (12, 1.5, 'G#5', 0.5), (12, 2, 'G#5', 0.5), (12, 2.5, 'G#5', 0.5), (12, 3, 'B5', 1),  # the skip
    (13, 1, 'E6', 1), (13, 2, 'C5', 1), (13, 3, 'A6', 1), (14, 1, 'F6', 1.5), (14, 2.5, 'D5', 0.5), (14, 3, 'B5', 1),
    (15, 1, 'C7', 1), (15, 2, 'A5', 1), (15, 3, 'F6', 1),
    (16, 1, 'E6', 0.5), (16, 1.5, 'E6', 0.5), (16, 2, 'E6', 0.5), (16, 2.5, 'E6', 0.5), (16, 3, 'G#5', 1),  # skips again
]
for bar, beat, p, n in LEAP:
    box.note(bar, beat, p, n, velocity=70 if beat == 1 else 60)

# ---- c: the taco, the a tune folded back (its pitches backwards), slowing to half the notes; ends on the E ----
FOLD = [
    (17, 1, 'C6', 2), (17, 3, 'A5', 1), (18, 1, 'F6', 2), (18, 3, 'D6', 1),
    (19, 1, 'C6', 3), (20, 1, 'B5', 2), (20, 3, 'G#5', 1),
    (21, 1, 'C6', 2), (21, 3, 'A6', 1), (22, 1, 'F6', 3),
    (23, 1, 'B5', 3), (24, 1, 'E6', 1.5), (24, 2.5, 'D6', 0.5), (24, 3, 'B5', 1),  # B5 leads back to the C6 / E6 of bar 1
]
for bar, beat, p, n in FOLD:
    box.note(bar, beat, p, n, velocity=74 if beat == 1 else 66)

# ---- the moss: soft three-voice chords, a bar each, under the box (ceilings keep them below the tune) ----
def tune_in(bar):
    return [pitch_of(p, 'box') for b, _, p, _ in TUNE + LEAP + FOLD if b == bar]

against = [tune_in(1 + i) for i in range(len(PROG))]
voicings = voice_lead(PROG, voices=3, low=50, high=69, against=against, ceilings=[min(a) - 3 for a in against])
hold_common(moss, voicings, 3, lambda i: 48 if i < 16 else 44, beats_per_bar=3)

# ---- wasabi: two stings, a minor ninth over the chord's root, in c ----
sting.chord(18, 1, ['D5', 'Eb6'], 3, velocity=78)
sting.chord(22, 2, ['F5', 'Gb6'], 2, velocity=74)

# ---- the winch: a tick on every beat (rim), the first of the bar a little louder; it stops for the skips ----
for bar in range(1, 25):
    for beat in (1, 2, 3):
        if bar in (12, 16) and beat < 3:
            continue
        winch.note(bar, beat, 37, 0.25, velocity=70 if beat == 1 else 52)

# ---- the heartbeat: lub-dub on beat 1 of every other bar from bar 5, every bar in c ----
for bar in list(range(5, 17, 2)) + list(range(17, 25)):
    heart.note(bar, 1, 36, 0.5, velocity=88)
    heart.note(bar, 1.5, 36, 0.5, velocity=66)

song.project['association'] = association(HERE, (
    'Out on a mossy plain stands a dead power pylon with a winch ticking at its foot and a vent humming in the wind. '
    'Someone left a gingerbread house on the winch housing, and inside it a music box with a snow globe on top. Its '
    'cylinder is worn: the tune skips, leapfrogs its own notes, and at the end folds back on itself like a taco. '
    'Somewhere a quill scratches; a sharp wasabi sting of a bell, sweet as nougat, wrong.'), [
    {'level': 'harmony', 'what': 'the vent: an Eb hum a tritone from the A minor tonic under the whole loop',
     'where': 'hum'},
    {'level': 'melody', 'what': 'leapfrog: in b the tune\'s notes jump an octave away; skip: a caught note repeated '
     'four times like a worn cylinder', 'where': 'box bars 9-16'},
    {'level': 'form', 'what': 'the taco: c folds the tune back, its pitches in reverse, slowing to half the notes',
     'where': 'box bars 17-24'},
    {'level': 'rhythm', 'what': 'the winch: a rim tick on every beat of a 3/4 waltz, stopping when the box skips; a '
     'heartbeat that becomes every bar in c', 'where': 'winch, heart'},
    {'level': 'sounds', 'what': 'gingerbread and nougat: a sweet music box, wobbling like old tape; wasabi: minor-ninth '
     'bell stings', 'where': 'box, sting'},
])
song.project['style'] = {'primary': 'horror/drone-dread', 'borrow': {'melody': 'electronic/ambient'}}
song.project['plan'] = {
    'identity': 'a worn music-box waltz in A minor over an Eb hum, ticking',
    'high_point': {'section': 'c', 'means': 'the tune folded back, slower, with the two wasabi stings and the heartbeat every bar'},
    'sections': [
        {'section': 'a', 'sounds': ['hum', 'moss', 'box', 'winch', 'heart'], 'leads': 'box'},
        {'section': 'b', 'sounds': ['hum', 'moss', 'box', 'winch', 'heart'], 'leads': 'box',
         'differs': 'the tune leaps in octaves and skips'},
        {'section': 'c', 'sounds': ['hum', 'moss', 'box', 'sting', 'winch', 'heart'], 'leads': 'box',
         'differs': 'the tune reversed and slower, stings, the heart every bar'},
    ],
}
song.project['loop'] = {'start_bar': 0}
song.project['mix']['target_lufs'] = -18
song.project['decisions'] = [
    'outside_chord.accompaniment: the Eb hum is a tritone from A under every chord, meant (the vent)',
    'loop_seam.pitch: the box ends on B5 and steps up to the C6 of bar 1; the E chord turns to Am at the seam',
    'loop_seam.timbre: the heart beats every bar in c and every other bar from bar 5, so bar 1 starts without it, and the stings belong to c alone',
    'vertical: the two wasabi stings are minor ninths on purpose, struck against the tune',
    'outside_chord.decoration: the stings Eb6 and F#6 are the wasabi, unresolved on purpose',
    'low_intervals: the hum sits alone under the moss, a low-passed drone; its rub is the device (horror/drone-dread)',
]

expression.apply(song.project, {'hum': None, 'winch': None, 'heart': None, 'sting': None}, seed=SEED, drift='time')
song.save(HERE / 'song.json')
