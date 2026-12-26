"""Generate CNC-sharp analytical SDF brushed-steel + truck-bed tread Weapon Wheel PNGs (1024px / 512px)."""
import math
from pathlib import Path
import numpy as np
from PIL import Image

OUT_DIR = Path(r"C:\projects\ragdoll-project\custom-assets\ui-frames")
OUT_DIR.mkdir(parents=True, exist_ok=True)
TREAD_PATH = OUT_DIR / "DiamondTreadTile.png"
PREVIEW_PATH = Path(
    r"C:\Users\admin\.gemini\antigravity\brain\eda5623e-da39-4001-8b13-66229fcea665\weapon_wheel_preview.png"
)


def aa_mask(sdf: np.ndarray, width: float = 1.15) -> np.ndarray:
    """Analytical smoothstep anti-aliased inside mask (1 where sdf < 0, 0 where sdf > 0)."""
    t = np.clip(0.5 - sdf / width, 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def aa_band(sdf: np.ndarray, lo: float, hi: float, width: float = 1.15) -> np.ndarray:
    """Anti-aliased ring/band mask for sdf in [lo, hi]."""
    return aa_mask(sdf - hi, width) * (1.0 - aa_mask(sdf - lo, width))


def blend_over(dst: np.ndarray, rgb: np.ndarray | tuple[float, float, float], alpha: np.ndarray):
    """Porter-Duff source-over composite on float32 RGBA array in [0, 1]."""
    a = np.clip(alpha, 0.0, 1.0)[..., None]
    if isinstance(rgb, tuple):
        src_rgb = np.array(rgb, dtype=np.float32).reshape(1, 1, 3) / 255.0
    else:
        src_rgb = rgb
    dst_a = dst[..., 3:4]
    out_a = a + dst_a * (1.0 - a)
    safe_a = np.where(out_a > 1e-6, out_a, 1.0)
    out_rgb = (src_rgb * a + dst[..., :3] * dst_a * (1.0 - a)) / safe_a
    dst[..., :3] = np.where(out_a > 1e-6, out_rgb, 0.0)
    dst[..., 3:4] = out_a


def load_tiled_tread(w: int, h: int, tile_px: int) -> np.ndarray:
    """Load DiamondTreadTile.png tiled seamlessly as float32 RGBA in [0, 1]."""
    if not TREAD_PATH.exists():
        return np.zeros((h, w, 4), dtype=np.float32)
    tile = Image.open(TREAD_PATH).convert("RGBA").resize((tile_px, tile_px), Image.Resampling.LANCZOS)
    t_arr = np.asarray(tile, dtype=np.float32) / 255.0
    reps_y = (h + tile_px - 1) // tile_px
    reps_x = (w + tile_px - 1) // tile_px
    tiled = np.tile(t_arr, (reps_y, reps_x, 1))
    return tiled[:h, :w, :]


def wedge_sdf(size: int) -> tuple[np.ndarray, np.ndarray, np.ndarray, np.ndarray]:
    """Exact analytical SDF for a 60-deg annular wedge at 12 o'clock with constant-width parallel gaps & filleted corners."""
    coords = (np.arange(size, dtype=np.float32) + 0.5) - (size * 0.5)
    xx, yy = np.meshgrid(coords, coords)
    px = np.abs(xx)
    py = -yy  # +Y points up (12 o'clock)
    r = np.hypot(px, py)

    r_out = size * 0.474
    r_in = size * 0.256
    gap_half = size * 0.0085  # crisp uniform parallel gap between adjacent slices
    cr = size * 0.014  # sharp CNC corner fillet

    # Perpendicular signed distance to the 30-deg sector boundary ray (positive outside)
    cos30 = math.cos(math.radians(30.0))
    sin30 = math.sin(math.radians(30.0))
    d_side = px * cos30 - py * sin30 + gap_half
    d_out = r - r_out
    d_in = r_in - r

    a = d_out + cr
    b = d_in + cr
    c = d_side + cr
    d_rad = np.maximum(a, b)
    sdf = np.hypot(np.maximum(d_rad, 0.0), np.maximum(c, 0.0)) + np.minimum(np.maximum(d_rad, c), 0.0) - cr
    return sdf, xx, yy, r


def build_wedge_assets(size: int = 1024):
    """Render CNC-sharp 1024x1024 WheelWedge.png and WheelWedgeGlow.png."""
    sdf, xx, yy, r = wedge_sdf(size)
    s = size / 1024.0  # scale factor for stroke thicknesses

    # Subtle directional metallic sheen across the top steel bezel
    norm_x = xx / (size * 0.5)
    norm_y = -yy / (size * 0.5)
    sheen = np.clip(0.55 + 0.35 * norm_y - 0.18 * np.abs(norm_x), 0.25, 1.0)
    # Fine horizontal brushed steel micro-grain
    rng = np.random.default_rng(42)
    row_noise = rng.normal(0.0, 0.025, size=(size, 1)).astype(np.float32)
    grain = np.broadcast_to(row_noise, (size, size))

    out = np.zeros((size, size, 4), dtype=np.float32)

    # 1. Crisp dark gunmetal-black outer silhouette
    blend_over(out, (9, 13, 20), aa_mask(sdf) * 0.96)

    # 2. Machined brushed-steel outer bevel body (sdf in [-18s, -4.5s])
    steel_band = aa_band(sdf, -18.5 * s, -4.2 * s)
    steel_rgb = np.stack([
        np.clip((88.0 + 42.0 * sheen) / 255.0 + grain, 0.0, 1.0),
        np.clip((102.0 + 46.0 * sheen) / 255.0 + grain, 0.0, 1.0),
        np.clip((122.0 + 50.0 * sheen) / 255.0 + grain, 0.0, 1.0),
    ], axis=-1)
    blend_over(out, steel_rgb, steel_band * 0.96)

    # 3. Razor-sharp bright chrome specular catchlight ridge near outer edge (sdf in [-8.2s, -4.4s])
    chrome_ridge = aa_band(sdf, -8.2 * s, -4.4 * s)
    chrome_rgb = np.stack([
        np.clip((175.0 + 55.0 * sheen) / 255.0, 0.0, 1.0),
        np.clip((196.0 + 50.0 * sheen) / 255.0, 0.0, 1.0),
        np.clip((218.0 + 37.0 * sheen) / 255.0, 0.0, 1.0),
    ], axis=-1)
    blend_over(out, chrome_rgb, chrome_ridge * 0.92)

    # 4. Recessed dark inner chamfer groove separating bezel from smoked glass (sdf in [-20.5s, -16.2s])
    chamfer = aa_band(sdf, -20.8 * s, -16.2 * s)
    blend_over(out, (10, 14, 22), chamfer * 0.96)

    # 5. Deep smoked-glass interior well (sdf < -19.5s)
    inner_mask = aa_mask(sdf + 19.5 * s)
    glass_grad = np.clip((norm_y - 0.25) / 0.24, 0.0, 1.0)
    glass_rgb = np.stack([
        (14.0 + 14.0 * glass_grad) / 255.0,
        (20.0 + 18.0 * glass_grad) / 255.0,
        (29.0 + 22.0 * glass_grad) / 255.0,
    ], axis=-1)
    blend_over(out, glass_rgb, inner_mask * 0.86)

    # 6. Seamless truck-bed star & diamond tread masked crisply inside the glass well
    tread = load_tiled_tread(size, size, tile_px=int(144 * s))
    blend_over(out, tread[..., :3], tread[..., 3] * inner_mask * 0.56)

    # 7. Subtle crisp inner highlight hairline just inside the chamfer (sdf in [-22.8s, -20.2s])
    inner_hi = aa_band(sdf, -22.8 * s, -20.2 * s)
    blend_over(out, (148, 178, 208), inner_hi * 0.42)

    wedge_img = Image.fromarray((np.clip(out, 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8), "RGBA")
    wedge_img.save(OUT_DIR / "WheelWedge.png")

    # 8. Pure white tintable WheelWedgeGlow.png: laser-sharp bevel rim + tight smooth halo + subtle inner wash
    glow = np.zeros((size, size, 4), dtype=np.float32)
    # Crisp bright white bevel line matching outer chrome ridge
    core_rim = aa_band(sdf, -12.5 * s, -2.0 * s, width=1.1)
    # Tight outer glow (decays cleanly within ~12px on 1024 = ~4.5px on screen)
    outer_falloff = np.where(sdf > -2.0 * s, np.exp(-np.maximum(sdf + 2.0 * s, 0.0) / (5.5 * s)), 0.0) * 0.52
    # Tight inner edge bleed
    inner_falloff = np.where(sdf < -12.5 * s, np.exp(-np.maximum(-12.5 * s - sdf, 0.0) / (6.0 * s)), 0.0) * 0.34
    # Subtle glass tint wash inside active wedge
    inner_wash = aa_mask(sdf + 18.0 * s) * 0.14
    glow_a = np.clip(np.maximum.reduce([core_rim * 0.98, outer_falloff, inner_falloff, inner_wash]), 0.0, 1.0)
    glow[..., :3] = 1.0
    glow[..., 3] = glow_a

    glow_img = Image.fromarray((glow * 255.0 + 0.5).astype(np.uint8), "RGBA")
    glow_img.save(OUT_DIR / "WheelWedgeGlow.png")
    return wedge_img, glow_img


def build_hub_asset(size: int = 512):
    """Render CNC-sharp 512x512 circular WheelCenterHub.png with 6 radial sector ticks."""
    coords = (np.arange(size, dtype=np.float32) + 0.5) - (size * 0.5)
    xx, yy = np.meshgrid(coords, coords)
    r = np.hypot(xx, yy)
    s = size / 512.0
    hr = size * 0.460
    sdf = r - hr

    norm_y = -yy / (size * 0.5)
    sheen = np.clip(0.55 + 0.35 * norm_y, 0.25, 1.0)
    rng = np.random.default_rng(7)
    grain = np.broadcast_to(rng.normal(0.0, 0.022, size=(size, 1)).astype(np.float32), (size, size))

    out = np.zeros((size, size, 4), dtype=np.float32)

    # Outer dark gunmetal border
    blend_over(out, (9, 13, 20), aa_mask(sdf) * 0.98)

    # Brushed steel bezel ring
    bezel = aa_band(sdf, -15.5 * s, -3.5 * s)
    steel_rgb = np.stack([
        np.clip((84.0 + 44.0 * sheen) / 255.0 + grain, 0.0, 1.0),
        np.clip((98.0 + 48.0 * sheen) / 255.0 + grain, 0.0, 1.0),
        np.clip((118.0 + 52.0 * sheen) / 255.0 + grain, 0.0, 1.0),
    ], axis=-1)
    blend_over(out, steel_rgb, bezel * 0.96)

    # Bright chrome outer specular ridge
    chrome = aa_band(sdf, -6.8 * s, -3.5 * s)
    blend_over(out, (198, 218, 238), chrome * 0.92)

    # Recessed dark inner chamfer
    blend_over(out, (10, 14, 22), aa_band(sdf, -18.0 * s, -14.2 * s) * 0.98)

    # Deep smoked-glass hub interior + tiled truck-bed tread
    inner = aa_mask(sdf + 16.5 * s)
    glass_grad = np.clip(0.5 + 0.5 * norm_y, 0.0, 1.0)
    glass_rgb = np.stack([
        (13.0 + 11.0 * glass_grad) / 255.0,
        (18.0 + 14.0 * glass_grad) / 255.0,
        (26.0 + 18.0 * glass_grad) / 255.0,
    ], axis=-1)
    blend_over(out, glass_rgb, inner * 0.93)

    tread = load_tiled_tread(size, size, tile_px=int(128 * s))
    blend_over(out, tread[..., :3], tread[..., 3] * inner * 0.50)

    # Crisp subtle cyan inner ring hairline
    blend_over(out, (54, 228, 212), aa_band(sdf, -20.5 * s, -18.2 * s) * 0.62)

    # 6 laser-sharp radial cyan sector ticks on the steel bezel (-90, -30, 30, 90, 150, -150)
    for deg in (-90.0, -30.0, 30.0, 90.0, 150.0, -150.0):
        rad = math.radians(deg)
        ux, uy = math.cos(rad), math.sin(rad)
        proj = xx * ux + yy * uy
        perp = np.abs(-xx * uy + yy * ux)
        tick_sdf = np.maximum(np.maximum(perp - 2.0 * s, (hr - 14.0 * s) - proj), proj - (hr - 5.0 * s))
        blend_over(out, (44, 236, 218), aa_mask(tick_sdf) * 0.95)

    hub_img = Image.fromarray((np.clip(out, 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8), "RGBA")
    hub_img.save(OUT_DIR / "WheelCenterHub.png")
    return hub_img


def build_preview(wedge: Image.Image, glow: Image.Image, hub: Image.Image):
    """Assemble full 6-slice preview at exact 1:1 on-screen crispness + 2x close-up inset."""
    W, H = 960, 520
    bg = Image.new("RGBA", (W, H), (14, 19, 28, 255))

    # Left half: assembled 440px wheel with top slice active & nudged outward
    wheel_sz = 440
    w_small = wedge.resize((wheel_sz, wheel_sz), Image.Resampling.LANCZOS)
    g_small = glow.resize((wheel_sz, wheel_sz), Image.Resampling.LANCZOS)
    h_small = hub.resize((218, 218), Image.Resampling.LANCZOS)
    cx, cy = 260, H // 2

    colors = [
        (34, 232, 210),
        (72, 174, 255),
        (240, 82, 102),
        (168, 122, 255),
        (248, 142, 62),
        (246, 192, 66),
    ]
    for i, col in enumerate(colors):
        rot = -i * 60  # PIL CCW; -60 steps clockwise matching Roblox Rotation
        w_rot = w_small.rotate(rot, resample=Image.Resampling.BICUBIC)
        g_rot = g_small.rotate(rot, resample=Image.Resampling.BICUBIC)
        g_arr = np.asarray(g_rot, dtype=np.float32) / 255.0
        g_arr[..., 0] *= col[0] / 255.0
        g_arr[..., 1] *= col[1] / 255.0
        g_arr[..., 2] *= col[2] / 255.0
        g_arr[..., 3] *= 0.95 if i == 0 else 0.24
        g_tint = Image.fromarray((np.clip(g_arr, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")

        nudge_y = -11 if i == 0 else 0
        ox = cx - wheel_sz // 2
        oy = cy - wheel_sz // 2 + nudge_y
        bg.alpha_composite(w_rot, (ox, oy))
        bg.alpha_composite(g_tint, (ox, oy))

    bg.alpha_composite(h_small, (cx - h_small.width // 2, cy - h_small.height // 2))

    # Right half: 1:1 raw 1024px crop of the top bevel & corner fillet so crispness is unmistakable!
    crop_w = wedge.crop((212, 16, 812, 460)).resize((430, 318), Image.Resampling.LANCZOS)
    crop_g = glow.crop((212, 16, 812, 460)).resize((430, 318), Image.Resampling.LANCZOS)
    ga = np.asarray(crop_g, dtype=np.float32) / 255.0
    ga[..., 0] *= 34.0 / 255.0
    ga[..., 1] *= 232.0 / 255.0
    ga[..., 2] *= 210.0 / 255.0
    ga[..., 3] *= 0.90
    bg.alpha_composite(crop_w, (510, 100))
    bg.alpha_composite(Image.fromarray((np.clip(ga, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA"), (510, 100))

    bg.save(PREVIEW_PATH)
    print(f"Saved CNC-sharp 1024px/512px PNGs to {OUT_DIR} and preview to {PREVIEW_PATH}")


if __name__ == "__main__":
    w, g = build_wedge_assets(1024)
    h = build_hub_asset(512)
    build_preview(w, g, h)
