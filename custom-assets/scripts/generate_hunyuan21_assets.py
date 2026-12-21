#!/usr/bin/env python3
"""Headless batch PBR .glb generator using Tencent Hunyuan3D-2.1 (hy3dshape + hy3dpaint).

Run on a headless Linux CUDA VM (e.g. RTX PRO 6000) from the repo root:
    python custom-assets/scripts/generate_hunyuan21_assets.py --hunyuan-dir ~/Hunyuan3D-2.1
    python custom-assets/scripts/generate_hunyuan21_assets.py --hunyuan-dir ~/Hunyuan3D-2.1 --only SuperCar,MuscleCar
    python custom-assets/scripts/generate_hunyuan21_assets.py --dry-run
"""

from __future__ import annotations

import argparse
import os
import shutil
import sys
import tempfile
import time
from pathlib import Path

os.environ.setdefault("PYOPENGL_PLATFORM", "egl")
os.environ.setdefault("MPLBACKEND", "Agg")
os.environ.setdefault("PYTORCH_CUDA_ALLOC_CONF", "expandable_segments:True")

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
    parser = argparse.ArgumentParser(description="Headless Hunyuan3D-2.1 batch image-to-3D PBR .glb generator.")
    parser.add_argument("--hunyuan-dir", default=os.environ.get("HUNYUAN_DIR", "~/Hunyuan3D-2.1"), help="Path to Hunyuan3D-2.1 checkout.")
    parser.add_argument("--model", default="tencent/Hunyuan3D-2.1", help="HF repo id or local weights dir for hy3dshape.")
    parser.add_argument("--category", choices=("all", "vehicles", "weapons"), default="all", help="Asset group.")
    parser.add_argument("--only", default="", help="Comma-separated asset IDs (e.g. SuperCar,MuscleCar).")
    parser.add_argument("--vehicle-tris", type=int, default=7000, help="Pre-paint target face count for vehicles (<= 20000 for Roblox).")
    parser.add_argument("--weapon-tris", type=int, default=3000, help="Pre-paint target face count for weapons (<= 20000 for Roblox).")
    parser.add_argument("--max-num-view", type=int, default=6, help="Multiview count for Hunyuan3DPaintConfig (6 or 8).")
    parser.add_argument("--paint-res", type=int, default=512, help="Per-view render resolution for Hunyuan3DPaintConfig.")
    parser.add_argument("--steps", type=int, default=30, help="Shape diffusion inference steps.")
    parser.add_argument("--octree-res", type=int, default=380, help="Shape octree resolution.")
    parser.add_argument("--seed", type=int, default=42, help="Base deterministic seed.")
    parser.add_argument("--overwrite", action="store_true", help="Regenerate even if target .glb exists.")
    parser.add_argument("--dry-run", action="store_true", help="Validate concept PNG paths without loading GPU.")
    return parser.parse_args()


def build_jobs(repo_root: Path, args: argparse.Namespace) -> list[dict[str, object]]:
    concepts_dir = repo_root / "custom-assets" / "3d-concepts"
    out_root = repo_root / "custom-assets" / "models-3d"
    only_set = {x.strip() for x in args.only.split(",") if x.strip()}

    entries: list[tuple[str, str, int]] = []
    if args.category in ("all", "vehicles"):
        entries.extend((asset_id, "vehicles", args.vehicle_tris) for asset_id in VEHICLES)
    if args.category in ("all", "weapons"):
        entries.extend((asset_id, "weapons", args.weapon_tris) for asset_id in WEAPONS)

    known_ids = {asset_id for asset_id, _, _ in entries}
    unknown = sorted(only_set - known_ids)
    if unknown:
        raise ValueError(f"Unknown --only asset ID(s) for category={args.category}: {', '.join(unknown)}")

    jobs: list[dict[str, object]] = []
    for idx, (asset_id, folder, tris) in enumerate(entries):
        if only_set and asset_id not in only_set:
            continue
        src = concepts_dir / f"{asset_id}_3d_concept.png"
        dst = out_root / folder / f"{asset_id}.glb"
        if not src.is_file():
            raise FileNotFoundError(f"Missing concept PNG: {src}")
        jobs.append({"id": asset_id, "category": folder, "src": src, "dst": dst, "tris": tris, "seed": args.seed + idx})
    return jobs


def reduce_mesh_faces(mesh, target_tris: int):
    try:
        from hy3dshape.postprocessors import DegenerateFaceRemover, FaceReducer, FloaterRemover

        mesh = FloaterRemover()(mesh)
        mesh = DegenerateFaceRemover()(mesh)
        mesh = FaceReducer()(mesh, max_facenum=target_tris)
        return mesh
    except Exception as exc:  # noqa: BLE001
        print(f"  [WARN] hy3dshape FaceReducer fallback ({exc}); using trimesh simplify.", flush=True)
        if hasattr(mesh, "simplify_quadric_decimation") and len(getattr(mesh, "faces", [])) > target_tris:
            return mesh.simplify_quadric_decimation(face_count=target_tris)
        return mesh


def collect_painted_glb(work_dir: Path, painted_path: Path, final_tmp: Path) -> None:
    if painted_path.suffix.lower() == ".glb" and painted_path.is_file():
        shutil.copy2(painted_path, final_tmp)
        return

    sibling_glb = painted_path.with_suffix(".glb")
    if sibling_glb.is_file():
        shutil.copy2(sibling_glb, final_tmp)
        return

    candidates = sorted(work_dir.glob("*.glb"))
    if candidates:
        shutil.copy2(candidates[0], final_tmp)
        return

    from convert_utils import create_glb_with_pbr_materials

    stem = painted_path.with_suffix("")
    textures = {}
    for key, suffixes in (
        ("albedo", ("_albedo.jpg", "_albedo.png", ".jpg", ".png")),
        ("metallic", ("_metallic.jpg", "_metallic.png")),
        ("roughness", ("_roughness.jpg", "_roughness.png")),
    ):
        for sfx in suffixes:
            p = Path(f"{stem}{sfx}")
            if p.is_file():
                textures[key] = str(p)
                break
    create_glb_with_pbr_materials(str(painted_path), textures, str(final_tmp))


def main() -> int:
    args = parse_args()
    repo_root = Path(__file__).resolve().parents[2]
    jobs = build_jobs(repo_root, args)

    print(f"Planned {len(jobs)} Hunyuan3D-2.1 asset(s) from {repo_root / 'custom-assets' / '3d-concepts'}", flush=True)
    if args.dry_run:
        for job in jobs:
            status = "EXISTS" if Path(job["dst"]).is_file() else "TODO"
            print(f"  [{status}] {job['category']:8s} | {job['id']:15s} | tris={job['tris']} | {Path(job['src']).name}", flush=True)
        return 0

    hunyuan_root = Path(args.hunyuan_dir).expanduser().resolve()
    for sub in (hunyuan_root, hunyuan_root / "hy3dshape", hunyuan_root / "hy3dpaint"):
        if str(sub) not in sys.path:
            sys.path.insert(0, str(sub))

    import torch
    from PIL import Image
    from hy3dshape.pipelines import Hunyuan3DDiTFlowMatchingPipeline
    from hy3dshape.rembg import BackgroundRemover
    from textureGenPipeline import Hunyuan3DPaintConfig, Hunyuan3DPaintPipeline

    if not torch.cuda.is_available():
        print("ERROR: CUDA GPU not detected. Run on your RTX PRO 6000 VM.", file=sys.stderr, flush=True)
        return 1

    print(f"GPU: {torch.cuda.get_device_name(0)} | CUDA: {torch.version.cuda} | Loading Hunyuan3D-2.1...", flush=True)
    rembg = BackgroundRemover()
    shape_pipe = Hunyuan3DDiTFlowMatchingPipeline.from_pretrained(args.model)

    # Hunyuan3DPaintConfig resolves relative paths from hunyuan_root.
    prev_cwd = os.getcwd()
    os.chdir(hunyuan_root)
    try:
        conf = Hunyuan3DPaintConfig(max_num_view=args.max_num_view, resolution=args.paint_res)
        conf.realesrgan_ckpt_path = str(hunyuan_root / "hy3dpaint" / "ckpt" / "RealESRGAN_x4plus.pth")
        conf.multiview_cfg_path = str(hunyuan_root / "hy3dpaint" / "cfgs" / "hunyuan-paint-pbr.yaml")
        conf.custom_pipeline = str(hunyuan_root / "hy3dpaint" / "hunyuanpaintpbr")
        paint_pipe = Hunyuan3DPaintPipeline(conf)

        t_all = time.time()
        failures: list[tuple[str, str]] = []
        for job in jobs:
            asset_id = str(job["id"])
            src, dst = Path(job["src"]), Path(job["dst"])
            tris, seed = int(job["tris"]), int(job["seed"])

            if dst.is_file() and dst.stat().st_size > 0 and not args.overwrite:
                print(f"[SKIP] {asset_id} -> {dst.name} already exists ({dst.stat().st_size / 1e6:.2f} MB)", flush=True)
                continue

            dst.parent.mkdir(parents=True, exist_ok=True)
            t0 = time.time()
            print(f"[GEN ] {asset_id} ({job['category']}, target={tris} tris, views={args.max_num_view})...", flush=True)
            try:
                with tempfile.TemporaryDirectory(prefix=f"hy3d_{asset_id}_") as tmp_dir_str:
                    tmp_dir = Path(tmp_dir_str)
                    img = Image.open(src).convert("RGBA")
                    cutout = rembg(img)
                    cutout_path = tmp_dir / f"{asset_id}_rgba.png"
                    cutout.save(cutout_path)

                    gen = torch.Generator(device="cuda").manual_seed(seed)
                    raw_mesh = shape_pipe(
                        image=cutout,
                        num_inference_steps=args.steps,
                        octree_resolution=args.octree_res,
                        generator=gen,
                    )[0]
                    reduced_mesh = reduce_mesh_faces(raw_mesh, tris)
                    raw_obj = tmp_dir / f"{asset_id}_untextured.obj"
                    reduced_mesh.export(str(raw_obj))

                    painted_obj = tmp_dir / f"{asset_id}_textured.obj"
                    painted_out = Path(
                        paint_pipe(
                            mesh_path=str(raw_obj),
                            image_path=str(cutout_path),
                            output_mesh_path=str(painted_obj),
                        )
                    )

                    tmp_glb = dst.with_suffix(".glb.tmp")
                    collect_painted_glb(tmp_dir, painted_out, tmp_glb)
                    tmp_glb.replace(dst)

                print(
                    f"[DONE] {asset_id} -> {dst} | {dst.stat().st_size / 1e6:.2f} MB | {time.time() - t0:.1f}s",
                    flush=True,
                )
            except Exception as exc:  # noqa: BLE001
                failures.append((asset_id, str(exc)))
                print(f"[FAIL] {asset_id}: {exc}", file=sys.stderr, flush=True)
            finally:
                torch.cuda.empty_cache()
    finally:
        os.chdir(prev_cwd)

    print(f"\nFinished in {time.time() - t_all:.1f}s ({len(jobs) - len(failures)}/{len(jobs)} succeeded).", flush=True)
    if failures:
        for asset_id, err in failures:
            print(f"  - {asset_id}: {err}", file=sys.stderr, flush=True)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
