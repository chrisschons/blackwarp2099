"""Packages a finished piece as the first music pass did: MIDI to audio_src/midi/<piece>/, stems and the loop as Ogg to
audio_src/stems/<piece>/, and an LMMS project audio_src/lmms/<name>.mmp (the parts as named tracks on stand-in LMMS
sounds, since LMMS 1.2 can't host Surge or the sample banks, plus a muted `render: loop` track with the real render).

Run with the music-tools venv: python _package.py <piece> <lmms name>   (e.g. ambient_a 5_balloon_coral)"""
import json
import shutil
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
AUDIO = HERE.parent
sys.path.insert(0, str(Path.home() / 'Dev/music-tools/lmms-mcp/src'))
from lmms_mcp import server as lmms  # noqa: E402

FFMPEG = subprocess.run(['brew', '--prefix', 'ffmpeg-full'], capture_output=True, text=True).stdout.strip() + '/bin/ffmpeg'


def stand_in(track):
    """A stand-in LMMS sound for a part, by what it is."""
    sf, role, engine = track.get('soundfont', ''), track['role'], track['engine']
    if sf == 'fsbs_direct':
        return 'ZynAddSubFX/Guitar/0001-Dist Guitar 1' if role == 'melody' else 'ZynAddSubFX/Guitar/0033-Trash Guitar 1'
    if sf.startswith('bass_'):
        return 'ZynAddSubFX/olivers-100/0017-Bass Guitar'
    if role == 'bass':
        return 'TripleOscillator/FuzzyAnalogBass'
    if role in ('harmony', 'texture'):
        return 'Organic/pad_ethereal'
    return None  # TripleOscillator's default


def main(piece, name):
    proj = HERE / piece
    final = proj / 'final'
    song = json.loads((proj / 'song.json').read_text())
    clock = song['clock']

    midi_out = AUDIO / 'midi' / piece
    midi_out.mkdir(parents=True, exist_ok=True)
    for f in sorted((final / 'midi').glob('*.mid')):
        shutil.copy2(f, midi_out / f.name)
    shutil.copy2(final / 'composition.mid', midi_out / 'all.mid')

    stems_out = AUDIO / 'stems' / piece
    stems_out.mkdir(parents=True, exist_ok=True)
    for f in sorted((final / 'stems').glob('*.wav')):
        subprocess.run([FFMPEG, '-y', '-loglevel', 'error', '-i', str(f), '-c:a', 'libvorbis', '-q:a', '5',
                        str(stems_out / (f.stem + '.ogg'))], check=True)
    shutil.copy2(final / 'loop.ogg', stems_out / 'loop.ogg')

    meter = clock.get('meter', [4, 4])
    tempo = clock['tempo'][0][1] if isinstance(clock['tempo'], list) else clock['tempo']
    lmms.new_project(tempo=tempo, time_signature=f'{meter[0]}/{meter[1]}', lmms_version='1.2')
    tracks = {t['id']: t for t in song['tracks']}
    for f in sorted(midi_out.glob('*.mid')):
        if f.stem == 'all' or f.stem not in tracks:
            continue
        r = lmms.import_midi(str(f), bar=1, use_tempo=False)
        made = (json.loads(r) if isinstance(r, str) else r)['tracks_created']
        t = tracks[f.stem]
        for k, m in enumerate(made):
            new = f.stem if len(made) == 1 else f'{f.stem} {m["track"].split()[-1]}'
            lmms.update_track(m['track'], name=new)
            preset = stand_in(t) if not t.get('drums') else None
            if preset:
                lmms.set_instrument(new, preset=preset)
    lmms.add_sample_track('render: loop')
    lmms.add_sample_clip('render: loop', str(stems_out / 'loop.ogg'), bar=1)
    lmms.update_track('render: loop', muted=True)
    out = AUDIO / 'lmms' / f'{name}.mmp'
    print(lmms.save_project(str(out)))


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
