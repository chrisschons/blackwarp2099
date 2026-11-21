"""Scarlet Globe (keyhole sting): PLAN.md M3 starter 4. A 10-second one-shot over the wreck loop, D minor area,
120 BPM, no loop. Run: python compose.py (writes song.json)."""
import json
import sys
from pathlib import Path

SKILL = Path.home() / '.claude/plugins/cache/music-skill/music-skill/0.9.0/skills/music-production/scripts'
sys.path.insert(0, str(SKILL))
from musiclib.builder import Song  # noqa: E402
from musiclib import expression  # noqa: E402

HERE = Path(__file__).resolve().parent
association = json.loads((HERE / 'association.json').read_text())

song = Song('Scarlet Globe (keyhole sting)', bars=6, tempo=120.0, meter=(4, 4), tail_seconds=8,
            config=Path.home() / 'Dev/music-tools/local-config.json')
song.section('glimpse', 6, intent='a chisel hit, the scarlet Eb over a D/Ab swell, glitter arcing; hangs on an open D-A')

song.harmony(1, 1, 'Ebmaj7')   # the scarlet globe: the flat II, its seventh the key's D
song.harmony(5, 1, 'D5')   # the open fifth, neither minor nor major

hit = song.part('hit', 'effect', engine='surge', surge={'preset': 'inigo_kennedy/fx/saturn_v'},
                keys=('C1', 'C4'), mix={'level_dbfs': -22, 'reverb_db': -12})
swell = song.part('swell', 'texture', engine='surge', surge={'preset': 'kuniklo/pads/after_warp'},
                  keys=('C2', 'C5'), mix={'level_dbfs': -24, 'reverb_db': -10})
glitter = song.part('glitter', 'melody', engine='surge', surge={'preset': 'kinsey_dulcet/keys/cracks_in_the_sky', 'macros': {'6': 0.3}},
                    keys=('C6', 'C8'), mix={'level_dbfs': -22, 'reverb_db': -8, 'width': 0.8, 'automation': [[0, 0], [21, 0], [24, -60]],
                                            'delay': {'beats': 0.75, 'feedback': 0.2, 'send_db': -14, 'ping_pong': True}})

hit.note(1, 1, 'D2', 2, velocity=104)  # the chisel

# The swell: the dam (D against Eb) and the tritone Ab, held, then opening to D-A.
swell.chord(1, 1, ['D3', 'Ab3', 'Eb4', 'G4'], 16, velocity=72)
swell.chord(5, 1, ['D3', 'A3'], 4, velocity=64)

# The glitter: hopscotch (one, one, two feet) arcing up and back like a shuttle.
HOPS = [
    (1, ['G6'], ['Bb6'], ['D7', 'Eb7']),
    (2, ['Bb6'], ['D7'], ['Eb7', 'G7']),
    (3, ['D7'], ['Bb6'], ['G6', 'Bb6']),
    (4, ['Eb6'], ['G6'], ['Eb6', 'Bb6']),
]
for bar, one, two, both in HOPS:
    for p in one:
        glitter.note(bar, 1, p, 1, velocity=82)
    for p in two:
        glitter.note(bar, 2, p, 1, velocity=74)
    glitter.chord(bar, 3, both, 1.5, velocity=88)
glitter.note(5, 1, 'A6', 4, velocity=70)  # left hanging

song.project['association'] = {
    'source': association['source'], 'seed': association['seed'], 'words': association['words'],
    'whole': ('Through a keyhole: a scarlet globe glitters on a shelf behind a dam of junk, under a paper garland. '
              'A platypus drifts past on a raft; a chisel clatters; somewhere children play hopscotch and a '
              'badminton shuttle arcs over and back.'),
    'gives': [
        {'level': 'harmony', 'what': 'the scarlet globe: Eb over D (the flat II) with the tritone Ab; ends on an open D-A',
         'where': 'swell, all bars'},
        {'level': 'rhythm', 'what': 'hopscotch: one, one, two feet (single, single, dyad) each bar', 'where': 'glitter'},
        {'level': 'melody', 'what': 'the shuttle: the glitter arcs up to G7 and back down', 'where': 'glitter, bars 1-4'},
        {'level': 'sounds', 'what': 'the chisel: a dark fx hit opens it; glitter keys high with ping-pong echoes',
         'where': 'hit, glitter'},
    ],
}
song.project['style'] = 'game/dungeon'
song.project['plan'] = {
    'identity': 'the flat II glimpsed over the D the loop holds; a one-shot that hangs rather than resolves',
    'high_point': {'section': 'glimpse', 'means': 'the glitter at G7 in bar 2'},
}
song.project['decisions'] = [
    'vertical: the dam (D against Eb) and the dyads with a second in them are the glimpse being strange, meant',
    'clash:swell.swell_b001_t000_p50+swell.swell_b001_t000_p63: the dam, D3 under Eb4, held on purpose',
    'clash:glitter.glitter_b001_t096_p98+glitter.glitter_b001_t096_p99: a glass dyad D7-Eb7, the glitter, meant',
    'outside_chord.melody: the glitter is a hopscotch pattern over a held colour, not a line that resolves',
    'outside_chord.accompaniment: the swell carries D and Ab against Eb: the strangeness itself',
    'pushes: a sting, no groove asked; it sits over the loop',
    'ending: it hangs on an open D-A on purpose, so it can sit over the wreck loop wherever it lands',
]

expression.apply(song.project, {'hit': None}, seed=association['seed'], drift='time')
song.save(HERE / 'song.json')
