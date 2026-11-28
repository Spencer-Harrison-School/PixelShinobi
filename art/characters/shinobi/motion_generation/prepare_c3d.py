"""Inventory local C3D captures or prepare marker references and Kimodo root paths.

Marker positions are not joint rotations. This intentionally exports root2d constraints
only; full-body pose constraints require a separate calibrated skeleton-fitting step.
"""

import argparse
import json
from pathlib import Path

import ezc3d
import numpy as np


def read_capture(path: Path) -> dict:
    capture = ezc3d.c3d(str(path))
    parameters = capture['parameters']['POINT']
    units = parameters['UNITS']['value'][0].strip().lower()
    scales = {'mm': 0.001, 'cm': 0.01, 'm': 1.0}
    if units not in scales:
        raise ValueError(f'Unsupported point units: {units}')
    labels = [label.strip() for label in parameters['LABELS']['value']]
    # Source is Z-up. This proper rotation preserves handedness and makes Y up.
    points = capture['data']['points'][:3].transpose(2, 1, 0) * scales[units]
    points = points[..., [0, 2, 1]] * np.array([1.0, 1.0, -1.0])
    residuals = capture['data']['meta_points']['residuals'][0].T
    valid = (residuals >= 0) & np.isfinite(points).all(axis=-1)
    header = capture['header']['points']
    return {'path': str(path.resolve()), 'fps': float(header['frame_rate']),
            'source_first_frame': int(header['first_frame']), 'labels': labels,
            'points': points, 'valid': valid}


def summary(capture: dict) -> dict:
    return {key: capture[key] for key in ('path', 'fps', 'source_first_frame', 'labels')} | {
        'frames': len(capture['points']), 'markers': len(capture['labels']),
        'duration_seconds': len(capture['points']) / capture['fps'],
        'missing_marker_fraction': float(1 - capture['valid'].mean())}


def prepare(capture: dict, output: Path, duration: float | None) -> None:
    labels = capture['labels']
    # Motion clips have a single subject; calibration files may contain two label sets.
    suffixes = [label.split(':')[-1] for label in labels]
    required = ['LFWT', 'RFWT', 'LBWT', 'RBWT']
    if any(suffixes.count(label) != 1 for label in required):
        raise ValueError('Expected one subject with four unique waist markers; choose a motion clip')
    indices = [suffixes.index(label) for label in required]
    if not capture['valid'][:, indices].all():
        raise ValueError('Waist marker gaps need explicit repair before exporting root constraints')
    waist = capture['points'][:, indices]
    root = waist.mean(axis=1)
    forward = waist[:, :2].mean(axis=1) - waist[:, 2:].mean(axis=1)
    heading = np.unwrap(np.arctan2(forward[:, 0], forward[:, 2]))
    initial_heading = heading[0]
    cosine, sine = np.cos(initial_heading), np.sin(initial_heading)
    canonical = np.array([[cosine, 0, -sine], [0, 1, 0], [sine, 0, cosine]])
    origin = root[0] * np.array([1, 0, 1])
    points = (capture['points'] - origin) @ canonical.T
    root = (root - origin) @ canonical.T
    duration = duration if duration is not None else len(points) / capture['fps']
    if not 0 < duration <= 10:
        raise ValueError('Kimodo trial duration must be in (0, 10] seconds')
    count = int(duration * 30)
    if count < 2:
        raise ValueError('At least two output frames are needed')
    # Explicitly retime the root trajectory; do not pretend this retimes body mechanics.
    source_t = np.arange(len(root)) / capture['fps']
    query_t = np.linspace(source_t[0], source_t[-1], count)
    path = np.column_stack([np.interp(query_t, source_t, root[:, axis]) for axis in (0, 2)])
    angles = np.interp(query_t, source_t, heading - initial_heading)
    headings = np.column_stack([np.cos(angles), np.sin(angles)])
    constraints = [{'type': 'root2d', 'frame_indices': list(range(count)),
                    'smooth_root_2d': path.tolist(), 'global_root_heading': headings.tolist()}]
    output.mkdir(parents=True, exist_ok=True)
    np.savez(output / 'markers.npz', points=points, valid=capture['valid'],
             labels=np.asarray(labels), fps=capture['fps'])
    (output / 'constraints.json').write_text(json.dumps(constraints, indent=2), encoding='utf-8')
    report = summary(capture) | {'output_frames': count, 'output_fps': 30,
        'output_duration_seconds': count / 30, 'constraint_type': 'root2d only',
        'limitations': 'Waist heading/position approximation. Body pose and limb rotations are not fitted.',
        'coordinate_conversion': 'source XYZ -> Y-up (X,Z,-Y); first waist XZ at origin; initial heading +Z'}
    (output / 'source.json').write_text(json.dumps(report, indent=2), encoding='utf-8')
    print(json.dumps(report, indent=2))


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--duration', type=float)
    args = parser.parse_args()
    if args.source.is_dir():
        reports, errors = [], []
        for path in sorted(args.source.rglob('*.c3d')):
            try:
                reports.append(summary(read_capture(path)))
            except Exception as exc:
                errors.append({'path': str(path), 'error': str(exc)})
        if not reports and not errors:
            raise ValueError('No C3D files found')
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(json.dumps({'captures': reports, 'errors': errors}, indent=2), encoding='utf-8')
        print(f'Inventoried {len(reports)} captures; {len(errors)} errors. {args.output}')
        if errors:
            raise RuntimeError('Some captures could not be read; see inventory errors')
    else:
        prepare(read_capture(args.source), args.output, args.duration)


if __name__ == '__main__':
    main()
