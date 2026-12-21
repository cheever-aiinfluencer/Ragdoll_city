#!/usr/bin/env python3
"""Batch-generate Roblox-ready PBR .glb assets from concept PNGs using Microsoft TRELLIS.2.

Run on a CUDA Linux VM (e.g. RTX PRO 6000) from the repo root:
    python custom-assets/scripts/generate_trellis2_assets.py
    python custom-assets/scripts/generate_trellis2_assets.py --category vehicles --pipeline-type 1536_cascade
    python custom-assets/scripts/generate_trellis2_assets.py --only SuperCar,MuscleCar
    python custom-assets/scripts/generate_trellis2_assets.py --dry-run
"""

from __future__ import annotations

import argparse
import inspect
import os
import sys
import time
from pathlib import Path

os.environ.setdefault("OPENCV_IO_ENABLE_OPENEXR", "1")
os.environ.setdefault("PYTORCH_CUDA_ALLOC_CONF", "expandable_segments:True")
os.environ.setdefault("PYOPENGL_PLATFORM", "egl")
os.environ.setdefault("MPLBACKEND", "Agg")
os.environ.setdefault("TORCH_CUDA_ARCH_LIST", "12.0")

VEHICLES = [
    "ArmoredSUV",
    "CitySedan",
    "Lowrider",
    "MuscleCar",
    "PoliceCruiser",
    "SuperCar",
    "SwatVan",
]

WEAPONS = [
    "AssaultRifle",
    "Balloon",
    "BaseballBat",
    "FlameThrower",
    "FreezeRay",
    "GravityGun",
    "MiniRocket",
    "OilSlickCan",
    "Pistol9mm",
    "RocketLauncher",
    "SMG",
    "Shotgun",
    "SniperRifle",
    "SpringPunch",
    "SteelCrowbar",
    "TetherRope",
]


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Batch image-to-3D GLB generator via TRELLIS.2.")
    parser.add_argument("--model", default="microsoft/TRELLIS.2-4B", help="Hugging Face model id or local path.")
    parser.add_argument(
        "--category",
        choices=("all", "vehicles", "weapons"),
        default="all",
        help="Asset group to generate.",
    )
    parser.add_argument("--only", default="", help="Comma-separated asset IDs (e.g. SuperCar,MuscleCar).")
    parser.add_argument(
        "--pipeline-type",
        default="1024_cascade",
        choices=("512", "1024", "1024_cascade", "1536_cascade"),
        help="TRELLIS.2 resolution cascade.",
    )
    parser.add_argument("--vehicle-tris", type=int, default=7000, help="Target triangles per vehicle (<= 20000 for Roblox).")
    parser.add_argument("--weapon-tris", type=int, default=3000, help="Target triangles per weapon (<= 20000 for Roblox).")
    parser.add_argument("--texture-size", type=int, default=1024, help="Baked PBR texture size (Roblox caps at 1024).")
    parser.add_argument("--seed", type=int, default=42, help="Base deterministic RNG seed.")
    parser.add_argument("--no-remesh", action="store_true", help="Disable o_voxel remeshing pass.")
    parser.add_argument("--webp", action="store_true", help="Embed WebP instead of PNG (Roblox Import 3D prefers PNG).")
    parser.add_argument("--attn-backend", default="", help="Optional ATTN_BACKEND override (e.g. sdpa, flash_attn, xformers).")
    parser.add_argument("--trellis-dir", default="", help="Optional path to cloned microsoft/TRELLIS.2 repo to add to sys.path.")
    parser.add_argument("--overwrite", action="store_true", help="Regenerate even if target .glb already exists.")
    parser.add_argument("--dry-run", action="store_true", help="Validate paths and print planned jobs without loading GPU.")
    return parser.parse_args()


def build_jobs(repo_root: Path, args: argparse.Namespace) -> list[dict[str, object]]:
    concepts_dir = repo_root / "custom-assets" / "3d-concepts"
    out_root = repo_root / "custom-assets" / "models-3d"
    only_set = {item.strip() for item in args.only.split(",") if item.strip()}

    entries: list[tuple[str, str, int]] = []
    if args.category in ("all", "vehicles"):
        entries.extend((asset_id, "vehicles", args.vehicle_tris) for asset_id in VEHICLES)
    if args.category in ("all", "weapons"):
        entries.extend((asset_id, "weapons", args.weapon_tris) for asset_id in WEAPONS)

    jobs: list[dict[str, object]] = []
    known_ids = {asset_id for asset_id, _, _ in entries}
    unknown = sorted(only_set - known_ids)
    if unknown:
        raise ValueError(f"Unknown --only asset ID(s) for category={args.category}: {', '.join(unknown)}")

    for idx, (asset_id, folder, tris) in enumerate(entries):
        if only_set and asset_id not in only_set:
            continue
        src = concepts_dir / f"{asset_id}_3d_concept.png"
        dst = out_root / folder / f"{asset_id}.glb"
        if not src.is_file():
            raise FileNotFoundError(f"Missing concept PNG: {src}")
        jobs.append({"id": asset_id, "category": folder, "src": src, "dst": dst, "tris": tris, "seed": args.seed + idx})
    return jobs


def export_mesh_to_glb(o_voxel_mod, pipeline, mesh, tris: int, args: argparse.Namespace):
    if hasattr(mesh, "simplify"):
        mesh.simplify(16777216)

    to_glb = o_voxel_mod.postprocess.to_glb
    params = inspect.signature(to_glb).parameters
    attr_layout = getattr(mesh, "layout", None) or getattr(pipeline, "pbr_attr_layout", None)

    kwargs = {
        "vertices": mesh.vertices,
        "faces": mesh.faces,
        "attr_volume": mesh.attrs,
        "coords": mesh.coords,
        "attr_layout": attr_layout,
        "aabb": [[-0.5, -0.5, -0.5], [0.5, 0.5, 0.5]],
        "decimation_target": tris,
        "texture_size": args.texture_size,
        "remesh": not args.no_remesh,
        "remesh_band": 1,
        "remesh_project": 0,
        "verbose": False,
    }
    if "voxel_size" in params and hasattr(mesh, "voxel_size"):
        kwargs["voxel_size"] = mesh.voxel_size
    elif "grid_size" in params and hasattr(mesh, "grid_size"):
        kwargs["grid_size"] = mesh.grid_size

    filtered = {k: v for k, v in kwargs.items() if k in params and v is not None}
    return to_glb(**filtered)


def run_job(pipeline, o_voxel_mod, torch_mod, Image_cls, job: dict[str, object], args: argparse.Namespace) -> None:
    asset_id = str(job["id"])
    src = Path(job["src"])
    dst = Path(job["dst"])
    tris = int(job["tris"])
    seed = int(job["seed"])

    if dst.is_file() and dst.stat().st_size > 0 and not args.overwrite:
        print(f"[SKIP] {asset_id} -> {dst.name} already exists ({dst.stat().st_size / 1e6:.2f} MB)")
        return

    dst.parent.mkdir(parents=True, exist_ok=True)
    tmp_dst = dst.with_suffix(".glb.tmp")
    t0 = time.time()
    print(f"[GEN ] {asset_id} ({job['category']}, target={tris} tris, tex={args.texture_size}, {args.pipeline_type})...")

    image = Image_cls.open(src)
    run_sig = inspect.signature(pipeline.run).parameters
    run_kwargs = {}
    if "seed" in run_sig:
        run_kwargs["seed"] = seed
    if "pipeline_type" in run_sig:
        run_kwargs["pipeline_type"] = args.pipeline_type

    mesh = pipeline.run(image, **run_kwargs)[0]
    glb = export_mesh_to_glb(o_voxel_mod, pipeline, mesh, tris, args)

    export_sig = inspect.signature(glb.export).parameters
    export_kwargs = {"extension_webp": args.webp} if "extension_webp" in export_sig else {}
    glb.export(str(tmp_dst), file_type="glb", **export_kwargs)
    tmp_dst.replace(dst)

    face_count = len(getattr(glb, "faces", []))
    elapsed = time.time() - t0
    size_mb = dst.stat().st_size / 1e6
    print(f"[DONE] {asset_id} -> {dst} | {size_mb:.2f} MB | faces={face_count or 'n/a'} | {elapsed:.1f}s")

    del glb, mesh, image
    if torch_mod.cuda.is_available():
        torch_mod.cuda.empty_cache()


def main() -> int:
    args = parse_args()
    if args.attn_backend:
        os.environ["ATTN_BACKEND"] = args.attn_backend
    if args.trellis_dir:
        trellis_path = str(Path(args.trellis_dir).expanduser().resolve())
        if trellis_path not in sys.path:
            sys.path.insert(0, trellis_path)

    repo_root = Path(__file__).resolve().parents[2]
    jobs = build_jobs(repo_root, args)

    print(f"Planned {len(jobs)} TRELLIS.2 asset(s) from {repo_root / 'custom-assets' / '3d-concepts'}", flush=True)
    if args.dry_run:
        for job in jobs:
            status = "EXISTS" if Path(job["dst"]).is_file() else "TODO"
            print(f"  [{status}] {job['category']:8s} | {job['id']:15s} | tris={job['tris']} | {Path(job['src']).name}", flush=True)
        return 0

    import torch
    from PIL import Image
    import o_voxel
    from trellis2.pipelines import Trellis2ImageTo3DPipeline

    if not torch.cuda.is_available():
        print("ERROR: CUDA GPU not detected. Run this script on your NVIDIA GPU VM.", file=sys.stderr, flush=True)
        return 1

    print(
        f"GPU: {torch.cuda.get_device_name(0)} | CUDA: {torch.version.cuda} | "
        f"ATTN_BACKEND={os.environ.get('ATTN_BACKEND', 'default')} | Loading {args.model}...",
        flush=True,
    )
    pipeline = Trellis2ImageTo3DPipeline.from_pretrained(args.model)
    pipeline.cuda()

    t_start = time.time()
    failures: list[tuple[str, str]] = []
    for job in jobs:
        try:
            run_job(pipeline, o_voxel, torch, Image, job, args)
        except Exception as exc:  # noqa: BLE001
            failures.append((str(job["id"]), str(exc)))
            print(f"[FAIL] {job['id']}: {exc}", file=sys.stderr)
            torch.cuda.empty_cache()

    print(f"\nFinished in {time.time() - t_start:.1f}s ({len(jobs) - len(failures)}/{len(jobs)} succeeded).")
    if failures:
        print("Failures:", file=sys.stderr)
        for asset_id, err in failures:
            print(f"  - {asset_id}: {err}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
