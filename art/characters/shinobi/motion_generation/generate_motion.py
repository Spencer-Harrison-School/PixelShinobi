"""Kimodo generation with explicit, verified LLM2Vec adapter loading on Windows."""

import argparse
import json
import time
from pathlib import Path

import torch
from peft import PeftModel
from safetensors.torch import load_file
from huggingface_hub import hf_hub_download
from transformers import AutoTokenizer

from kimodo import load_model
from kimodo.constraints import load_constraints_lst
from kimodo.exports.bvh import save_motion_bvh
from kimodo.exports.motion_io import save_kimodo_npz
from kimodo.model.llm2vec.llm2vec import LLM2Vec
from kimodo.model.llm2vec.llm2vec_wrapper import LLM2VecEncoder
from kimodo.model.llm2vec.models.bidirectional_llama import LlamaBiModel
from kimodo.skeleton import global_rots_to_local_rots


class ExplicitTextEncoder(LLM2VecEncoder):
    """Load the base model then the MNTP and supervised adapters in that order.

    Transformers 5.1's automatic adapter loading on the custom LlamaBiModel
    produced missing LoRA keys. Explicit PEFT loading avoids that route.
    """

    def __init__(self) -> None:
        base_id = 'meta-llama/Meta-Llama-3-8B-Instruct'
        mntp_id = 'McGill-NLP/LLM2Vec-Meta-Llama-3-8B-Instruct-mntp'
        supervised_id = 'McGill-NLP/LLM2Vec-Meta-Llama-3-8B-Instruct-mntp-supervised'
        tokenizer = AutoTokenizer.from_pretrained(mntp_id)
        tokenizer.pad_token = tokenizer.eos_token
        tokenizer.padding_side = 'left'
        base = LlamaBiModel.from_pretrained(base_id, dtype=torch.bfloat16)
        for adapter_id in (mntp_id, supervised_id):
            adapted = PeftModel.from_pretrained(base, adapter_id)
            # Check every adapter tensor against the downloaded checkpoint. Missing
            # adapters can still produce plausible finite output, so fail explicitly.
            checkpoint = load_file(hf_hub_download(adapter_id, 'adapter_model.safetensors'))
            state = adapted.state_dict()
            for name, value in checkpoint.items():
                parameter = name.replace('.lora_A.weight', '.lora_A.default.weight').replace(
                    '.lora_B.weight', '.lora_B.default.weight')
                if parameter not in state:
                    raise RuntimeError(f'Adapter key was not loaded: {parameter}')
                actual = state[parameter].detach().cpu()
                if not torch.equal(actual, value.to(dtype=actual.dtype)):
                    raise RuntimeError(f'Adapter tensor differs from checkpoint: {parameter}')
            print(f'Verified {len(checkpoint)} adapter tensors: {adapter_id}', flush=True)
            base = adapted.merge_and_unload()
        self.model = LLM2Vec(base, tokenizer).to('cpu').eval()
        self._device = 'cpu'
        self.llm_dim = 4096
        for parameter in self.model.parameters():
            parameter.requires_grad = False


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('prompt')
    parser.add_argument('--model', default='Kimodo-SOMA-RP-v1.2')
    parser.add_argument('--duration', type=float, required=True)
    parser.add_argument('--seed', type=int, default=29)
    parser.add_argument('--diffusion_steps', type=int, default=100)
    parser.add_argument('--constraints', type=Path)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    if not torch.cuda.is_available():
        raise RuntimeError('CUDA is unavailable')
    started = time.perf_counter()
    encoder = ExplicitTextEncoder()
    model = load_model(args.model, default_family='Kimodo', device='cuda:0', text_encoder=encoder)
    constraints = load_constraints_lst(str(args.constraints), model.skeleton) if args.constraints else []
    torch.manual_seed(args.seed)
    output = model([args.prompt], num_frames=int(args.duration * model.fps),
                   num_denoising_steps=args.diffusion_steps, num_samples=1,
                   constraint_lst=constraints, post_processing=True, return_numpy=True)
    single = {key: value[0] if hasattr(value, 'shape') and len(value.shape) and value.shape[0] == 1
              else value for key, value in output.items()}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    save_kimodo_npz(str(args.output) + '.npz', single)
    skeleton = model.output_skeleton.to('cuda:0')
    rotations = torch.from_numpy(single['global_rot_mats']).to('cuda:0')
    positions = torch.from_numpy(single['posed_joints']).to('cuda:0')
    save_motion_bvh(str(args.output) + '.bvh',
                    global_rots_to_local_rots(rotations, skeleton),
                    positions[:, skeleton.root_idx], skeleton=skeleton,
                    fps=model.fps, standard_tpose=True)
    stats = {'adapter_tensors_verified': True, 'gpu': torch.cuda.get_device_name(),
             'elapsed_seconds': time.perf_counter() - started,
             'peak_cuda_allocated_mib': torch.cuda.max_memory_allocated() / 1024**2}
    Path(str(args.output) + '.generation.json').write_text(json.dumps(stats, indent=2), encoding='utf-8')
    print(json.dumps(stats, indent=2))


if __name__ == '__main__':
    main()
