"""Validate a single Kimodo export without claiming animation quality acceptance."""

import argparse
import json
from pathlib import Path

import numpy as np


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('motion', type=Path)
    parser.add_argument('--expected-frames', type=int)
    args = parser.parse_args()
    with np.load(args.motion, allow_pickle=False) as motion:
        arrays = {key: motion[key] for key in motion.files}
    for key, value in arrays.items():
        if np.issubdtype(value.dtype, np.number) and not np.isfinite(value).all():
            raise ValueError(f'{key} contains non-finite values')
    positions = arrays['posed_joints']
    if positions.ndim != 3 or positions.shape[1:] != (77, 3):
        raise ValueError(f'Expected single SOMA77 clip, got {positions.shape}')
    if args.expected_frames is not None and len(positions) != args.expected_frames:
        raise ValueError(f'Expected {args.expected_frames} frames, got {len(positions)}')
    rotations = arrays['local_rot_mats']
    if rotations.shape != (len(positions), 77, 3, 3):
        raise ValueError(f'Invalid local rotation shape: {rotations.shape}')
    if not np.allclose(rotations @ rotations.swapaxes(-1, -2), np.eye(3), atol=1e-4):
        raise ValueError('Rotation matrices are not orthogonal')
    if not np.allclose(np.linalg.det(rotations), 1, atol=1e-4):
        raise ValueError('Rotation matrices include reflections or scaling')
    bvh = args.motion.with_suffix('.bvh')
    lines = bvh.read_text(encoding='utf-8').splitlines()
    frame_line = next(line for line in lines if line.startswith('Frames:'))
    if int(frame_line.split(':')[1]) != len(positions):
        raise ValueError('BVH and NPZ frame counts disagree')
    time_index = next(i for i, line in enumerate(lines) if line.startswith('Frame Time:'))
    if not np.isclose(float(lines[time_index].split(':')[1]), 1 / 30, atol=1e-6):
        raise ValueError('BVH is not sampled at 30 Hz')
    samples = np.loadtxt(lines[time_index + 1:], ndmin=2)
    if len(samples) != len(positions) or not np.isfinite(samples).all():
        raise ValueError('BVH samples are missing or non-finite')
    print(json.dumps({'frames': len(positions), 'joints': 77, 'finite': True,
                      'bvh': str(bvh), 'arrays': {k: list(v.shape) for k, v in arrays.items()}}, indent=2))


if __name__ == '__main__':
    main()
