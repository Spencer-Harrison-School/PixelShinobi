"""Export generated SOMA joint trajectories for the Godot motion review window."""

import argparse
import json
from pathlib import Path

import numpy as np

from kimodo.skeleton import SOMASkeleton77


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('motions', type=Path, nargs='+')
    args = parser.parse_args()
    skeleton = SOMASkeleton77()
    names = ['Hips', 'Spine2', 'Chest', 'Neck1', 'Head',
             'LeftArm', 'LeftForeArm', 'LeftHand', 'RightArm', 'RightForeArm', 'RightHand',
             'LeftLeg', 'LeftShin', 'LeftFoot', 'LeftToeBase',
             'RightLeg', 'RightShin', 'RightFoot', 'RightToeBase']
    pairs = [('Hips', 'Spine2'), ('Spine2', 'Chest'), ('Chest', 'Neck1'), ('Neck1', 'Head'),
             ('Neck1', 'LeftArm'), ('LeftArm', 'LeftForeArm'), ('LeftForeArm', 'LeftHand'),
             ('Neck1', 'RightArm'), ('RightArm', 'RightForeArm'), ('RightForeArm', 'RightHand'),
             ('Hips', 'LeftLeg'), ('LeftLeg', 'LeftShin'), ('LeftShin', 'LeftFoot'), ('LeftFoot', 'LeftToeBase'),
             ('Hips', 'RightLeg'), ('RightLeg', 'RightShin'), ('RightShin', 'RightFoot'), ('RightFoot', 'RightToeBase')]
    indices = [skeleton.bone_index[name] for name in names]
    clips = []
    for path in args.motions:
        with np.load(path, allow_pickle=False) as motion:
            positions = motion['posed_joints'][:, indices]
        if not np.isfinite(positions).all():
            raise ValueError(f'Non-finite joint coordinates: {path}')
        label = 'Front kick' if 'front-kick' in str(path) else 'Side step'
        clips.append({'name': label, 'fps': 30, 'positions': positions.round(6).tolist(),
                      'source': str(path.resolve())})
    output = {'format': 1, 'joint_names': names,
              'links': [[names.index(a), names.index(b)] for a, b in pairs], 'clips': clips}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(output, separators=(',', ':')), encoding='utf-8')
    print(f'Exported {len(clips)} clips to {args.output}')


if __name__ == '__main__':
    main()
