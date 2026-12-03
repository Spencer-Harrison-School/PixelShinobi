"""T-116: single-image TripoSG inference with a documented Windows fallback.

Run using the isolated TripoSG venv. Does not change upstream source files.
"""
from __future__ import annotations

import argparse
import functools
import hashlib
import json
import subprocess
import sys
import time
import types
from pathlib import Path

import numpy as np
import torch
import trimesh
from huggingface_hub import snapshot_download
from skimage import measure
from scipy import ndimage


def install_extractor_fallback() -> str:
    """Retain TripoSG's SDF decoder; replace only native CUDA isosurface extraction."""
    try:
        import diso  # noqa: F401
        return "diso.DiffDMC"
    except ImportError:
        class MarchingCubes(torch.nn.Module):
            def __init__(self, dtype: torch.dtype = torch.float32):
                super().__init__()

            def forward(self, sdf, deform=None, return_quads=False, normalize=False):
                if deform is not None or return_quads or normalize:
                    raise ValueError("Fallback supports only TripoSG's undeformed triangle output")
                volume = sdf.detach().float().cpu().numpy()
                valid_cells = ndimage.binary_erosion(np.isfinite(volume), structure=np.ones((3, 3, 3)))
                volume = np.nan_to_num(volume, nan=1.0)
                vertices, faces, _, _ = measure.marching_cubes(volume, level=0, mask=valid_cells)
                return (torch.from_numpy(vertices.copy()).to(sdf.device),
                        torch.from_numpy(faces.copy()).to(sdf.device))

        module = types.ModuleType("diso")
        module.DiffDMC = MarchingCubes
        sys.modules["diso"] = module
        return "skimage.measure.marching_cubes (CPU isosurface extraction)"


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--repo", type=Path, default=Path("C:/Users/Spenc/Tools/TripoSG"))
    parser.add_argument("--image", type=Path, default=Path(__file__).with_name("reference_apose.png"))
    parser.add_argument("--output", type=Path, default=Path(__file__).parent / "output")
    parser.add_argument("--seed", type=int, default=42)
    parser.add_argument("--steps", type=int, default=50)
    parser.add_argument("--depth", type=int, default=9)
    parser.add_argument("--decode-chunk", type=int, default=4096)
    parser.add_argument("--latents", type=Path, help="Decode previously generated latents without repeating denoising")
    parser.add_argument("--model-revision", required=True, help="Pinned Hugging Face model commit")
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    torch.set_num_threads(8)
    extractor = install_extractor_fallback()
    sys.path.insert(0, str(args.repo))
    sys.path.insert(0, str(args.repo / "scripts"))
    from triposg.pipelines.pipeline_triposg import TripoSGPipeline
    from image_process import prepare_image

    print("Extractor:", extractor, flush=True)
    weights = snapshot_download("VAST-AI/TripoSG", revision=args.model_revision,
                                local_dir=args.repo / "pretrained_weights/TripoSG")
    image = prepare_image(str(args.image), bg_color=np.ones(3), rmbg_net=None)
    image.save(args.output / "conditioned_input.png")
    print("Loading fp16 pipeline with CPU offload", flush=True)
    pipe = TripoSGPipeline.from_pretrained(weights, torch_dtype=torch.float16)
    pipe.model_cpu_offload_seq = "image_encoder_dinov2->transformer->vae"
    pipe.enable_model_cpu_offload()
    pipe.vae._decode = functools.partial(pipe.vae._decode, num_chunks=args.decode_chunk)

    def save_final_latent(pipeline, step, timestep, values):
        if step == args.steps - 1:
            torch.save(values["latents"].detach().cpu(), args.output / "latents.pt")
            print("Denoising complete; latent saved", flush=True)
        return values

    started = time.monotonic()
    if args.latents:
        from triposg.inference_utils import flash_extract_geometry
        pipe.remove_all_hooks()
        pipe.vae.to("cuda")
        pipe.vae.set_flash_decoder()
        with torch.no_grad():
            latent = torch.load(args.latents, map_location="cuda", weights_only=True)
            vertices, faces = flash_extract_geometry(latent, pipe.vae,
                bounds=(-1.005, -1.005, -1.005, 1.005, 1.005, 1.005),
                octree_depth=args.depth)[0]
        result = types.SimpleNamespace(meshes=[trimesh.Trimesh(vertices, faces)])
    else:
        result = pipe(image=image, generator=torch.Generator(device="cuda").manual_seed(args.seed),
                      num_inference_steps=args.steps, guidance_scale=7.0,
                      flash_octree_depth=args.depth, callback_on_step_end=save_final_latent)
    mesh = result.meshes[0]
    mesh.fix_normals()
    mesh.export(args.output / "ronin_triposg_source.glb", include_normals=True)
    mesh.export(args.output / "ronin_triposg_source.ply")

    import pymeshlab
    ms = pymeshlab.MeshSet()
    ms.add_mesh(pymeshlab.Mesh(vertex_matrix=mesh.vertices, face_matrix=mesh.faces))
    ms.meshing_decimation_quadric_edge_collapse(targetfacenum=20000, preservenormal=True)
    reduced = ms.current_mesh()
    simplified = trimesh.Trimesh(reduced.vertex_matrix(), reduced.face_matrix())
    simplified.fix_normals()
    simplified.export(args.output / "ronin_triposg_20k.glb", include_normals=True)
    metadata = {
        "repo_commit": subprocess.check_output(["git", "-C", str(args.repo), "rev-parse", "HEAD"], text=True).strip(),
        "image_sha256": hashlib.sha256(args.image.read_bytes()).hexdigest(),
        "seed": args.seed, "steps": args.steps, "guidance_scale": 7.0,
        "model_revision": args.model_revision,
        "decoded_from_latents": str(args.latents) if args.latents else None,
        "octree_depth": args.depth, "decode_chunk": args.decode_chunk,
        "extractor": extractor, "dtype": "float16", "cpu_offload": not bool(args.latents),
        "timing_scope": "decode_export_simplify" if args.latents else "denoise_decode_export_simplify",
        "gpu": torch.cuda.get_device_name(), "seconds": time.monotonic() - started,
        "source_vertices": len(mesh.vertices), "source_faces": len(mesh.faces),
        "simplified_faces": len(simplified.faces), "watertight": mesh.is_watertight,
        "bounds": mesh.bounds.tolist(), "rigged": False, "textured": False,
        "peak_gpu_allocated_gib": torch.cuda.max_memory_allocated() / 2**30,
    }
    (args.output / "generation.json").write_text(json.dumps(metadata, indent=2))
    print(json.dumps(metadata, indent=2), flush=True)


if __name__ == "__main__":
    main()
