"""Renders and packages the MW weapon sounds (PLAN.md MW1).

For every <sound>/song.json that compose.py wrote: render it to <sound>/final (with --render, or when it has none),
then write audio_src/stems/weapons/<sound>.ogg (loops: the render's loop.ogg with its loop tags; one-shots: the master
trimmed and faded to LENGTH), audio_src/midi/weapons/<sound>.mid, and one LMMS project audio_src/lmms/17_weapons.mmp
with every sound two bars after the last (parts on stand-in LMMS sounds, a muted `render: <sound>` track each).

Run with the music-tools venv: python package.py [--render]"""
import json
import shutil
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
AUDIO = HERE.parent.parent
sys.path.insert(0, str(HERE.parent))
from _package import FFMPEG, lmms, stand_in  # noqa: E402

STUDIO = Path.home() / '.claude/plugins/cache/music-skill/music-skill/0.9.0/skills/music-production/scripts/studio.py'
PYTHON = Path.home() / 'Dev/music-tools/.venv/bin/python'
CONFIG = Path.home() / 'Dev/music-tools/local-config.studio.json'
ORDER = ['primary_1', 'primary_2', 'primary_2_alt', 'primary_3', 'primary_4', 'primary_surge', 'tap',
         'charge', 'charge_full', 'release', 'release_full', 'heavy_d', 'heavy_bb', 'heavy_a']
# One-shots: (seconds kept, fade-out seconds at the end). charge is exactly Tune.charge_time (1.0 s).
LENGTH = {'tap': (0.4, 0.15), 'charge': (1.0, 0.02), 'release': (0.8, 0.3), 'release_full': (3.0, 0.8),
          'heavy_d': (0.6, 0.25), 'heavy_bb': (0.6, 0.25), 'heavy_a': (0.6, 0.25)}


def render(sound):
    final = HERE / sound / 'final'
    if final.exists():
        shutil.rmtree(final)
    r = subprocess.run([str(PYTHON), str(STUDIO), 'render', str(HERE / sound / 'song.json'), '--config', str(CONFIG),
                        '--output', str(final)], capture_output=True, text=True)
    print(sound, (r.stdout + r.stderr).strip().splitlines()[0] if (r.stdout + r.stderr).strip() else r.returncode)
    if r.returncode:
        raise SystemExit(r.stdout + r.stderr)


def main(force):
    stems, midi = AUDIO / 'stems' / 'weapons', AUDIO / 'midi' / 'weapons'
    stems.mkdir(parents=True, exist_ok=True)
    midi.mkdir(parents=True, exist_ok=True)
    lmms.new_project(tempo=120, time_signature='4/4', lmms_version='1.2')
    for k, sound in enumerate(ORDER):
        final = HERE / sound / 'final'
        if force or not (final / 'master.wav').exists():
            render(sound)
        out = stems / f'{sound}.ogg'
        if sound in LENGTH:
            keep, fade = LENGTH[sound]
            subprocess.run([FFMPEG, '-y', '-loglevel', 'error', '-i', str(final / 'master.wav'), '-t', str(keep),
                            '-af', f'afade=t=out:st={keep - fade}:d={fade}', '-c:a', 'libvorbis', '-q:a', '6',
                            str(out)], check=True)
        else:
            shutil.copy2(final / 'loop.ogg', out)
        shutil.copy2(final / 'composition.mid', midi / f'{sound}.mid')

        bar = 1 + 2 * k
        tracks = {t['id']: t for t in json.loads((HERE / sound / 'song.json').read_text())['tracks']}
        for f in sorted((final / 'midi').glob('*.mid')):
            if f.stem not in tracks:
                continue
            r = lmms.import_midi(str(f), bar=bar, use_tempo=False)
            for m in (json.loads(r) if isinstance(r, str) else r)['tracks_created']:
                name = f'{sound}: {f.stem}'
                lmms.update_track(m['track'], name=name)
                preset = stand_in(tracks[f.stem]) if not tracks[f.stem].get('drums') else None
                if preset:
                    lmms.set_instrument(name, preset=preset)
        lmms.add_sample_track(f'render: {sound}')
        lmms.add_sample_clip(f'render: {sound}', str(out), bar=bar)
        lmms.update_track(f'render: {sound}', muted=True)
    print(lmms.save_project(str(AUDIO / 'lmms' / '17_weapons.mmp')))


if __name__ == '__main__':
    main('--render' in sys.argv)
