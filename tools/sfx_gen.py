#!/usr/bin/env python3
"""Placeholder sound effects, sfxr style (milestone S2).

Writes content/sounds/wav/<id>[_n].wav and, for a sound that has no .tres yet, content/sounds/<id>.tres
(a SoundDef). Existing .tres files are left alone (they may have been tuned in the inspector);
pass --defs to rewrite them too. Run from the project root:

    python3 tools/sfx_gen.py            # wavs, plus any missing .tres
    python3 tools/sfx_gen.py --defs     # rewrite every .tres from the table as well
    python3 tools/sfx_gen.py fire_scythe scythe_kill   # only these sounds

Then let Godot import (open the editor, or `godot --headless --import`).

Tone (PLAN.md, S): dry and synthy, small and readable, not cartoony. Python stdlib only.
Each recipe is a list of layers; each layer is a dict of the synth's settings (see `layer`).
"""
import math
import os
import random
import struct
import sys
import wave

RATE = 44100
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "content", "sounds")
WAV = os.path.join(OUT, "wav")


# ---------------- the synth ----------------

def layer(n, rng, wave="square", f0=440.0, f1=None, curve=1.0, dur=0.1, attack=0.002, decay=1.0,
          duty=0.5, vib=0.0, vib_rate=0.0, am=0.0, am_rate=0.0, lp=None, lp1=None, hp=None, gain=1.0,
          arp=None, delay=0.0, hold=0.0):
    """One voice, `n` samples long. Frequency slides f0 → f1 (shaped by curve), the envelope rises
    over `attack`, holds `hold` (0 to 1 of the rest) and falls with power `decay`. lp / hp: one-pole
    filter cutoffs in Hz (lp slides to lp1). arp: [(time, frequency ×), ...]."""
    f1 = f0 if f1 is None else f1
    out = [0.0] * n
    start = int(delay * RATE)
    length = min(n - start, int(dur * RATE))
    phase = 0.0
    lp_y = 0.0
    hp_y = 0.0
    hp_x = 0.0
    noise_v = 0.0
    noise_t = 0.0
    for i in range(length):
        t = i / RATE
        k = i / max(1, length - 1)
        f = f0 + (f1 - f0) * (k ** curve)
        if arp:
            for at, mul in arp:
                if t >= at:
                    f = f0 * mul
        if vib:
            f *= 1.0 + vib * math.sin(2 * math.pi * vib_rate * t)
        phase = (phase + f / RATE) % 1.0
        if wave == "square":
            s = 1.0 if phase < duty else -1.0
        elif wave == "saw":
            s = 2.0 * phase - 1.0
        elif wave == "tri":
            s = 4.0 * abs(phase - 0.5) - 1.0
        elif wave == "sine":
            s = math.sin(2 * math.pi * phase)
        else:  # noise, resampled at f (higher f: brighter)
            noise_t += f / RATE
            if noise_t >= 1.0:
                noise_t %= 1.0
                noise_v = rng.uniform(-1.0, 1.0)
            s = noise_v
        if am:
            s *= 1.0 - am * (0.5 + 0.5 * math.sin(2 * math.pi * am_rate * t))
        if lp:
            c = lp + ((lp1 if lp1 else lp) - lp) * k
            a = 1.0 - math.exp(-2 * math.pi * c / RATE)
            lp_y += a * (s - lp_y)
            s = lp_y
        if hp:
            a = 1.0 / (1.0 + 2 * math.pi * hp / RATE)
            hp_y = a * (hp_y + s - hp_x)
            hp_x = s
            s = hp_y
        env = min(1.0, t / attack) if attack > 0 else 1.0
        if k > hold:
            env *= (1.0 - (k - hold) / max(1e-6, 1.0 - hold)) ** decay
        out[start + i] = s * env * gain
    return out


def render(layers, seed, loop=False):
    rng = random.Random(seed)
    dur = max(l.get("delay", 0.0) + l.get("dur", 0.1) for l in layers)
    n = int(dur * RATE)
    mix = [0.0] * n
    for spec in layers:
        spec = dict(spec)
        if loop:  # a loop keeps its level to the end
            spec.setdefault("hold", 1.0)
            spec.setdefault("attack", 0.0)
        for i, s in enumerate(layer(n, rng, **spec)):
            mix[i] += s
    if loop:  # a short crossfade of the end into the start hides the seam
        fade = int(0.01 * RATE)
        for i in range(fade):
            w = i / fade
            mix[i] = mix[i] * w + mix[n - fade + i] * (1.0 - w)
        mix = mix[: n - fade]
    else:  # no click at the end
        tail = min(len(mix), int(0.004 * RATE))
        for i in range(tail):
            mix[-1 - i] *= i / tail
    peak = max(1e-6, max(abs(s) for s in mix))
    return [s / peak * 0.8 for s in mix]


def write_wav(path, samples, loop=False):
    data = b"".join(struct.pack("<h", int(max(-1.0, min(1.0, s)) * 32767)) for s in samples)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data)
    if loop:  # a `smpl` chunk with one loop over the whole sound (Godot's import detects it)
        smpl = struct.pack("<9I", 0, 0, int(1e9 / RATE), 60, 0, 0, 0, 1, 0)
        smpl += struct.pack("<6I", 0, 0, 0, len(samples) - 1, 0, 0)
        with open(path, "r+b") as f:
            f.seek(0, 2)
            f.write(b"smpl" + struct.pack("<I", len(smpl)) + smpl)
            size = f.tell() - 8
            f.seek(4)
            f.write(struct.pack("<I", size))


# ---------------- the sounds ----------------
# id: (layers, def settings, variants). Def settings: vol (dB), pitch (min, max), voices, gap,
# bus, pos (positional), loop.

def S(layers, vol=-10.0, pitch=(0.95, 1.05), voices=4, gap=0.0, bus="SFX", pos=True, loop=False, variants=1, duck=0.0):
    return {"layers": layers, "vol": vol, "pitch": pitch, "voices": voices, "gap": gap, "bus": bus,
            "pos": pos, "loop": loop, "variants": variants, "duck": duck}


def click(lp=4000.0, dur=0.02, gain=0.6):
    return {"wave": "noise", "f0": 20000.0, "dur": dur, "decay": 3.0, "lp": lp, "gain": gain}


SOUNDS = {
    # --- the player: primaries (one each), the special, the heavies, moving, hurt ---
    # Weapons: mostly filtered noise (air and grit) over a short low body, little pure tone.
    # Small and natural rather than blips: a "pft", "thup" or "chuff", not a "bloop".
    "fire": S([{"wave": "noise", "f0": 16000, "dur": 0.05, "decay": 3.0, "lp": 2500, "hp": 300},
               {"wave": "sine", "f0": 160, "f1": 90, "dur": 0.04, "decay": 2.0, "gain": 0.5}],
              vol=-16, voices=3, gap=0.04, pos=False),
    "fire_crystals": S([{"wave": "noise", "f0": 20000, "dur": 0.04, "decay": 3.0, "lp": 5000, "lp1": 2000, "hp": 1200, "gain": 0.8},
                        {"wave": "sine", "f0": 900, "f1": 700, "dur": 0.025, "decay": 2.5, "gain": 0.12},
                        {"wave": "sine", "f0": 140, "f1": 90, "dur": 0.03, "decay": 2.0, "gain": 0.3}],
                       vol=-19, pitch=(0.92, 1.08), voices=3, gap=0.07, pos=False, variants=3),
    "fire_spread": S([{"wave": "noise", "f0": 16000, "dur": 0.06, "decay": 2.6, "lp": 3000, "lp1": 1200, "hp": 400},
                      {"wave": "sine", "f0": 140, "f1": 80, "dur": 0.05, "decay": 2.0, "gain": 0.5}],
                     vol=-17, voices=3, gap=0.07, pos=False, variants=2),
    "fire_shotgun": S([{"wave": "noise", "f0": 16000, "dur": 0.22, "decay": 2.2, "lp": 2500, "lp1": 400, "hp": 80},
                       {"wave": "sine", "f0": 90, "f1": 40, "dur": 0.15, "decay": 1.6, "gain": 0.9}],
                      vol=-12, pitch=(0.9, 1.05), voices=2, gap=0.08, pos=False),
    "fire_helix": S([{"wave": "noise", "f0": 16000, "dur": 0.08, "attack": 0.01, "decay": 2.0, "lp": 1800, "lp1": 3500, "hp": 600},
                     {"wave": "sine", "f0": 300, "f1": 420, "dur": 0.07, "vib": 0.05, "vib_rate": 30, "decay": 2.0, "gain": 0.15}],
                    vol=-16, voices=3, gap=0.05, pos=False),
    "fire_boomerang": S([{"wave": "noise", "f0": 16000, "dur": 0.2, "attack": 0.05, "decay": 1.5, "lp": 800, "lp1": 2000, "hp": 200}],
                        vol=-14, voices=2, gap=0.08, pos=False),
    "fire_gatling": S([{"wave": "noise", "f0": 16000, "dur": 0.03, "decay": 3.0, "lp": 3000, "hp": 500},
                       {"wave": "sine", "f0": 120, "f1": 70, "dur": 0.03, "decay": 2.0, "gain": 0.6}],
                      vol=-21, pitch=(0.94, 1.06), voices=3, gap=0.05, pos=False, variants=3),
    "fire_chainsaw": S([{"wave": "saw", "f0": 56, "dur": 0.5, "am": 0.5, "am_rate": 28, "lp": 900},
                        {"wave": "noise", "f0": 16000, "dur": 0.5, "am": 0.4, "am_rate": 28, "lp": 1200, "hp": 150, "gain": 0.5}],
                       vol=-14, pitch=(1.0, 1.0), voices=2, pos=False, loop=True),
    "charge": S([{"wave": "sine", "f0": 220, "dur": 0.5, "am": 0.3, "am_rate": 8},
                 {"wave": "square", "f0": 330, "dur": 0.5, "duty": 0.2, "am": 0.5, "am_rate": 8, "lp": 1500, "gain": 0.25},
                 {"wave": "sine", "f0": 440, "dur": 0.5, "gain": 0.3}],
                vol=-16, pitch=(1.0, 1.0), voices=2, pos=False, loop=True),
    "release": S([{"wave": "noise", "f0": 16000, "dur": 0.14, "decay": 2.0, "lp": 1500, "lp1": 400, "hp": 60},
                  {"wave": "sine", "f0": 110, "f1": 50, "dur": 0.12, "decay": 1.6, "gain": 0.7}],
                 vol=-12, voices=2, gap=0.05, pos=False),
    "release_full": S([{"wave": "noise", "f0": 16000, "dur": 0.4, "decay": 1.8, "lp": 2000, "lp1": 250, "hp": 40},
                       {"wave": "sine", "f0": 80, "f1": 35, "dur": 0.35, "decay": 1.4, "gain": 0.9}],
                      vol=-10, voices=2, gap=0.12, pos=False),
    "heavy": S([{"wave": "sine", "f0": 150, "f1": 50, "dur": 0.13, "decay": 1.6}, click(3000, 0.03, 0.6)],
               vol=-9, voices=2, gap=0.05, pos=False),
    "heavy_punch": S([{"wave": "sine", "f0": 160, "f1": 48, "dur": 0.13, "decay": 1.5},
                      {"wave": "square", "f0": 90, "f1": 45, "dur": 0.08, "duty": 0.5, "decay": 2.0, "lp": 700, "gain": 0.5},
                      click(3500, 0.03, 0.7)], vol=-9, voices=2, gap=0.05, pos=False),
    "heavy_swipe": S([{"wave": "noise", "f0": 12000, "dur": 0.15, "attack": 0.03, "decay": 1.5, "lp": 900, "lp1": 4000, "hp": 300}],
                     vol=-10, voices=2, gap=0.05, pos=False),
    "heavy_long_swipe": S([{"wave": "noise", "f0": 12000, "dur": 0.24, "attack": 0.05, "decay": 1.4, "lp": 700, "lp1": 3500, "hp": 250},
                           {"wave": "sine", "f0": 180, "f1": 120, "dur": 0.2, "decay": 1.5, "gain": 0.3}],
                          vol=-10, voices=2, gap=0.05, pos=False),
    "heavy_uppercut": S([{"wave": "sine", "f0": 110, "f1": 320, "dur": 0.18, "decay": 1.4},
                         {"wave": "noise", "f0": 10000, "dur": 0.16, "attack": 0.02, "lp": 1200, "lp1": 4000, "gain": 0.5}],
                        vol=-10, voices=2, gap=0.05, pos=False),
    "heavy_ram": S([{"wave": "saw", "f0": 95, "f1": 60, "dur": 0.3, "decay": 1.2, "lp": 900},
                    {"wave": "noise", "f0": 8000, "dur": 0.28, "attack": 0.03, "lp": 1500, "gain": 0.5}],
                   vol=-10, voices=2, gap=0.05, pos=False),
    "heavy_shockwave": S([{"wave": "sine", "f0": 85, "f1": 30, "dur": 0.5, "decay": 1.3},
                          {"wave": "noise", "f0": 6000, "dur": 0.45, "decay": 1.6, "lp": 700, "lp1": 200, "gain": 0.7}],
                         vol=-8, voices=2, gap=0.05, pos=False),
    "block": S([{"wave": "square", "f0": 520, "dur": 0.08, "duty": 0.5, "decay": 2.5, "lp": 3000},
                {"wave": "square", "f0": 790, "dur": 0.08, "duty": 0.5, "decay": 2.5, "lp": 3000, "gain": 0.6}],
               vol=-15, voices=1, gap=0.15, pos=False),
    "reflect": S([{"wave": "sine", "f0": 900, "f1": 1900, "dur": 0.08, "decay": 1.5},
                  {"wave": "square", "f0": 1800, "f1": 2400, "dur": 0.04, "duty": 0.2, "decay": 2.0, "gain": 0.25}],
                 vol=-14, voices=2, gap=0.06, pos=False),
    "boost": S([{"wave": "noise", "f0": 12000, "dur": 0.25, "attack": 0.03, "decay": 1.6, "lp": 400, "lp1": 2400, "gain": 0.8}],
               vol=-16, voices=1, gap=0.1, pos=False),
    "flip": S([{"wave": "tri", "f0": 600, "f1": 900, "dur": 0.04, "decay": 1.5}], vol=-20, voices=1, gap=0.05, pos=False),
    "hurt": S([{"wave": "square", "f0": 420, "f1": 140, "dur": 0.24, "duty": 0.45, "vib": 0.12, "vib_rate": 32, "decay": 1.2, "lp": 3500},
               {"wave": "noise", "f0": 9000, "dur": 0.12, "decay": 2.0, "lp": 3000, "gain": 0.5}],
              vol=-4, pitch=(0.97, 1.03), voices=1, gap=0.2, pos=False, duck=0.4),
    "death": S([{"wave": "saw", "f0": 320, "f1": 38, "dur": 0.95, "curve": 0.6, "decay": 1.2, "lp": 2500, "lp1": 300},
                {"wave": "noise", "f0": 6000, "dur": 0.8, "decay": 1.5, "lp": 1800, "lp1": 200, "gain": 0.6}],
               vol=-6, pitch=(1.0, 1.0), voices=1, gap=0.5, pos=False),
    # --- hits and enemies ---
    "hit": S([click(4500, 0.03, 0.8), {"wave": "square", "f0": 230, "f1": 120, "dur": 0.045, "duty": 0.5, "decay": 2.0, "lp": 2000, "gain": 0.6}],
             vol=-18, pitch=(0.88, 1.12), voices=3, gap=0.04, variants=3),
    "kill": S([{"wave": "square", "f0": 520, "f1": 80, "dur": 0.12, "duty": 0.5, "decay": 1.4, "lp": 3000},
               {"wave": "noise", "f0": 8000, "dur": 0.1, "decay": 2.0, "lp": 2500, "gain": 0.6}],
              vol=-14, pitch=(0.9, 1.1), voices=3, gap=0.05, variants=2),
    "kill_elite": S([{"wave": "saw", "f0": 300, "f1": 45, "dur": 0.35, "decay": 1.3, "lp": 2000, "lp1": 400},
                     {"wave": "noise", "f0": 8000, "dur": 0.3, "decay": 1.6, "lp": 2500, "lp1": 500, "gain": 0.7},
                     {"wave": "sine", "f0": 990, "dur": 0.25, "decay": 2.0, "gain": 0.25}],
                    vol=-9, voices=2, gap=0.08),
    "enemy_shot": S([{"wave": "sine", "f0": 520, "f1": 340, "dur": 0.07, "decay": 1.6},
                     {"wave": "square", "f0": 260, "f1": 170, "dur": 0.05, "duty": 0.25, "decay": 2.0, "lp": 1500, "gain": 0.3}],
                    vol=-18, voices=3, gap=0.06),
    "enemy_tell": S([{"wave": "sine", "f0": 1050, "dur": 0.13, "arp": [(0.0, 1.0), (0.065, 1.26)], "decay": 0.6}],
                    vol=-21, pitch=(0.98, 1.02), voices=2, gap=0.15),
    "enrage": S([{"wave": "saw", "f0": 60, "f1": 110, "dur": 0.65, "vib": 0.1, "vib_rate": 11, "decay": 1.0, "lp": 1200},
                 {"wave": "noise", "f0": 5000, "dur": 0.6, "attack": 0.1, "lp": 900, "gain": 0.4}],
                vol=-7, pitch=(1.0, 1.0), voices=1, gap=1.0),
    "tear": S([{"wave": "noise", "f0": 14000, "dur": 0.42, "attack": 0.05, "decay": 1.3, "lp": 3500, "lp1": 500, "hp": 200},
               {"wave": "sine", "f0": 210, "f1": 150, "dur": 0.4, "vib": 0.2, "vib_rate": 9, "decay": 1.2, "gain": 0.4}],
              vol=-12, voices=3, gap=0.12),
    # --- pickups and systems ---
    "ink": S([{"wave": "sine", "f0": 1300, "f1": 1750, "dur": 0.035, "decay": 2.0}], vol=-21, pitch=(0.9, 1.15), voices=3, gap=0.05, pos=False, variants=3),
    "scrap": S([{"wave": "square", "f0": 900, "dur": 0.08, "duty": 0.3, "arp": [(0.0, 1.0), (0.035, 1.5)], "decay": 1.2, "lp": 5000}],
               vol=-17, voices=2, gap=0.05, pos=False),
    "relic": S([{"wave": "sine", "f0": 660, "dur": 0.45, "arp": [(0.0, 1.0), (0.08, 1.333), (0.16, 2.0)], "decay": 1.0},
                {"wave": "tri", "f0": 1320, "dur": 0.45, "arp": [(0.0, 1.0), (0.08, 1.333), (0.16, 2.0)], "decay": 1.2, "gain": 0.3}],
               vol=-10, pitch=(1.0, 1.0), voices=1, gap=0.2, pos=False),
    "level_up": S([{"wave": "square", "f0": 523, "dur": 0.55, "duty": 0.3, "arp": [(0.0, 1.0), (0.09, 1.26), (0.18, 1.5), (0.27, 2.0)], "decay": 0.9, "lp": 4000},
                   {"wave": "sine", "f0": 1046, "dur": 0.55, "arp": [(0.0, 1.0), (0.09, 1.26), (0.18, 1.5), (0.27, 2.0)], "decay": 1.0, "gain": 0.4}],
                  vol=-11, pitch=(1.0, 1.0), voices=1, gap=0.3, pos=False),
    "surge_ready": S([{"wave": "sine", "f0": 880, "f1": 1760, "dur": 0.22, "decay": 1.2},
                      {"wave": "sine", "f0": 1320, "dur": 0.3, "delay": 0.08, "decay": 1.5, "gain": 0.5}],
                     vol=-11, pitch=(1.0, 1.0), voices=1, gap=0.5, pos=False),
    "surge_start": S([{"wave": "saw", "f0": 110, "f1": 440, "dur": 0.55, "curve": 0.7, "decay": 0.8, "lp": 800, "lp1": 5000},
                      {"wave": "noise", "f0": 12000, "dur": 0.5, "attack": 0.2, "decay": 1.0, "lp": 1000, "lp1": 6000, "gain": 0.5}],
                     vol=-6, pitch=(1.0, 1.0), voices=1, gap=0.5, pos=False),
    "surge_end": S([{"wave": "square", "f0": 440, "f1": 55, "dur": 0.38, "curve": 0.5, "duty": 0.5, "decay": 1.1, "lp": 4000, "lp1": 500},
                    {"wave": "sine", "f0": 70, "f1": 35, "dur": 0.3, "decay": 1.4, "gain": 0.8},
                    click(3000, 0.04, 0.8)],
                   vol=-3, pitch=(1.0, 1.0), voices=1, gap=0.5, pos=False, duck=0.6),
    # --- UI ---
    "ui_open": S([{"wave": "tri", "f0": 480, "f1": 820, "dur": 0.07, "decay": 1.5}], vol=-14, voices=1, gap=0.05, bus="UI", pos=False),
    "ui_close": S([{"wave": "tri", "f0": 820, "f1": 480, "dur": 0.07, "decay": 1.5}], vol=-14, voices=1, gap=0.05, bus="UI", pos=False),
    "ui_select": S([{"wave": "square", "f0": 1000, "dur": 0.025, "duty": 0.3, "decay": 2.0, "lp": 5000}], vol=-18, voices=2, gap=0.03, bus="UI", pos=False),
    "talk": S([{"wave": "square", "f0": 680, "dur": 0.035, "duty": 0.35, "decay": 1.5, "lp": 3000}], vol=-15, pitch=(0.88, 1.15), voices=1, gap=0.04, bus="UI", pos=False),
    "travel": S([{"wave": "noise", "f0": 12000, "dur": 0.5, "attack": 0.08, "decay": 1.2, "lp": 3000, "lp1": 300},
                 {"wave": "sine", "f0": 300, "f1": 120, "dur": 0.45, "decay": 1.2, "gain": 0.4}],
                vol=-12, pitch=(1.0, 1.0), voices=1, gap=0.3, bus="UI", pos=False),
    # --- the legendaries (L): loud on purpose ---
    # THE ??? SCYTHE: bouncy old-console blips, square waves made from scratch (sfxr style).
    "fire_scythe": S([{"wave": "square", "f0": 260, "f1": 820, "curve": 0.6, "dur": 0.13, "duty": 0.5, "decay": 1.3, "lp": 6000},
                      {"wave": "square", "f0": 520, "f1": 1640, "curve": 0.6, "dur": 0.1, "duty": 0.25, "decay": 1.6, "lp": 7000, "gain": 0.3}],
                     vol=-13, pitch=(0.95, 1.06), voices=2, gap=0.1, pos=False),
    "scythe_tentidrill": S([{"wave": "square", "f0": 392, "dur": 0.42, "duty": 0.5, "decay": 0.9, "lp": 6000,
                             "arp": [(0.0, 1.0), (0.05, 1.26), (0.1, 1.5), (0.15, 2.0), (0.2, 2.52), (0.25, 3.0), (0.3, 4.0)]},
                            {"wave": "tri", "f0": 196, "f1": 392, "dur": 0.4, "decay": 1.0, "gain": 0.5}],
                           vol=-10, pitch=(1.0, 1.0), voices=1, gap=0.2),
    "scythe_kill": S([{"wave": "square", "f0": 988, "dur": 0.3, "duty": 0.5, "decay": 1.1, "lp": 8000,
                       "arp": [(0.0, 1.0), (0.07, 1.335)]}],
                     vol=-14, pitch=(1.0, 1.0), voices=2, gap=0.07),
    # THE FROST SCEPTER: a cold crackle; frozen enemies breaking like glass.
    "fire_frost_scepter": S([{"wave": "noise", "f0": 22000, "dur": 0.07, "decay": 2.5, "lp": 9000, "hp": 3000, "am": 0.7, "am_rate": 90},
                             {"wave": "sine", "f0": 2400, "f1": 1800, "dur": 0.05, "decay": 2.5, "gain": 0.2},
                             {"wave": "sine", "f0": 150, "f1": 100, "dur": 0.03, "decay": 2.0, "gain": 0.3}],
                            vol=-17, pitch=(0.9, 1.1), voices=3, gap=0.06, pos=False, variants=2),
    "ice_shatter": S([{"wave": "noise", "f0": 22000, "dur": 0.3, "decay": 2.2, "hp": 2500, "lp": 12000, "lp1": 4000},
                      {"wave": "sine", "f0": 3100, "dur": 0.25, "decay": 2.4, "gain": 0.35},
                      {"wave": "sine", "f0": 4270, "dur": 0.18, "delay": 0.02, "decay": 2.6, "gain": 0.25},
                      {"wave": "sine", "f0": 2290, "dur": 0.22, "delay": 0.04, "decay": 2.6, "gain": 0.25}],
                     vol=-11, pitch=(0.9, 1.12), voices=3, gap=0.05, variants=2),
    # THE BURNING MACE: a heavy whoosh; a crunch with a flame roar.
    "fire_burning_mace": S([{"wave": "noise", "f0": 12000, "dur": 0.3, "attack": 0.08, "decay": 1.4, "lp": 300, "lp1": 1800, "hp": 60},
                            {"wave": "sine", "f0": 70, "f1": 110, "dur": 0.25, "attack": 0.06, "decay": 1.5, "gain": 0.5}],
                           vol=-10, pitch=(0.9, 1.05), voices=2, gap=0.1, pos=False),
    "mace_hit": S([{"wave": "noise", "f0": 9000, "dur": 0.09, "decay": 2.2, "lp": 3000, "hp": 200},
                   {"wave": "sine", "f0": 120, "f1": 40, "dur": 0.2, "decay": 1.4},
                   {"wave": "square", "f0": 70, "f1": 45, "dur": 0.12, "duty": 0.5, "decay": 1.8, "lp": 500, "gain": 0.5},
                   {"wave": "noise", "f0": 6000, "dur": 0.55, "attack": 0.04, "decay": 1.2, "lp": 700, "lp1": 350, "am": 0.5, "am_rate": 23, "gain": 0.7}],
                  vol=-7, pitch=(0.9, 1.08), voices=2, gap=0.08, pos=False),
    # THE HONEY AXE: a wet spinning whoosh; a buzz loop that follows the swarm; a low red-bee drone.
    "fire_honey_axe": S([{"wave": "noise", "f0": 12000, "dur": 0.28, "attack": 0.04, "decay": 1.4, "lp": 600, "lp1": 2200, "hp": 150, "am": 0.6, "am_rate": 18},
                         {"wave": "sine", "f0": 180, "f1": 90, "dur": 0.12, "decay": 2.0, "vib": 0.3, "vib_rate": 25, "gain": 0.6}],
                        vol=-13, voices=2, gap=0.1, pos=False),
    "bees": S([{"wave": "saw", "f0": 215, "dur": 0.6, "vib": 0.04, "vib_rate": 11, "am": 0.35, "am_rate": 31, "lp": 1600},
               {"wave": "saw", "f0": 229, "dur": 0.6, "vib": 0.05, "vib_rate": 7, "am": 0.3, "am_rate": 23, "lp": 1400, "gain": 0.7},
               {"wave": "square", "f0": 323, "dur": 0.6, "duty": 0.2, "vib": 0.06, "vib_rate": 13, "lp": 1200, "gain": 0.25}],
              vol=-18, pitch=(1.0, 1.0), voices=2, pos=False, loop=True),
    "red_bee": S([{"wave": "saw", "f0": 62, "dur": 0.8, "vib": 0.03, "vib_rate": 5, "am": 0.3, "am_rate": 15, "lp": 500},
                  {"wave": "square", "f0": 93, "dur": 0.8, "duty": 0.4, "am": 0.4, "am_rate": 15, "lp": 380, "gain": 0.5}],
                 vol=-12, pitch=(1.0, 1.0), voices=1, pos=False, loop=True),
    # WATER (plans/water.md SW2): a wet slap with a falling bloop; a heavy one with a low thump and a
    # long hiss of falling drops; a skim loop of airy spray.
    "water_splash": S([{"wave": "noise", "f0": 14000, "dur": 0.16, "decay": 2.4, "lp": 3500, "lp1": 900, "hp": 250},
                       {"wave": "sine", "f0": 900, "f1": 320, "curve": 0.6, "dur": 0.07, "decay": 2.0, "gain": 0.35},
                       {"wave": "noise", "f0": 16000, "dur": 0.3, "delay": 0.06, "attack": 0.03, "decay": 2.0, "lp": 6000, "hp": 2000, "am": 0.6, "am_rate": 37, "gain": 0.35}],
                      vol=-13, pitch=(0.85, 1.15), voices=4, gap=0.05, variants=3),
    "water_splash_big": S([{"wave": "noise", "f0": 12000, "dur": 0.3, "decay": 2.0, "lp": 2500, "lp1": 500, "hp": 80},
                           {"wave": "sine", "f0": 110, "f1": 45, "dur": 0.25, "decay": 1.6, "gain": 0.6},
                           {"wave": "sine", "f0": 600, "f1": 200, "curve": 0.6, "dur": 0.12, "decay": 2.0, "gain": 0.3},
                           {"wave": "noise", "f0": 16000, "dur": 0.8, "delay": 0.12, "attack": 0.08, "decay": 1.6, "lp": 7000, "hp": 1800, "am": 0.5, "am_rate": 29, "gain": 0.45}],
                          vol=-9, pitch=(0.9, 1.08), voices=2, gap=0.1, variants=2),
    "water_skim": S([{"wave": "noise", "f0": 16000, "dur": 0.8, "lp": 5000, "hp": 1500, "am": 0.35, "am_rate": 19, "gain": 0.7},
                     {"wave": "noise", "f0": 9000, "dur": 0.8, "lp": 1200, "hp": 300, "am": 0.3, "am_rate": 7, "gain": 0.4}],
                    vol=-16, pitch=(1.0, 1.0), voices=1, loop=True),
}


def tres(sid, spec, files):
    lines = ['[gd_resource type="Resource" script_class="SoundDef" load_steps=%d format=3]' % (len(files) + 2), "",
             '[ext_resource type="Script" path="res://defs/sound_def.gd" id="1_def"]']
    for i, f in enumerate(files):
        lines.append('[ext_resource type="AudioStream" path="res://content/sounds/wav/%s" id="%d_s"]' % (f, i + 2))
    streams = ", ".join('ExtResource("%d_s")' % (i + 2) for i in range(len(files)))
    lines += ["", "[resource]", 'script = ExtResource("1_def")',
              "streams = Array[AudioStream]([%s])" % streams,
              "volume_db = %.1f" % spec["vol"],
              "pitch_min = %.2f" % spec["pitch"][0],
              "pitch_max = %.2f" % spec["pitch"][1],
              "voices_max = %d" % spec["voices"],
              "gap = %.3f" % spec["gap"],
              'bus = "%s"' % spec["bus"],
              "positional = %s" % ("true" if spec["pos"] else "false"),
              "loop = %s" % ("true" if spec["loop"] else "false"),
              "duck = %.2f" % spec["duck"], ""]
    return "\n".join(lines)


def main():
    rewrite = "--defs" in sys.argv
    only = [a for a in sys.argv[1:] if not a.startswith("--")]
    for sid in only:
        if sid not in SOUNDS:
            sys.exit("no sound %r in the table" % sid)
    os.makedirs(WAV, exist_ok=True)
    for sid, spec in SOUNDS.items():
        if only and sid not in only:
            continue
        files = []
        for v in range(spec["variants"]):
            name = sid + ("_%d" % (v + 1) if spec["variants"] > 1 else "") + ".wav"
            samples = render(spec["layers"], seed=sum(map(ord, sid)) * 10 + v,
                             loop=spec["loop"])
            if v > 0:  # variants: a touch of detune and length, so repeats don't sound stamped
                k = 1.0 + 0.04 * v * (1 if v % 2 else -1)
                samples = [samples[min(len(samples) - 1, int(i * k))] for i in range(int(len(samples) / k))]
            write_wav(os.path.join(WAV, name), samples, spec["loop"])
            files.append(name)
        path = os.path.join(OUT, sid + ".tres")
        if rewrite or not os.path.exists(path):
            with open(path, "w") as f:
                f.write(tres(sid, spec, files))
    print("%d sounds -> %s" % (len(only) if only else len(SOUNDS), os.path.relpath(OUT, ROOT)))


if __name__ == "__main__":
    main()
