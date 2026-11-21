"""Music-based weapon sounds (PLAN.md MW1): one small song per sound, all D minor, 120 BPM (one bar = 2 s).

Guitars as in Gondola over the Pit (`projects/doom/`): drop-D `fsbs_direct` through the `high_gain` amp, the
`bass_darkblack` five-string, the `rusty` kit. Writes <sound>/song.json for every sound; render.sh renders them.
Run with the music-tools venv: python compose.py"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from _common import CONFIG  # noqa: E402,F401  (puts the skill on the path)
from musiclib.builder import Song  # noqa: E402

DROP_D = ['D2', 'A2', 'D3', 'G3', 'B3', 'E4']
FRET = {'D': 0, 'F': 3, 'G': 5, 'A': 7, 'Bb': 8, 'C': 10}
SOUNDS = {}


def song(ident, title, bars=1, meter=(4, 4), tail=1.0, lufs=-20, loop=False):
    s = Song(f'MW {ident}: {title}', bars=bars, tempo=120.0, meter=meter, tail_seconds=max(tail, 1.0), config=CONFIG)
    s.section('a', bars, intent=title)
    s.project['mix']['target_lufs'] = lufs
    if loop:
        s.project['loop'] = {'start_bar': 0}
    s.project['decisions'] = ['plan.missing: a weapon sound of one bar or less, not a piece; it has no form to plan']
    SOUNDS[ident] = s
    return s


def guitar(s, ident, pan, drive, level=-20, highpass=95, reverb=-28, **fields):
    return s.part(ident, 'rhythm', 'fsbs_direct 0:0', strings=DROP_D,
                  mix={'level_dbfs': level, 'pan': pan, 'highpass': highpass, 'reverb_db': reverb,
                       'amp': {'voice': 'high_gain', 'drive': drive}}, **fields)


def bass(s, level=-19):
    return s.part('bass', 'bass', 'bass_darkblack 0:33',
                  mix={'level_dbfs': level, 'reverb_db': None, 'highpass': 18, 'amp': {'voice': 'bass', 'drive': 0.55}})


def drums(s, level=-17, reverb=-28):
    return s.part('drums', 'drums', 'rusty 0:0', mix={'level_dbfs': level, 'reverb_db': reverb})


def power(root, strings=3):
    """A one-finger drop-D power chord on the low strings (root, fifth, octave)."""
    f = FRET[root]
    return [(6, f), (5, f), (4, f)][:strings]


# ---- primary: four steps, the Surge loop's sound at a slower rhythm (Chris: "same as surge track, just slower") ----
# Both guitars on the palm-muted D5, the bass doubling them, the sub pulse, double kick, snare on 2 and 4. The tempo
# stays 120 so the loops keep the music's bar; only the subdivision changes. Steps sit 3 dB under Surge.
STEPS = {  # notes per beat
    'primary_1': (2, '8th notes'),
    'primary_2': (3, '8th-note triplets'),
    'primary_2_alt': (6, '16th-note triplets (as PLAN.md words it; faster than step 3)'),
    'primary_3': (4, '16th notes'),
    'primary_4': (8, '32nd notes'),
}


def primary(ident, per_beat, title, surge=False):
    s = song(ident, title, tail=0.6, lufs=-23 if surge else -26, loop=True)
    g = guitar(s, 'chug', -0.35, 0.7, highpass=70, reverb=None)
    g2 = guitar(s, 'chug_r', 0.35, 0.75, highpass=70, reverb=None)
    pulse = s.part('pulse', 'bass', engine='synth', synth={'preset': 'sub_bass'}, keys=('A0', 'E2'),
                   mix={'level_dbfs': -22, 'reverb_db': None})
    d = drums(s, level=-21, reverb=None)
    b = bass(s, level=-21)
    step = 1 / per_beat
    for k in range(4 * per_beat):
        beat = 1 + k * step
        on_beat = k % per_beat == 0
        vel = 104 if on_beat else (88 if k % 2 == 0 or per_beat == 3 else 80)
        for gg in (g, g2):
            gg.shape(1, beat, power('D', 2), step, velocity=vel, mute='palm')
        b.note(1, beat, 26, step, velocity=vel, gate=0.5)
        d.note(1, beat, 42, step, velocity=80 if on_beat else 62)  # the ticking hat
    for beat in (1, 2, 3, 4):  # the low pulse: a short sub D on every beat, with the kick
        pulse.note(1, beat, 26, 0.5, velocity=96)
        d.note(1, beat, 36, 0.5, velocity=100)
    kick = min(per_beat, 4)  # double kick with the chug, 16ths at most (as Surge)
    for k in range(4 * kick):
        if k % kick:
            d.note(1, 1 + k / kick, 36, 1 / kick, velocity=84)
    for beat in (2, 4):
        d.note(1, beat, 38, 1, velocity=104)


for ident, (per_beat, rhythm) in STEPS.items():
    primary(ident, per_beat, f'primary loop, {rhythm}')
primary('primary_surge', 8, 'primary loop, Surge: 32nds, 3 dB over the steps', surge=True)

s = song('tap', 'primary tap: one quiet palm-muted chug for fire start', meter=(1, 4), tail=0.3, lufs=-24)
guitar(s, 'chug', 0.0, 0.7, highpass=70, reverb=None).shape(1, 1, power('D', 2), 0.25, velocity=100, mute='palm')
drums(s, level=-22, reverb=None).note(1, 1, 42, 0.25, velocity=72)


# ---- special ----
# charge: exactly Tune.charge_time (1.0 s = 2 beats). A reversed doom chord swells into the full-charge moment, the
# level rising and a pad's filter opening under it.
s = song('charge', 'special charge: a reversed Dm doom chord swelling for 1 s, a pad opening under it',
         meter=(2, 4), tail=6, lufs=-20)
for ident, pan, drive in (('gtr_l', -0.8, 0.85), ('gtr_r', 0.8, 0.8)):
    g = s.part(ident, 'rhythm', 'fsbs_direct 0:0', reverse=True,  # reversed parts can't be played by string
               mix={'level_dbfs': -20, 'pan': pan, 'highpass': 95, 'reverb_db': -22,
                    'amp': {'voice': 'high_gain', 'drive': drive}})
    g.chord(1, 1, [38, 45, 50, 57], 2, velocity=120)  # D2 A2 D3 A3, the drop-D shape
    g.track['mix']['automation'] = [[0, -30], [1.2, -12], [2, 0]]
pad = s.part('pad', 'harmony', engine='surge', surge={'preset': 'databroth/pads/drifting_bodies', 'swell': True},
             keys=('C3', 'C6'), mix={'level_dbfs': -24, 'reverb_db': -20})
pad.chord(1, 1, [50, 53, 57, 62], 2, velocity=90)  # Dm: D3 F3 A3 D4
pad.track['mix']['automation'] = [[0, -24], [2, 0]]

# charge_hold: the charge carried on after its swell, looped until release: the chord struck forward where the reversed
# one arrives, ringing two bars, the Dm pad held at full. charge_full's sparkle plays over it (Chris: over, not instead).
s = song('charge_hold', 'special charge held: the doom chord rings on, the Dm pad held', bars=2, tail=6, lufs=-21,
         loop=True)
for ident, pan, drive in (('gtr_l', -0.8, 0.85), ('gtr_r', 0.8, 0.8)):
    guitar(s, ident, pan, drive, reverb=-22).shape(1, 1, power('D') + [(3, 2)], 8, velocity=108)
pad = s.part('pad', 'harmony', engine='surge', surge={'preset': 'databroth/pads/drifting_bodies'},
             keys=('C3', 'C6'), mix={'level_dbfs': -24, 'reverb_db': -20})
pad.chord(1, 1, [50, 53, 57, 62], 8, velocity=90)

# charge_full: a 1-bar sparkle loop over charge_hold at full charge (Magpie's bells and pluck).
s = song('charge_full', 'special full charge: a 1-bar sparkle loop, layered over charge_hold', tail=7, lufs=-24,
         loop=True)
bells = s.part('bells', 'texture', engine='surge', surge={'preset': 'rozzer/bells/enchanted'}, keys=('C5', 'C8'),
               mix={'level_dbfs': -22, 'reverb_db': -16, 'pan': -0.3})
pluck = s.part('pluck', 'rhythm', engine='surge', surge={'preset': 'factory/plucks/mr_sparkle'}, keys=('C4', 'C7'),
               mix={'level_dbfs': -24, 'reverb_db': -18, 'pan': 0.3})
for k, p in enumerate([74, 77, 81, 86, 81, 77, 74, 81]):  # D5 F5 A5 D6 up and down, eighths
    bells.note(1, 1 + 0.5 * k, p, 0.5, velocity=84 if k % 2 == 0 else 70)
for k, p in enumerate([86, 89, 93, 89] * 4):  # sixteenth glitter above: D6 F6 A6 F6
    pluck.note(1, 1 + 0.25 * k, p, 0.25, velocity=64 if k % 4 == 0 else 50)

# release: a small chord stab (tap release).
s = song('release', 'special tap release: a small D5 stab', meter=(2, 4), tail=0.8, lufs=-20)
guitar(s, 'gtr', 0.0, 0.8, reverb=-24).shape(1, 1, power('D'), 0.5, velocity=112)
d = drums(s, level=-20)
d.note(1, 1, 36, 0.5, velocity=96)

# release_full: the big chord hit, both guitars ringing, bass, a low boom (sub drop and an impact), crash.
s = song('release_full', 'special full release: the big Dm chord hit with a low boom under it',
         meter=(4, 4), tail=10, lufs=-16)
for ident, pan, drive in (('gtr_l', -0.9, 0.85), ('gtr_r', 0.9, 0.8)):
    guitar(s, ident, pan, drive, reverb=-20).shape(1, 1, power('D') + [(3, 2)], 4, velocity=127)
bass(s).note(1, 1, 26, 4, velocity=120)
boom = s.part('boom', 'bass', engine='synth', synth={'preset': 'sub_bass'}, keys=('A0', 'E2'),
              mix={'level_dbfs': -16, 'reverb_db': None})
boom.note(1, 1, 26, 2, velocity=127)
imp = s.part('impact', 'effect', engine='noise', keys=('C4', 'C4'), mix={'level_dbfs': -22, 'reverb_db': -14})
imp.note(1, 1, 60, 2, velocity=110, articulation='impact')
d = drums(s, level=-15, reverb=-16)
for p, v in ((36, 127), (49, 118), (41, 110)):  # kick, crash, floor tom
    d.note(1, 1, p, 2, velocity=v)

# ---- heavy: three short palm-muted chord hits (one picked at random per strike), chunkier than release_full ----
for root in ('D', 'Bb', 'A'):
    s = song(f'heavy_{root.lower()}', f'heavy: a short palm-muted {root}5 chord hit', meter=(2, 4), tail=0.5, lufs=-18)
    for ident, pan, drive in (('gtr_l', -0.7, 0.85), ('gtr_r', 0.7, 0.8)):
        guitar(s, ident, pan, drive, reverb=None).shape(1, 1, power(root), 0.5, velocity=124, mute='palm')
    bass(s).note(1, 1, 26 + FRET[root], 0.5, velocity=118, gate=0.5)
    d = drums(s, level=-17, reverb=-30)
    d.note(1, 1, 36, 0.5, velocity=124)
    d.note(1, 1, 38, 0.5, velocity=112)

for ident, s in SOUNDS.items():
    (HERE / ident).mkdir(exist_ok=True)
    s.save(HERE / ident / 'song.json')
print(' '.join(SOUNDS))
