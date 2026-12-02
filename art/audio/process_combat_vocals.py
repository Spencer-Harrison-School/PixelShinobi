"""Slice recorded combat vocals; originals remain untouched. Requires numpy/scipy/imageio-ffmpeg."""
from pathlib import Path
import argparse
import json
import subprocess
import numpy as np
import imageio_ffmpeg
from scipy.io import wavfile

ROOT = Path(__file__).resolve().parents[2]
RATE = 48000
SOURCES = {'attack': ['attacks/attack_grunts.m4a'],
           'hurt': ['hits/hit_grunt.m4a', 'hits/hit_grunt2.m4a', 'hits/hit_grunt_3.m4a']}


def decode(path):
    result = subprocess.run([imageio_ffmpeg.get_ffmpeg_exe(), '-v', 'error', '-i', str(path),
        '-af', 'highpass=f=75,afftdn=nr=8:nf=-45,lowpass=f=9000',
        '-ar', str(RATE), '-ac', '1', '-f', 'f32le', '-'], capture_output=True, check=True)
    return np.frombuffer(result.stdout, dtype='<f4').astype(np.float64)


def regions(samples):
    hop = RATE // 100
    rms = np.array([np.sqrt(np.mean(samples[i:i+hop]**2)) for i in range(0, len(samples), hop)])
    active = np.flatnonzero(rms > max(0.004, rms.max() * 0.075))
    if not len(active):
        return []
    groups = np.split(active, np.flatnonzero(np.diff(active) > 18) + 1)
    return [(max(0, int(g[0]*hop - .025*RATE)), min(len(samples), int((g[-1]+1)*hop + .08*RATE)))
            for g in groups if len(g) >= 7]


def main():
    p = argparse.ArgumentParser()
    p.add_argument('--sounds', type=Path, default=ROOT / 'sounds')
    p.add_argument('--analyze', action='store_true')
    args = p.parse_args()
    output = ROOT / 'game/audio/combat'
    report = []
    for kind, paths in SOURCES.items():
        count = 0
        for source in paths:
            samples = decode(args.sounds / source)
            cuts = regions(samples)
            print(source, 'duration', round(len(samples)/RATE, 2), 'regions', [(round(a/RATE, 3), round(b/RATE, 3)) for a,b in cuts])
            if args.analyze:
                continue
            output.mkdir(parents=True, exist_ok=True)
            for a, b in cuts:
                clip = samples[a:b].copy()
                clip[:240] *= np.linspace(0, 1, 240)
                clip[-960:] *= np.linspace(1, 0, 960)
                rms = np.sqrt(np.mean(clip**2))
                gain = min(10**(-20/20) / max(rms, 1e-9), 10**(-3/20) / max(abs(clip)))
                clip *= gain
                assert np.isfinite(clip).all() and max(abs(clip)) < 1
                count += 1
                name = f'{kind}_{count:02d}.wav'
                wavfile.write(output / name, RATE, np.rint(clip*32767).astype('<i2'))
                report.append({'file': name, 'source': source, 'start': round(a/RATE, 4), 'end': round(b/RATE, 4),
                    'duration': round(len(clip)/RATE, 4), 'peak_dbfs': round(20*np.log10(max(abs(clip))), 2),
                    'rms_dbfs': round(20*np.log10(np.sqrt(np.mean(clip**2))), 2)})
    if not args.analyze:
        (ROOT / 'art/audio/combat_vocals.json').write_text(json.dumps(report, indent=2)+'\n')

if __name__ == '__main__':
    main()
