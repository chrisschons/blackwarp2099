"""Shared setup for the compose.py scripts of the second music pass: the skill's path, the config, the words."""
import json
import sys
from pathlib import Path

SKILL = Path.home() / '.claude/plugins/cache/music-skill/music-skill/0.9.0/skills/music-production/scripts'
sys.path.insert(0, str(SKILL))
CONFIG = Path.home() / 'Dev/music-tools/local-config.studio.json'


def words(here):
    return json.loads((Path(here) / 'association.json').read_text())


def association(here, whole, gives):
    a = words(here)
    return {'source': a['source'], 'seed': a['seed'], 'words': a['words'], 'whole': whole, 'gives': gives}


def hold_common(part, voicings, chord_beats, velocity, beats_per_bar=4, stagger=0, first_bar=1):
    """Writes chords voiced by voice_lead so a voice that keeps its pitch over a change is held, not struck again.
    `chord_beats` is the length of each chord in beats (one number, or a list); `stagger` > 0 makes voice k change
    k * stagger beats late (the voices enter one after another); `first_bar` is where the first chord starts."""
    offset = (first_bar - 1) * beats_per_bar
    lens = chord_beats if isinstance(chord_beats, list) else [chord_beats] * len(voicings)
    starts = [sum(lens[:i]) for i in range(len(lens))]
    total = sum(lens)
    runs = []
    for i, v in enumerate(voicings):
        for k, p in enumerate(sorted(v)):
            if k < len(runs) and runs[k][-1][1] == p:
                runs[k][-1][2] = i + 1
            elif k < len(runs):
                runs[k].append([i, p, i + 1])
            else:
                runs.append([[i, p, i + 1]])
    for k, voice in enumerate(runs):
        for s, p, e in voice:
            a = offset + starts[s] + (k * stagger if s > 0 else 0)
            b = offset + min((starts[e] if e < len(starts) else total) + k * stagger, total)
            vel = velocity(s) if callable(velocity) else velocity
            part.note(1 + int(a // beats_per_bar), 1 + a % beats_per_bar, p, b - a, velocity=vel)


# ---- drum and bass: a two-step break on a kit's General MIDI keys, chopped bar by bar ----
# Sixteenth steps of a 4/4 bar: (kicks, snares, ghost snares). Each bar takes one cell, so the break is rearranged
# the way producers chop theirs; the cells stay on the two-step frame (snare on 2 and 4) so the bar is always felt.
BREAK_CELLS = [
    ((0, 10), (4, 12), ()),
    ((0, 10), (4, 12), (7, 15)),
    ((0, 6, 10), (4, 12), (9, 14)),
    ((0, 2, 10), (4, 12), (7, 15)),
    ((0, 2, 10, 11), (4, 9, 12), (7, 15)),          # the most chopped: the classic break's double kick and late snare
    ((0, 3, 10), (4, 12), (6, 9, 14)),
    ((0, 10, 14), (4, 12), (2, 7)),
]


def dnb_break(part, bar, rng, intensity=0.5, hats=42, fill=False, kick=36, snare=38, open_hat=None):
    """One bar of a two-step break. `intensity` 0-1 chooses busier cells and more ghosts; `fill` ends the bar with
    a sixteenth snare run. `rng` is a random.Random seeded by the piece, so a render repeats."""
    pool = BREAK_CELLS[:3] if intensity < 0.4 else BREAK_CELLS[:5] if intensity < 0.75 else BREAK_CELLS[2:]
    kicks, snares, ghosts = rng.choice(pool)
    last = 12 if fill else 16
    for s in kicks:
        if s < last:
            part.note(bar, 1 + 0.25 * s, kick, 0.25, velocity=118 if s == 0 else 104)
    for s in snares:
        if s < last or s == 12:
            part.note(bar, 1 + 0.25 * s, snare, 0.25, velocity=122 if s in (4, 12) else 96)
    for s in ghosts:
        if s < last and s not in snares and rng.random() < 0.4 + 0.6 * intensity:
            part.note(bar, 1 + 0.25 * s, snare, 0.25, velocity=46 + rng.randint(0, 14))
    if fill:
        for k, s in enumerate(range(13, 16)):
            part.note(bar, 1 + 0.25 * s, snare, 0.25, velocity=92 + 8 * k)
    if hats is not None:
        step = 1 if intensity >= 0.6 else 2
        for s in range(0, last, step):
            if open_hat is not None and s % 8 == 6 and intensity >= 0.5:
                part.note(bar, 1 + 0.25 * s, open_hat, 0.5, velocity=78)
                continue
            part.note(bar, 1 + 0.25 * s, hats, 0.25, velocity=(76 if s % 4 == 0 else 58) + rng.randint(-6, 6))
