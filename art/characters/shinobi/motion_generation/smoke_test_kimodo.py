"""Exercise GPU inference, post-processing and export using empty-text conditioning.

This tests installation only. It does not test text understanding or attack quality.
No Llama weights or bundled sample motion are needed for this diagnostic.
"""

import argparse
import json
import time
from pathlib import Path

import torch

from kimodo import load_model
from kimodo.exports.bvh import save_motion_bvh
from kimodo.exports.motion_io import save_kimodo_npz
from kimodo.skeleton import global_rots_to_local_rots


class EmptyTextEncoder:
    def __call__(self, texts: list[str]):
        if any(text.strip() for text in texts):
            raise ValueError('Diagnostic encoder only supports empty prompts')
        return torch.zeros(len(texts), 1, 4096), [1] * len(texts)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', required=True, type=Path)
    args = parser.parse_args()
    if not torch.cuda.is_available():
        raise RuntimeError('CUDA is unavailable')
    args.output.parent.mkdir(parents=True, exist_ok=True)
    started = time.perf_counter()
    model = load_model('Kimodo-SOMA-RP-v1.2', device='cuda:0', default_family='Kimodo',
                       text_encoder=EmptyTextEncoder())
    torch.manual_seed(29)
    output = model([''], num_frames=30, num_denoising_steps=5, num_samples=1,
                   post_processing=True, return_numpy=True)
    single = {key: value[0] if hasattr(value, 'shape') and len(value.shape) and value.shape[0] == 1
              else value for key, value in output.items()}
    save_kimodo_npz(str(args.output.with_suffix('.npz')), single)
    skeleton = model.output_skeleton.to('cuda:0')
    rotations = torch.from_numpy(single['global_rot_mats']).to('cuda:0')
    local = global_rots_to_local_rots(rotations, skeleton)
    positions = torch.from_numpy(single['posed_joints']).to('cuda:0')
    save_motion_bvh(str(args.output.with_suffix('.bvh')), local,
                    positions[:, skeleton.root_idx, :], skeleton=skeleton,
                    fps=model.fps, standard_tpose=True)
    result = {'purpose': 'empty-text installation diagnostic; not an animation-quality trial',
              'gpu': torch.cuda.get_device_name(), 'torch': torch.__version__,
              'peak_cuda_allocated_mib': torch.cuda.max_memory_allocated() / 1024**2,
              'elapsed_seconds': time.perf_counter() - started, 'postprocess': True}
    args.output.with_suffix('.diagnostic.json').write_text(json.dumps(result, indent=2), encoding='utf-8')
    print(json.dumps(result, indent=2))


if __name__ == '__main__':
    main()
