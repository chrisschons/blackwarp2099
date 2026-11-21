"""The Steamroller on Mailbox Street (mix 4: techno pop into thrash). Third music pass, Chris 2026-11-21.

150 BPM, E minor. a: tidy techno pop on a 909, a synth-bass riff on E (pedal, G, the Bb tritone, A), a waffle-grid
arpeggio, the hook. b: the riff gets gritty (a bitcrushed double), palm-muted guitars creep in under it; bar 16 is the
hinge, the riff alone in unison. c: the steamroller, the guitars take the riff on the thrash beat with the synth hook
still on top. d: full thrash with double kick, the 909 clap and the waffle arpeggio back over it.
32 bars (51 s), loops from bar 1. Run: python compose.py"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from _common import CONFIG, association, words  # noqa: E402
from musiclib.builder import Song, pitch_of  # noqa: E402
from musiclib.voicing import voice_lead  # noqa: E402
from musiclib import expression  # noqa: E402

SEED = words(HERE)['seed']
song = Song('The Steamroller on Mailbox Street (techno pop into thrash)', bars=32, tempo=150.0, meter=(4, 4),
            tail_seconds=8, config=CONFIG)
song.section('a', 8, intent='mailbox street, ruler-straight: techno pop, the synth riff, the waffle arpeggio, the hook')
song.section('b', 8, intent='gritty: the riff doubled through a bitcrusher, guitars creep in; bar 16 the hinge, riff alone')
song.section('c', 8, intent='the steamroller: guitars take the riff on the thrash beat, the synth hook still riding on top')
song.section('d', 8, intent='the hockey brawl in the mud: full thrash, double kick, the 909 clap and the arpeggio over it')

CHORDS4 = ['Em', 'Em', 'C', 'D']
STANDARD = ['E2', 'A2', 'D3', 'G3', 'B3', 'E4']
FRET = {'E': 0, 'F': 1, 'G': 3, 'A': 5, 'Bb': 6, 'B': 7, 'C': 8, 'D': 10}
RIFF = ['E', 'E', 'G', 'E', 'E', 'Bb', 'A', 'G']    # eighths; 'E' is the pedal
_chords = {}

def chord_sym(bar, beat, sym):
    if (bar, beat) not in _chords:
        _chords[(bar, beat)] = sym
        song.harmony(bar, beat, sym)

synthbass = song.part('synthbass', 'bass', engine='surge', surge={'preset': 'giana_brotherz/basses/tech_cabinet'},
                      keys=('C1', 'C4'), mix={'level_dbfs': -19, 'reverb_db': None, 'saturate': 0.25,
                                              'duck': {'by': 'drums909', 'keys': [36], 'depth_db': 4, 'attack_ms': 5,
                                                       'hold_ms': 20, 'release_ms': 150}})
grit = song.part('grit', 'rhythm', engine='surge', surge={'preset': 'giana_brotherz/basses/tech_cabinet'},
                 keys=('C2', 'C5'), mix={'level_dbfs': -25, 'reverb_db': -26, 'saturate': 0.5, 'highpass': 200,
                                         'effects': [{'type': 'bitcrush', 'bits': 5, 'downsample': 6, 'mix': 0.7}]})
arp = song.part('arp', 'rhythm', engine='surge', surge={'preset': 'factory/plucks/sharpness'}, keys=('C4', 'C6'),
                mix={'level_dbfs': -25, 'reverb_db': -18, 'pan': 0.35})
lead = song.part('lead', 'melody', engine='surge', surge={'preset': 'kuniklo/leads/i_said'}, keys=('E4', 'E6'),
                 mix={'level_dbfs': -15, 'reverb_db': -16,
                      'delay': {'beats': 0.75, 'feedback': 0.25, 'send_db': -18, 'highpass': 500}})

def guitar(ident, pan, drive):
    return song.part(ident, 'rhythm', 'fsbs_direct 0:0', strings=STANDARD,
                     mix={'level_dbfs': -21, 'pan': pan, 'highpass': 90, 'reverb_db': -30, 'eq': [[750, -3]],
                          'amp': {'voice': 'high_gain', 'drive': drive}})

gtr_l = guitar('gtr_l', -0.9, 0.88)
gtr_r = guitar('gtr_r', 0.9, 0.82)
bass = song.part('bass', 'bass', 'bass_darkblack 0:33',
                 mix={'level_dbfs': -19, 'reverb_db': None, 'highpass': 30, 'amp': {'voice': 'bass', 'drive': 0.6}})
drums909 = song.part('drums909', 'drums', engine='drum_synth', drums=True, kit={'style': '909'},
                     mix={'level_dbfs': -17, 'reverb_db': -24})
kit = song.part('kit', 'drums', 'rusty 0:0', mix={'level_dbfs': -17, 'reverb_db': -24})

# ---- the riff, on synth bass (a, b), doubled gritty (b), on guitars (palm-muted from 13, open from c) ----
def riff_bar(bar, synth=False, gritty=False, guitars=None, real_bass=False):
    for k, root in enumerate(RIFF):
        beat = 1 + 0.5 * k
        f = FRET[root]
        if synth:
            synthbass.note(bar, beat, 28 + f + (12 if root != 'E' else 0), 0.5, velocity=104 if root != 'E' else 92, gate=0.7)
        if gritty:
            grit.note(bar, beat, 40 + f, 0.5, velocity=96, gate=0.6)
        if guitars:
            for g in (gtr_l, gtr_r):
                if root == 'E':
                    g.fret(bar, beat, 6, 0, 0.5, velocity=guitars - 6, mute='palm')
                else:
                    g.shape(bar, beat, [(6, f), (5, f + 2), (4, f + 2)], 0.5, velocity=guitars,
                            mute='palm' if guitars < 110 else None)
        if real_bass:
            bass.note(bar, beat, 28 + f, 0.5, velocity=106, gate=0.75 if root == 'E' else None)

def plain_bar(bar, sym, synth=False, gritty=False, guitars=None, real_bass=False):
    root = sym.rstrip('m')
    f = FRET[root]
    for k in range(8):
        beat = 1 + 0.5 * k
        if synth:
            synthbass.note(bar, beat, 28 + f + (12 if k % 2 else 0), 0.5, velocity=100 if k % 2 == 0 else 86, gate=0.7)
        if gritty:
            grit.note(bar, beat, 40 + f, 0.5, velocity=92, gate=0.6)
        if guitars:
            for g in (gtr_l, gtr_r):
                g.shape(bar, beat, [(6, f), (5, f + 2), (4, f + 2)], 0.5, velocity=guitars - (0 if k % 2 == 0 else 8),
                        mute='palm' if guitars < 110 else None)
        if real_bass:
            bass.note(bar, beat, 28 + f, 0.5, velocity=104)

for bar in range(1, 33):
    sym = CHORDS4[(bar - 1) % 4]
    chord_sym(bar, 1, sym)
    sec = 'abcd'[(bar - 1) // 8]
    kw = {'synth': sec in 'ab', 'gritty': bar >= 13 and bar <= 16 or sec == 'd',
          'guitars': (100 if 13 <= bar <= 15 else 120) if bar >= 13 else None, 'real_bass': sec in 'cd'}
    if bar == 16:  # the hinge: the riff alone, every riff part in unison
        kw = {'synth': True, 'gritty': True, 'guitars': 122, 'real_bass': True}
    if sym == 'Em':
        riff_bar(bar, **kw)
    else:
        plain_bar(bar, sym, **kw)

# ---- the hook: a and b, and riding the steamroller in c and d ----
HOOK = [
    (1, 1, 'B4', .5), (1, 1.5, 'E5', .5), (1, 2, 'G5', .75), (1, 2.75, 'F#5', .75), (1, 3.5, 'E5', .5), (1, 4, 'B4', 1),
    (2, 1, 'D5', .5), (2, 1.5, 'E5', .5), (2, 2, 'G5', 1), (2, 3, 'A5', .5), (2, 3.5, 'G5', .5), (2, 4, 'E5', 1),
    (3, 1, 'E5', .5), (3, 1.5, 'G5', .5), (3, 2, 'C6', .75), (3, 2.75, 'B5', .75), (3, 3.5, 'G5', .5), (3, 4, 'E5', 1),
    (4, 1, 'F#5', 1.5), (4, 2.5, 'A5', .5), (4, 3, 'D6', 1), (4, 4, 'A5', 1),
]
for start in (5, 9, 13, 21, 25, 29):
    for bar, beat, p, n in HOOK:
        b = start + bar - 1
        if b == 16:
            continue  # the hinge leaves the riff alone
        lead.note(b, beat, p, n, velocity=(90 if start < 21 else 104) + (6 if beat == 1 else 0))

# ---- the waffle arpeggio: a 4 x 4 grid of sixteenths through the chord ----
for i, v in enumerate(voice_lead([CHORDS4[i % 4] for i in range(32)], voices=4, low=64, high=83)):
    bar = 1 + i
    if 16 <= bar <= 24:
        continue
    v = sorted(v)
    for k in range(16):
        arp.note(bar, 1 + 0.25 * k, v[[0, 2, 1, 3][k % 4]], 0.25, velocity=76 if k % 4 == 0 else 58, gate=0.5)

# ---- drums: the 909 for a and b, the kit for c and d (the 909 clap stays on in d) ----
for bar in range(1, 16):
    for beat in (1, 2, 3, 4):
        drums909.note(bar, beat, 36, 0.5, velocity=112 if beat == 1 else 104)
    if bar >= 3:
        for beat in (2, 4):
            drums909.note(bar, beat, 39, 0.5, velocity=98)
        for beat in (1.5, 2.5, 3.5, 4.5):
            drums909.note(bar, beat, 46, 0.5, velocity=80)
    if bar >= 9:
        for k in range(16):
            if k % 4 != 2:
                drums909.note(bar, 1 + 0.25 * k, 42, 0.25, velocity=66)
drums909.note(1, 1, 49, 2, velocity=100)
drums909.note(9, 1, 49, 2, velocity=104)
for k in range(8):  # the hinge: kick and snare on the riff's eighths, together
    kit.note(16, 1 + 0.5 * k, 36 if RIFF[k] == 'E' else 38, 0.5, velocity=118)
for bar in range(17, 33):  # thrash beat; double kick in d
    for k in range(8):
        kit.note(bar, 1 + 0.5 * k, 51 if bar < 25 else 57 if k % 2 == 0 else 51, 0.5, velocity=88 if k % 2 == 0 else 74)
        if k % 2 == 1:
            kit.note(bar, 1 + 0.5 * k, 38, 0.5, velocity=110)
        elif bar < 25:
            kit.note(bar, 1 + 0.5 * k, 36, 0.5, velocity=114)
    if bar >= 25:
        for k in range(16):
            kit.note(bar, 1 + 0.25 * k, 36, 0.25, velocity=108 if k % 2 == 0 else 96)
        for beat in (2, 4):
            drums909.note(bar, beat, 39, 0.5, velocity=100)
kit.note(17, 1, 49, 2, velocity=120)
kit.note(25, 1, 49, 2, velocity=120)
kit.note(21, 1, 52, 1, velocity=112)

song.project['association'] = association(HERE, (
    'A ruler-straight street of identical mailboxes and igloo-white houses; a waffle iron beeps in every kitchen, the '
    'hedges are trimmed square, tassels hang from the porch lamps, pinecones and basil in neat pots. Then a '
    'steamroller swings round the corner on a broken hinge and flattens it all into gritty mud, and the street '
    'turns into a hockey brawl.'), [
    {'level': 'form', 'what': 'the hinge: bar 16 has the riff alone with every part that plays it in unison, the '
     'pivot where the synth bass hands it to the guitars', 'where': 'bar 16'},
    {'level': 'sounds', 'what': 'gritty: a bitcrushed double of the riff; the steamroller: distorted guitars and the '
     'acoustic kit replace the synth bass and the 909', 'where': 'grit, gtr_l, gtr_r, kit'},
    {'level': 'rhythm', 'what': 'ruler and waffle: a 4 x 4 grid of sixteenths in the arpeggio and quantised 909 in a '
     'and b; the brawl: the thrash beat and double kick', 'where': 'arp, drums'},
    {'level': 'melody', 'what': 'the riff stays one riff (E pedal, G, the Bb tritone, A) from synth bass to guitars, '
     'and the techno-pop hook rides on top of the thrash', 'where': 'all'},
])
song.project['style'] = {'primary': 'pop/synth-pop', 'borrow': {'rhythm': 'rock/thrash', 'timbre': 'rock/thrash'}}
song.project['plan'] = {
    'identity': 'one E-pedal riff with a tritone that a synth bass plays, then thrash guitars',
    'high_point': {'section': 'd', 'means': 'thrash with double kick under the techno-pop hook, the 909 clap and the arpeggio'},
    'sections': [
        {'section': 'a', 'sounds': ['synthbass', 'arp', 'lead', 'drums909'], 'leads': 'lead'},
        {'section': 'b', 'sounds': ['synthbass', 'grit', 'arp', 'lead', 'gtr_l', 'gtr_r', 'bass', 'kit', 'drums909'],
         'leads': 'lead', 'differs': 'the gritty double and the guitars creep in; the hinge at bar 16'},
        {'section': 'c', 'sounds': ['gtr_l', 'gtr_r', 'bass', 'lead', 'kit'], 'leads': 'lead',
         'differs': 'the guitars and the kit take over on the thrash beat'},
        {'section': 'd', 'sounds': ['gtr_l', 'gtr_r', 'bass', 'grit', 'arp', 'lead', 'kit', 'drums909'], 'leads': 'lead',
         'differs': 'double kick, the clap and the arpeggio back'},
    ],
}
song.project['loop'] = {'start_bar': 0}
song.project['mix']['target_lufs'] = -14
song.project['decisions'] = [
    'outside_chord.accompaniment: the riff\'s G, Bb and A stabs over the E pedal are thrash\'s chromatic, tritone riff over the Em bar (rock-and-metal.md); the chords stay Em, C, D',
    'outside_chord.bass: the bass parts double that riff',
    'parallels: the hook meets the riff\'s doubles at the octave in passing; the riff parts double on purpose',
    'loop_seam.timbre: the seam goes from the brawl back to the tidy street, meant: the loop starts the story again',
    'highpass:gtr_l: the bass doubles the riff an octave below (rock-and-metal.md, The mix)',
    'highpass:gtr_r: as gtr_l',
]

expression.apply(song.project, {'drums909': None, 'kit': {'feel_ms': 0}, 'arp': None, 'grit': None,
                                'synthbass': {'feel_ms': 0}}, seed=SEED, drift='time')
song.save(HERE / 'song.json')
