"""
Generate 2x-supersampled brushed-steel chamfered 9-slice UI frames & sculpted hero HUD plates
for Realistic Ragdoll City, matching the machined gunmetal / bevel / cyan-rim hardware style.

Outputs crisp RGBA PNGs to custom-assets/ui-frames/ with exact Roblox SliceCenter metadata.
"""

from __future__ import annotations

import json
import math
import os
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT_DIR = Path(__file__).resolve().parent.parent / "ui-frames"
OUT_DIR.mkdir(parents=True, exist_ok=True)


# ---------------------------------------------------------------------------
# Helpers: 2x supersampled brushed-metal & chamfered polygon shading
# ---------------------------------------------------------------------------

def oct_poly(x0: float, y0: float, x1: float, y1: float, c: float) -> list[tuple[float, float]]:
    """45-degree chamfered rectangle polygon."""
    return [
        (x0 + c, y0), (x1 - c, y0),
        (x1, y0 + c), (x1, y1 - c),
        (x1 - c, y1), (x0 + c, y1),
        (x0, y1 - c), (x0, y0 + c),
    ]


def hex_poly(cx: float, cy: float, rx: float, ry: float, pointy: bool = True) -> list[tuple[float, float]]:
    pts = []
    start = -90.0 if pointy else 0.0
    for i in range(6):
        a = math.radians(start + i * 60.0)
        pts.append((cx + rx * math.cos(a), cy + ry * math.sin(a)))
    return pts


def poly_mask(size: tuple[int, int], pts: list[tuple[float, float]]) -> np.ndarray:
    im = Image.new("L", size, 0)
    ImageDraw.Draw(im).polygon(pts, fill=255)
    return np.asarray(im, dtype=np.float32) / 255.0


def line_mask(size: tuple[int, int], pts: list[tuple[float, float]], width: int, closed: bool = True) -> np.ndarray:
    im = Image.new("L", size, 0)
    draw = ImageDraw.Draw(im)
    seq = pts + [pts[0]] if closed else pts
    draw.line(seq, fill=255, width=width, joint="curve")
    return np.asarray(im, dtype=np.float32) / 255.0


def brushed_steel_texture(
    w: int,
    h: int,
    top_rgb=(78, 92, 112),
    mid_rgb=(44, 54, 68),
    bot_rgb=(26, 33, 44),
    grain: float = 9.0,
    seed: int = 42,
) -> np.ndarray:
    """Directional vertical gradient + subtle horizontal brushed aluminum grain + diagonal sheen."""
    rng = np.random.default_rng(seed)
    y = np.linspace(0.0, 1.0, h, dtype=np.float32)[:, None]
    x = np.linspace(0.0, 1.0, w, dtype=np.float32)[None, :]

    top = np.array(top_rgb, dtype=np.float32)
    mid = np.array(mid_rgb, dtype=np.float32)
    bot = np.array(bot_rgb, dtype=np.float32)

    # Piecewise vertical metallic shading (bright upper bevel -> cool gunmetal -> dark lower base)
    t1 = np.clip(y / 0.35, 0.0, 1.0)
    t2 = np.clip((y - 0.35) / 0.65, 0.0, 1.0)
    grad = np.where(
        y[:, :, None] < 0.35,
        top[None, None, :] * (1.0 - t1[:, :, None]) + mid[None, None, :] * t1[:, :, None],
        mid[None, None, :] * (1.0 - t2[:, :, None]) + bot[None, None, :] * t2[:, :, None],
    )

    # Subtle diagonal specular steel band
    diag = np.exp(-(((x * 0.85 + y * 0.55) - 0.42) ** 2) / 0.045) * 18.0
    diag2 = np.exp(-(((x * 0.75 + y * 0.65) - 0.92) ** 2) / 0.03) * 10.0

    # Horizontal brushed-metal micro-streaks (tileable-friendly low-frequency + fine grain)
    row_noise = rng.normal(0.0, grain * 0.65, (h, 1)).astype(np.float32)
    fine = rng.normal(0.0, grain * 0.35, (h, max(1, w // 4))).astype(np.float32)
    fine_stretched = np.repeat(fine, 4, axis=1)[:, :w]
    if fine_stretched.shape[1] < w:
        fine_stretched = np.pad(fine_stretched, ((0, 0), (0, w - fine_stretched.shape[1])), mode="edge")
    streaks = row_noise + fine_stretched

    rgb = grad + (diag + diag2 + streaks)[:, :, None]
    return np.clip(rgb, 0.0, 255.0)


def apply_bevel_lighting(
    canvas: np.ndarray,
    mask: np.ndarray,
    light_rgb=(196, 218, 240),
    shadow_rgb=(8, 12, 18),
    shift_px: int = 4,
    light_strength: float = 0.72,
    shadow_strength: float = 0.78,
) -> None:
    """Adds crisp directional top-left catchlight and bottom-right drop bevel along mask edges."""
    # Top-left highlight: inside mask, but shifted down-right is outside
    shifted_br = np.zeros_like(mask)
    shifted_br[shift_px:, shift_px:] = mask[:-shift_px, :-shift_px]
    top_edge = np.clip(mask - shifted_br, 0.0, 1.0)

    # Bottom-right shadow: inside mask, shifted up-left is outside
    shifted_tl = np.zeros_like(mask)
    shifted_tl[:-shift_px, :-shift_px] = mask[shift_px:, shift_px:]
    bot_edge = np.clip(mask - shifted_tl, 0.0, 1.0)

    l_col = np.array(light_rgb, dtype=np.float32)
    s_col = np.array(shadow_rgb, dtype=np.float32)

    a_l = (top_edge * light_strength)[:, :, None]
    a_s = (bot_edge * shadow_strength)[:, :, None]
    canvas[:, :, :3] = canvas[:, :, :3] * (1.0 - a_l) + l_col * a_l
    canvas[:, :, :3] = canvas[:, :, :3] * (1.0 - a_s) + s_col * a_s


def apply_diamond_grid(
    canvas: np.ndarray,
    mask: np.ndarray,
    cell_px: int = 24,
    line_rgb=(156, 214, 236),
    line_alpha: float = 0.16,
    node_alpha: float = 0.24,
) -> None:
    """Etches a crisp 45-degree tactical diamond lattice strictly inside `mask`."""
    h, w = canvas.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = (xx + yy) % float(cell_px)
    v = (xx - yy) % float(cell_px)
    du = np.minimum(u, float(cell_px) - u)
    dv = np.minimum(v, float(cell_px) - v)

    # Fine 1.6px anti-aliased diagonal lines + subtle diamond vertex glints
    l1 = np.clip(1.35 - du, 0.0, 1.0)
    l2 = np.clip(1.35 - dv, 0.0, 1.0)
    grid = np.maximum(l1, l2) * line_alpha
    nodes = (l1 * l2) * node_alpha

    total_a = np.clip(grid + nodes, 0.0, 1.0) * mask
    col = np.full((h, w, 3), line_rgb, dtype=np.float32)
    # Brighten canvas RGB along etched lines without making the transparent interior opaque
    a = total_a[:, :, None]
    canvas[:, :, :3] = canvas[:, :, :3] * (1.0 - a) + col * a
    canvas[:, :, 3:4] = np.clip(canvas[:, :, 3:4] + total_a[:, :, None] * 65.0, 0.0, 255.0)


def blend_layer(dst: np.ndarray, rgb: np.ndarray, alpha: np.ndarray) -> None:
    """Alpha-composite RGB + scalar alpha [0..1] onto RGBA float canvas [0..255]."""
    a = np.clip(alpha, 0.0, 1.0)[:, :, None]
    dst_a = np.clip(dst[:, :, 3:4] / 255.0, 0.0, 1.0)
    out_a = a + dst_a * (1.0 - a)
    safe_a = np.maximum(out_a, 1e-6)
    dst[:, :, :3] = (rgb * a + dst[:, :, :3] * dst_a * (1.0 - a)) / safe_a
    dst[:, :, 3:4] = out_a * 255.0


def add_glow_stroke(
    canvas: np.ndarray,
    pts: list[tuple[float, float]],
    rgb: tuple[int, int, int],
    core_w: int,
    blur_r: float,
    glow_alpha: float = 0.55,
    core_alpha: float = 0.92,
    closed: bool = True,
) -> None:
    h, w = canvas.shape[:2]
    im = Image.new("L", (w, h), 0)
    draw = ImageDraw.Draw(im)
    seq = pts + [pts[0]] if closed else pts
    draw.line(seq, fill=255, width=core_w, joint="curve")
    blur_im = im.filter(ImageFilter.GaussianBlur(radius=blur_r))

    glow = (np.asarray(blur_im, dtype=np.float32) / 255.0) * glow_alpha
    core = (np.asarray(im, dtype=np.float32) / 255.0) * core_alpha
    col = np.full((h, w, 3), rgb, dtype=np.float32)
    blend_layer(canvas, col, glow)
    blend_layer(canvas, col, core)


def draw_bolt(draw: ImageDraw.ImageDraw, cx: float, cy: float, r: float) -> None:
    """Draw a recessed machined hex bolt / screw head."""
    # Recessed dark socket
    draw.ellipse((cx - r * 1.45, cy - r * 1.45, cx + r * 1.45, cy + r * 1.45), fill=(12, 16, 22, 235))
    # Metallic washer bevel
    draw.ellipse((cx - r * 1.15, cy - r * 1.15, cx + r * 1.15, cy + r * 1.15), fill=(138, 156, 178, 255))
    # Inner steel head
    draw.ellipse((cx - r * 0.85, cy - r * 0.85, cx + r * 0.85, cy + r * 0.85), fill=(66, 78, 96, 255))
    # Tiny top-left specular dot
    draw.ellipse((cx - r * 0.55, cy - r * 0.55, cx - r * 0.05, cy - r * 0.05), fill=(215, 230, 246, 230))
    # Screw slot
    draw.line((cx - r * 0.55, cy + r * 0.35, cx + r * 0.55, cy - r * 0.35), fill=(20, 26, 36, 220), width=max(2, int(r * 0.32)))


def save_downsampled(canvas: np.ndarray, target_size: tuple[int, int], filename: str) -> Path:
    arr = np.clip(canvas, 0, 255).astype(np.uint8)
    img = Image.fromarray(arr, mode="RGBA").resize(target_size, Image.Resampling.LANCZOS)
    path = OUT_DIR / filename
    img.save(path, "PNG", optimize=True)
    return path


# ---------------------------------------------------------------------------
# 1. SteelModal9Slice (256x256, SliceCenter 56,56,200,200)
#    Heavy double-beveled brushed-steel chamfered chassis with corner brackets & bolts
# ---------------------------------------------------------------------------
def build_steel_modal_9slice() -> dict:
    W, H = 512, 512  # 2x supersampled -> 256x256
    canvas = np.zeros((H, W, 4), dtype=np.float32)

    outer_pts = oct_poly(8, 8, W - 8, H - 8, 36)
    bezel_pts = oct_poly(14, 14, W - 14, H - 14, 33)
    inner_pts = oct_poly(30, 30, W - 30, H - 30, 24)
    glass_pts = oct_poly(36, 36, W - 36, H - 36, 21)

    # Dark armor exterior rim
    m_outer = poly_mask((W, H), outer_pts)
    blend_layer(canvas, np.full((H, W, 3), (12, 16, 24), dtype=np.float32), m_outer * 0.98)

    # Brushed steel raised bezel band
    m_bezel = poly_mask((W, H), bezel_pts)
    steel = brushed_steel_texture(W, H, (112, 128, 150), (58, 70, 88), (34, 42, 56), grain=10.0, seed=11)
    blend_layer(canvas, steel, m_bezel)
    apply_bevel_lighting(canvas, m_bezel, light_rgb=(218, 234, 250), shadow_rgb=(14, 18, 26), shift_px=5, light_strength=0.8, shadow_strength=0.8)

    # Recessed inner step groove
    m_inner = poly_mask((W, H), inner_pts)
    blend_layer(canvas, np.full((H, W, 3), (16, 22, 32), dtype=np.float32), m_inner * 0.96)

    # Translucent dark smoked-glass interior with etched tactical diamond grid
    m_glass = poly_mask((W, H), glass_pts)
    glass_tex = brushed_steel_texture(W, H, (26, 34, 46), (15, 20, 29), (10, 14, 21), grain=2.2, seed=12)
    a_g = m_glass[:, :, None]
    canvas[:, :, :3] = canvas[:, :, :3] * (1.0 - a_g) + glass_tex * a_g
    canvas[:, :, 3:4] = canvas[:, :, 3:4] * (1.0 - a_g) + (198.0 * a_g)
    apply_diamond_grid(canvas, m_glass, cell_px=26, line_rgb=(132, 206, 232), line_alpha=0.14, node_alpha=0.22)

    # Inner cyan/steel catchlight rim along glass recess
    add_glow_stroke(canvas, glass_pts, (132, 194, 224), core_w=2, blur_r=4.0, glow_alpha=0.28, core_alpha=0.65)
    # Subtle top chamfer metallic highlight
    add_glow_stroke(canvas, [(44, 15), (W - 44, 15)], (232, 244, 255), core_w=3, blur_r=2.0, glow_alpha=0.35, core_alpha=0.8, closed=False)

    # Corner machined bracket plates & hex bolts (strictly inside 112px corners so 9-slice never stretches them)
    overlay = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(overlay)
    # 4 corner silver accent tabs along chamfers
    for seg in [
        [(16, 46), (46, 16)],
        [(W - 46, 16), (W - 16, 46)],
        [(W - 16, H - 46), (W - 46, H - 16)],
        [(46, H - 16), (16, H - 46)],
    ]:
        d.line(seg, fill=(176, 198, 224, 220), width=4)

    for bx, by in [(54, 54), (W - 54, 54), (54, H - 54), (W - 54, H - 54)]:
        draw_bolt(d, bx, by, 7.0)

    ov = np.asarray(overlay, dtype=np.float32)
    blend_layer(canvas, ov[:, :, :3], ov[:, :, 3] / 255.0)

    save_downsampled(canvas, (256, 256), "SteelModal9Slice.png")
    return {"file": "SteelModal9Slice.png", "size": [256, 256], "sliceCenter": [56, 56, 200, 200]}


# ---------------------------------------------------------------------------
# 2. SteelCard9Slice (192x192, SliceCenter 36,36,156,156)
#    Sleek chamfered brushed-steel card / item tile / dock housing
# ---------------------------------------------------------------------------
def build_steel_card_9slice() -> dict:
    W, H = 384, 384  # 2x -> 192x192
    canvas = np.zeros((H, W, 4), dtype=np.float32)

    outer_pts = oct_poly(6, 6, W - 6, H - 6, 22)
    bezel_pts = oct_poly(10, 10, W - 10, H - 10, 20)
    glass_pts = oct_poly(20, 20, W - 20, H - 20, 14)

    blend_layer(canvas, np.full((H, W, 3), (10, 14, 22), dtype=np.float32), poly_mask((W, H), outer_pts) * 0.96)

    m_bezel = poly_mask((W, H), bezel_pts)
    steel = brushed_steel_texture(W, H, (108, 124, 146), (56, 68, 86), (32, 40, 52), grain=8.5, seed=21)
    blend_layer(canvas, steel, m_bezel)
    apply_bevel_lighting(canvas, m_bezel, light_rgb=(216, 232, 248), shadow_rgb=(12, 16, 24), shift_px=4, light_strength=0.75, shadow_strength=0.78)

    m_glass = poly_mask((W, H), glass_pts)
    glass_tex = brushed_steel_texture(W, H, (30, 40, 54), (18, 24, 34), (12, 16, 24), grain=2.2, seed=22)
    a_g = m_glass[:, :, None]
    canvas[:, :, :3] = canvas[:, :, :3] * (1.0 - a_g) + glass_tex * a_g
    canvas[:, :, 3:4] = canvas[:, :, 3:4] * (1.0 - a_g) + (188.0 * a_g)
    apply_diamond_grid(canvas, m_glass, cell_px=24, line_rgb=(136, 212, 236), line_alpha=0.15, node_alpha=0.22)

    # Inner crisp bevel hairline
    add_glow_stroke(canvas, glass_pts, (130, 154, 184), core_w=2, blur_r=2.0, glow_alpha=0.22, core_alpha=0.55)
    # Bright top steel glint
    add_glow_stroke(canvas, [(32, 11), (W - 32, 11)], (228, 240, 255), core_w=2, blur_r=1.5, glow_alpha=0.35, core_alpha=0.82, closed=False)

    save_downsampled(canvas, (192, 192), "SteelCard9Slice.png")
    return {"file": "SteelCard9Slice.png", "size": [192, 192], "sliceCenter": [36, 36, 156, 156]}


# ---------------------------------------------------------------------------
# 3. SteelRimGlow9Slice (192x192, SliceCenter 36,36,156,156)
#    Pure-white tintable chamfered neon edge rim (tint via ImageColor3!)
# ---------------------------------------------------------------------------
def build_steel_rim_glow_9slice() -> dict:
    W, H = 384, 384  # 2x -> 192x192
    canvas = np.zeros((H, W, 4), dtype=np.float32)

    pts = oct_poly(12, 12, W - 12, H - 12, 20)
    add_glow_stroke(canvas, pts, (255, 255, 255), core_w=5, blur_r=7.0, glow_alpha=0.72, core_alpha=0.96)
    # Extra crisp chamfer corner ticks
    for seg in [
        [(14, 34), (34, 14)],
        [(W - 34, 14), (W - 14, 34)],
        [(W - 14, H - 34), (W - 34, H - 14)],
        [(34, H - 14), (14, H - 34)],
    ]:
        add_glow_stroke(canvas, seg, (255, 255, 255), core_w=6, blur_r=4.0, glow_alpha=0.6, core_alpha=1.0, closed=False)

    save_downsampled(canvas, (192, 192), "SteelRimGlow9Slice.png")
    return {"file": "SteelRimGlow9Slice.png", "size": [192, 192], "sliceCenter": [36, 36, 156, 156]}


# ---------------------------------------------------------------------------
# 4. SteelPill9Slice (160x80, SliceCenter 28,22,132,58)
#    Tactical angled hexagonal-chamfered badge pill
# ---------------------------------------------------------------------------
def build_steel_pill_9slice() -> dict:
    W, H = 320, 160  # 2x -> 160x80
    canvas = np.zeros((H, W, 4), dtype=np.float32)

    outer_pts = oct_poly(6, 6, W - 6, H - 6, 26)
    bezel_pts = oct_poly(10, 10, W - 10, H - 10, 23)
    glass_pts = oct_poly(18, 18, W - 18, H - 18, 18)

    blend_layer(canvas, np.full((H, W, 3), (10, 14, 22), dtype=np.float32), poly_mask((W, H), outer_pts) * 0.96)

    m_bezel = poly_mask((W, H), bezel_pts)
    steel = brushed_steel_texture(W, H, (120, 138, 162), (62, 74, 92), (34, 42, 56), grain=7.0, seed=31)
    blend_layer(canvas, steel, m_bezel)
    apply_bevel_lighting(canvas, m_bezel, light_rgb=(224, 238, 252), shadow_rgb=(12, 16, 24), shift_px=4, light_strength=0.76, shadow_strength=0.76)

    m_glass = poly_mask((W, H), glass_pts)
    glass_tex = brushed_steel_texture(W, H, (26, 34, 46), (16, 22, 32), (11, 15, 22), grain=2.0, seed=32)
    a_g = m_glass[:, :, None]
    canvas[:, :, :3] = canvas[:, :, :3] * (1.0 - a_g) + glass_tex * a_g
    canvas[:, :, 3:4] = canvas[:, :, 3:4] * (1.0 - a_g) + (186.0 * a_g)
    apply_diamond_grid(canvas, m_glass, cell_px=20, line_rgb=(140, 214, 238), line_alpha=0.14, node_alpha=0.2)

    add_glow_stroke(canvas, glass_pts, (148, 182, 212), core_w=2, blur_r=2.0, glow_alpha=0.25, core_alpha=0.6)

    save_downsampled(canvas, (160, 80), "SteelPill9Slice.png")
    return {"file": "SteelPill9Slice.png", "size": [160, 80], "sliceCenter": [28, 22, 132, 58]}


# ---------------------------------------------------------------------------
# 5. HudPlayerPlate (660x220 -> rendered 1320x440)
#    Iconic sculpted top-left status housing with signature bottom-right 45° diagonal cutout!
# ---------------------------------------------------------------------------
def build_hud_player_plate() -> dict:
    W, H = 1320, 440  # 2x -> 660x220 (3:1 aspect ratio)
    canvas = np.zeros((H, W, 4), dtype=np.float32)

    # Signature street-brawler silhouette: angled top-right bevel + dramatic bottom-right chamfer cut
    outer_pts = [
        (36, 12), (W - 44, 12), (W - 12, 44), (W - 12, H - 124),
        (W - 124, H - 12), (36, H - 12), (12, H - 36), (12, 36),
    ]
    bezel_pts = [
        (42, 20), (W - 50, 20), (W - 20, 50), (W - 20, H - 130),
        (W - 130, H - 20), (42, H - 20), (20, H - 42), (20, 42),
    ]
    inner_pts = [
        (54, 38), (W - 60, 38), (W - 38, 60), (W - 38, H - 142),
        (W - 142, H - 38), (54, H - 38), (38, H - 54), (38, 54),
    ]

    blend_layer(canvas, np.full((H, W, 3), (10, 14, 22), dtype=np.float32), poly_mask((W, H), outer_pts) * 0.98)

    m_bezel = poly_mask((W, H), bezel_pts)
    steel = brushed_steel_texture(W, H, (124, 142, 166), (62, 74, 92), (34, 42, 56), grain=10.0, seed=41)
    blend_layer(canvas, steel, m_bezel)
    apply_bevel_lighting(canvas, m_bezel, light_rgb=(228, 240, 255), shadow_rgb=(10, 14, 22), shift_px=6, light_strength=0.82, shadow_strength=0.82)

    # Recessed dark smoked glass body with etched tactical diamond grid
    m_inner = poly_mask((W, H), inner_pts)
    glass = brushed_steel_texture(W, H, (26, 36, 48), (15, 21, 30), (10, 14, 22), grain=2.5, seed=42)
    a_g = m_inner[:, :, None]
    canvas[:, :, :3] = canvas[:, :, :3] * (1.0 - a_g) + glass * a_g
    canvas[:, :, 3:4] = canvas[:, :, 3:4] * (1.0 - a_g) + (196.0 * a_g)
    apply_diamond_grid(canvas, m_inner, cell_px=28, line_rgb=(128, 216, 236), line_alpha=0.16, node_alpha=0.24)

    # Recessed metallic portrait bay frame on the left
    port_outer = oct_poly(54, 54, 336, H - 54, 18)
    port_inner = oct_poly(66, 66, 324, H - 66, 12)
    m_po = poly_mask((W, H), port_outer)
    blend_layer(canvas, brushed_steel_texture(W, H, (108, 124, 146), (54, 66, 84), (30, 38, 50), grain=6.0, seed=43), m_po)
    apply_bevel_lighting(canvas, m_po, light_rgb=(210, 228, 246), shadow_rgb=(10, 14, 20), shift_px=4, light_strength=0.7, shadow_strength=0.75)
    m_pi = poly_mask((W, H), port_inner)
    blend_layer(canvas, np.full((H, W, 3), (12, 16, 24), dtype=np.float32), m_pi * 0.94)

    # Crisp cyan rim accent along the top & right diagonal chamfer
    add_glow_stroke(canvas, [(60, 24), (W - 56, 24), (W - 24, 56)], (52, 236, 224), core_w=4, blur_r=8.0, glow_alpha=0.55, core_alpha=0.88, closed=False)
    add_glow_stroke(canvas, [(W - 24, H - 134), (W - 134, H - 24)], (52, 236, 224), core_w=4, blur_r=8.0, glow_alpha=0.55, core_alpha=0.92, closed=False)
    # Inner hairline trim
    add_glow_stroke(canvas, inner_pts, (124, 162, 196), core_w=2, blur_r=2.0, glow_alpha=0.22, core_alpha=0.52)

    # Corner machined bolts
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    for bx, by in [(34, 34), (W - 34, 34), (34, H - 34), (W - 144, H - 34)]:
        draw_bolt(d, bx, by, 8.0)
    ova = np.asarray(ov, dtype=np.float32)
    blend_layer(canvas, ova[:, :, :3], ova[:, :, 3] / 255.0)

    save_downsampled(canvas, (660, 220), "HudPlayerPlate.png")
    return {"file": "HudPlayerPlate.png", "size": [660, 220]}


# ---------------------------------------------------------------------------
# 6. HudClockPlate (760x180 -> rendered 1520x360)
#    Winged brushed-steel top-center Event / Bounty timer chassis (<== 01:42 ==>)
# ---------------------------------------------------------------------------
def build_hud_clock_plate() -> dict:
    W, H = 1520, 360  # 2x -> 760x180
    canvas = np.zeros((H, W, 4), dtype=np.float32)
    cx = W / 2.0

    # 3 sculpted horizontal metallic wing blades flanking left and right of the lower shield
    wing_specs = [
        (178, 206, 250, 480),
        (220, 246, 300, 466),
        (260, 284, 358, 452),
    ]
    for y0, y1, outer_dx, inner_dx in wing_specs:
        for side in (-1, 1):
            if side == -1:
                pts = [
                    (cx - inner_dx, y0), (cx - outer_dx, y0),
                    (cx - outer_dx + 22, y1), (cx - inner_dx, y1),
                ]
            else:
                pts = [
                    (cx + inner_dx, y0), (cx + outer_dx, y0),
                    (cx + outer_dx - 22, y1), (cx + inner_dx, y1),
                ]
            m_w = poly_mask((W, H), pts)
            blend_layer(canvas, brushed_steel_texture(W, H, (148, 168, 192), (76, 90, 110), (38, 46, 60), grain=7.0, seed=51), m_w)
            apply_bevel_lighting(canvas, m_w, light_rgb=(235, 246, 255), shadow_rgb=(10, 14, 22), shift_px=3, light_strength=0.82, shadow_strength=0.82)

    # Top wide trapezoid header plate ("NEXT CITY EVENT")
    top_outer = [
        (cx - 560, 18), (cx + 560, 18), (cx + 586, 44),
        (cx + 540, 142), (cx - 540, 142), (cx - 586, 44),
    ]
    top_bezel = [
        (cx - 552, 26), (cx + 552, 26), (cx + 576, 48),
        (cx + 532, 134), (cx - 532, 134), (cx - 576, 48),
    ]
    top_glass = [
        (cx - 524, 42), (cx + 524, 42), (cx + 544, 58),
        (cx + 510, 118), (cx - 510, 118), (cx - 544, 58),
    ]

    # Center tapered shield housing for the large clock digits
    mid_outer = [
        (cx - 320, 126), (cx + 320, 126), (cx + 252, 336), (cx - 252, 336),
    ]
    mid_bezel = [
        (cx - 306, 134), (cx + 306, 134), (cx + 242, 326), (cx - 242, 326),
    ]
    mid_glass = [
        (cx - 274, 150), (cx + 274, 150), (cx + 216, 306), (cx - 216, 306),
    ]

    # Composite center shield first, then top bar on top for crisp layered hardware look
    blend_layer(canvas, np.full((H, W, 3), (10, 14, 22), dtype=np.float32), poly_mask((W, H), mid_outer) * 0.98)
    m_mb = poly_mask((W, H), mid_bezel)
    blend_layer(canvas, brushed_steel_texture(W, H, (124, 142, 166), (62, 74, 92), (34, 42, 56), grain=9.0, seed=52), m_mb)
    apply_bevel_lighting(canvas, m_mb, light_rgb=(228, 240, 255), shadow_rgb=(10, 14, 22), shift_px=5, light_strength=0.82, shadow_strength=0.82)

    m_mg = poly_mask((W, H), mid_glass)
    a_mg = m_mg[:, :, None]
    g_mid = brushed_steel_texture(W, H, (18, 36, 46), (12, 19, 28), (10, 14, 22), grain=2.2, seed=53)
    canvas[:, :, :3] = canvas[:, :, :3] * (1.0 - a_mg) + g_mid * a_mg
    canvas[:, :, 3:4] = canvas[:, :, 3:4] * (1.0 - a_mg) + (206.0 * a_mg)
    apply_diamond_grid(canvas, m_mg, cell_px=24, line_rgb=(110, 228, 236), line_alpha=0.16, node_alpha=0.22)

    # Top header bar
    blend_layer(canvas, np.full((H, W, 3), (10, 14, 22), dtype=np.float32), poly_mask((W, H), top_outer) * 0.98)
    m_tb = poly_mask((W, H), top_bezel)
    blend_layer(canvas, brushed_steel_texture(W, H, (132, 150, 174), (68, 82, 100), (36, 44, 58), grain=9.0, seed=54), m_tb)
    apply_bevel_lighting(canvas, m_tb, light_rgb=(234, 246, 255), shadow_rgb=(10, 14, 22), shift_px=5, light_strength=0.82, shadow_strength=0.8)

    m_tg = poly_mask((W, H), top_glass)
    a_tg = m_tg[:, :, None]
    g_top = brushed_steel_texture(W, H, (28, 36, 50), (16, 22, 32), (11, 15, 22), grain=2.0, seed=55)
    canvas[:, :, :3] = canvas[:, :, :3] * (1.0 - a_tg) + g_top * a_tg
    canvas[:, :, 3:4] = canvas[:, :, 3:4] * (1.0 - a_tg) + (204.0 * a_tg)
    apply_diamond_grid(canvas, m_tg, cell_px=24, line_rgb=(134, 206, 232), line_alpha=0.14, node_alpha=0.2)

    # Cyan energy trim along the lower shield sides & seam
    add_glow_stroke(canvas, mid_glass, (48, 236, 222), core_w=3, blur_r=8.0, glow_alpha=0.52, core_alpha=0.86)
    add_glow_stroke(canvas, [(cx - 520, 26), (cx + 520, 26)], (232, 244, 255), core_w=3, blur_r=2.0, glow_alpha=0.35, core_alpha=0.85, closed=False)

    # Bolts on top header corners
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    for bx, by in [(cx - 546, 56), (cx + 546, 56), (cx - 266, 154), (cx + 266, 154)]:
        draw_bolt(d, bx, by, 7.0)
    ova = np.asarray(ov, dtype=np.float32)
    blend_layer(canvas, ova[:, :, :3], ova[:, :, 3] / 255.0)

    save_downsampled(canvas, (760, 180), "HudClockPlate.png")
    return {"file": "HudClockPlate.png", "size": [760, 180]}


# ---------------------------------------------------------------------------
# 7. HudCombatDockPlate (1160x192 -> rendered 2320x384)
#    Sculpted armored bottom combat deck with angled shoulders, side cyan LED slits & bolts
# ---------------------------------------------------------------------------
def build_hud_combat_dock_plate() -> dict:
    W, H = 2320, 384  # 2x -> 1160x192
    canvas = np.zeros((H, W, 4), dtype=np.float32)
    cx = W / 2.0

    # Sculpted armored deck silhouette: raised angled center hood + chamfered flanks
    outer_pts = [
        (56, 48), (cx - 320, 48), (cx - 264, 14), (cx + 264, 14), (cx + 320, 48),
        (W - 56, 48), (W - 16, 88), (W - 16, H - 46), (W - 48, H - 14),
        (48, H - 14), (16, H - 46), (16, 88),
    ]
    bezel_pts = [
        (62, 56), (cx - 314, 56), (cx - 258, 22), (cx + 258, 22), (cx + 314, 56),
        (W - 62, 56), (W - 24, 94), (W - 24, H - 52), (W - 54, H - 22),
        (54, H - 22), (24, H - 52), (24, 94),
    ]
    deck_pts = [
        (78, 82), (W - 78, 82), (W - 52, 108), (W - 52, H - 64),
        (W - 72, H - 42), (72, H - 42), (52, H - 64), (52, 108),
    ]

    blend_layer(canvas, np.full((H, W, 3), (10, 14, 22), dtype=np.float32), poly_mask((W, H), outer_pts) * 0.98)

    m_bezel = poly_mask((W, H), bezel_pts)
    steel = brushed_steel_texture(W, H, (124, 142, 166), (62, 74, 92), (34, 42, 56), grain=10.0, seed=61)
    blend_layer(canvas, steel, m_bezel)
    apply_bevel_lighting(canvas, m_bezel, light_rgb=(230, 242, 255), shadow_rgb=(10, 14, 22), shift_px=6, light_strength=0.84, shadow_strength=0.84)

    # Recessed dark smoked-glass slot bay with etched diamond lattice
    m_deck = poly_mask((W, H), deck_pts)
    a_d = m_deck[:, :, None]
    g_deck = brushed_steel_texture(W, H, (22, 30, 42), (14, 19, 27), (10, 14, 20), grain=2.2, seed=62)
    canvas[:, :, :3] = canvas[:, :, :3] * (1.0 - a_d) + g_deck * a_d
    canvas[:, :, 3:4] = canvas[:, :, 3:4] * (1.0 - a_d) + (196.0 * a_d)
    apply_diamond_grid(canvas, m_deck, cell_px=28, line_rgb=(126, 214, 236), line_alpha=0.16, node_alpha=0.22)

    # Glowing vertical cyan LED side vents (iconic street-brawler dock detail!)
    add_glow_stroke(canvas, [(38, 128), (38, H - 96)], (48, 240, 226), core_w=7, blur_r=12.0, glow_alpha=0.75, core_alpha=0.98, closed=False)
    add_glow_stroke(canvas, [(W - 38, 128), (W - 38, H - 96)], (48, 240, 226), core_w=7, blur_r=12.0, glow_alpha=0.75, core_alpha=0.98, closed=False)

    # Top metallic cyan crest line across center hood
    add_glow_stroke(canvas, [(cx - 252, 24), (cx + 252, 24)], (64, 238, 226), core_w=4, blur_r=8.0, glow_alpha=0.55, core_alpha=0.9, closed=False)
    add_glow_stroke(canvas, deck_pts, (124, 158, 190), core_w=2, blur_r=2.0, glow_alpha=0.2, core_alpha=0.5)

    # 6 perimeter machined hex bolts
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    for bx, by in [
        (70, 68), (W - 70, 68),
        (cx - 294, 62), (cx + 294, 62),
        (70, H - 34), (W - 70, H - 34),
    ]:
        draw_bolt(d, bx, by, 7.5)
    ova = np.asarray(ov, dtype=np.float32)
    blend_layer(canvas, ova[:, :, :3], ova[:, :, 3] / 255.0)

    save_downsampled(canvas, (1160, 192), "HudCombatDockPlate.png")
    return {"file": "HudCombatDockPlate.png", "size": [1160, 192]}


# ---------------------------------------------------------------------------
# 8. HudRadarBezel (360x360 -> rendered 720x720)
#    Heavy circular brushed-steel tactical radar housing with 4 clamps, ticks & cyan inner ring
# ---------------------------------------------------------------------------
def build_hud_radar_bezel() -> dict:
    W, H = 720, 720  # 2x -> 360x360
    canvas = np.zeros((H, W, 4), dtype=np.float32)
    cx, cy = W / 2.0, H / 2.0

    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    dist = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)

    # Outer dark armor ring (r <= 346)
    m_outer = np.clip((346.0 - dist) * 0.8 + 0.5, 0.0, 1.0)
    blend_layer(canvas, np.full((H, W, 3), (10, 14, 22), dtype=np.float32), m_outer * 0.98)

    # Brushed steel bezel ring (304 <= r <= 338)
    m_bezel = np.clip((338.0 - dist) * 0.8 + 0.5, 0.0, 1.0) * np.clip((dist - 302.0) * 0.8 + 0.5, 0.0, 1.0)
    steel = brushed_steel_texture(W, H, (140, 158, 184), (68, 82, 102), (34, 42, 56), grain=8.0, seed=71)
    blend_layer(canvas, steel, m_bezel)

    # Directional rim lighting on circular bezel
    ang = np.arctan2(yy - cy, xx - cx)
    rim_light = np.clip(np.cos(ang + math.pi * 0.75), 0.0, 1.0) * m_bezel
    rim_shad = np.clip(np.cos(ang - math.pi * 0.25), 0.0, 1.0) * m_bezel
    blend_layer(canvas, np.full((H, W, 3), (230, 244, 255), dtype=np.float32), rim_light * 0.42)
    blend_layer(canvas, np.full((H, W, 3), (10, 14, 22), dtype=np.float32), rim_shad * 0.45)

    # Translucent tactical radar glass interior (r <= 302)
    m_glass = np.clip((302.0 - dist) * 0.8 + 0.5, 0.0, 1.0)
    a_g = m_glass[:, :, None]
    rad_bg = brushed_steel_texture(W, H, (22, 34, 46), (14, 22, 32), (10, 16, 24), grain=2.0, seed=72)
    canvas[:, :, :3] = canvas[:, :, :3] * (1.0 - a_g) + rad_bg * a_g
    canvas[:, :, 3:4] = canvas[:, :, 3:4] * (1.0 - a_g) + (214.0 * a_g)

    # Concentric tactical radar grid rings + subtle street grid + compass ticks
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)

    # Faint tactical city-block grid clipped to interior
    for offset in range(-240, 241, 60):
        d.line((cx + offset, cy - 290, cx + offset, cy + 290), fill=(54, 186, 198, 28), width=2)
        d.line((cx - 290, cy + offset, cx + 290, cy + offset), fill=(54, 186, 198, 28), width=2)

    # Concentric range rings
    for rr, alpha in [(296, 170), (210, 72), (120, 62)]:
        d.ellipse((cx - rr, cy - rr, cx + rr, cy + rr), outline=(56, 236, 224, alpha), width=3 if rr == 296 else 2)

    # Crosshair axes
    d.line((cx - 290, cy, cx + 290, cy), fill=(56, 236, 224, 58), width=2)
    d.line((cx, cy - 290, cx, cy + 290), fill=(56, 236, 224, 58), width=2)

    # Degree tick notches around the inner rim
    for deg in range(0, 360, 15):
        rad = math.radians(deg)
        r_out = 294.0
        r_in = 274.0 if deg % 45 == 0 else 284.0
        w_tick = 4 if deg % 90 == 0 else 2
        d.line(
            (cx + r_in * math.cos(rad), cy + r_in * math.sin(rad), cx + r_out * math.cos(rad), cy + r_out * math.sin(rad)),
            fill=(96, 242, 232, 165 if deg % 45 == 0 else 95),
            width=w_tick,
        )

    # Clip interior grid cleanly to r <= 298
    ova = np.asarray(ov, dtype=np.float32)
    ova[:, :, 3] *= np.clip((299.0 - dist) * 0.8 + 0.5, 0.0, 1.0)
    blend_layer(canvas, ova[:, :, :3], ova[:, :, 3] / 255.0)

    # 4 outer machined steel clamps at 45/135/225/315 deg
    ov2 = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d2 = ImageDraw.Draw(ov2)
    for deg in (45, 135, 225, 315):
        rad = math.radians(deg)
        bx = cx + 320.0 * math.cos(rad)
        by = cy + 320.0 * math.sin(rad)
        draw_bolt(d2, bx, by, 10.0)
    ova2 = np.asarray(ov2, dtype=np.float32)
    blend_layer(canvas, ova2[:, :, :3], ova2[:, :, 3] / 255.0)

    save_downsampled(canvas, (360, 360), "HudRadarBezel.png")
    return {"file": "HudRadarBezel.png", "size": [360, 360]}


# ---------------------------------------------------------------------------
# 9. HudHexPip (96x96 -> rendered 192x192)
#    White-tintable beveled armored hexagon Wanted pip (matches reference red hex pips!)
# ---------------------------------------------------------------------------
def build_hud_hex_pip() -> dict:
    W, H = 192, 192  # 2x -> 96x96
    canvas = np.zeros((H, W, 4), dtype=np.float32)
    cx, cy = W / 2.0, H / 2.0

    outer_pts = hex_poly(cx, cy, 80, 80, pointy=True)
    bevel_pts = hex_poly(cx, cy, 68, 68, pointy=True)
    core_pts = hex_poly(cx, cy, 50, 50, pointy=True)

    # Outer bright rim (white so ImageColor3 tints cleanly to coral-red or dim steel)
    m_outer = poly_mask((W, H), outer_pts)
    blend_layer(canvas, np.full((H, W, 3), (235, 240, 248), dtype=np.float32), m_outer * 0.96)
    apply_bevel_lighting(canvas, m_outer, light_rgb=(255, 255, 255), shadow_rgb=(110, 120, 135), shift_px=5, light_strength=0.75, shadow_strength=0.75)

    # Dark recessed inner ring
    m_bevel = poly_mask((W, H), bevel_pts)
    blend_layer(canvas, np.full((H, W, 3), (62, 68, 78), dtype=np.float32), m_bevel * 0.96)

    # Inner glowing faceted core
    m_core = poly_mask((W, H), core_pts)
    core_tex = brushed_steel_texture(W, H, (255, 255, 255), (225, 232, 242), (175, 184, 198), grain=3.0, seed=81)
    blend_layer(canvas, core_tex, m_core)

    save_downsampled(canvas, (96, 96), "HudHexPip.png")
    return {"file": "HudHexPip.png", "size": [96, 96]}


def main() -> None:
    manifest = {
        "SteelModal9Slice": build_steel_modal_9slice(),
        "SteelCard9Slice": build_steel_card_9slice(),
        "SteelRimGlow9Slice": build_steel_rim_glow_9slice(),
        "SteelPill9Slice": build_steel_pill_9slice(),
        "HudPlayerPlate": build_hud_player_plate(),
        "HudClockPlate": build_hud_clock_plate(),
        "HudCombatDockPlate": build_hud_combat_dock_plate(),
        "HudRadarBezel": build_hud_radar_bezel(),
        "HudHexPip": build_hud_hex_pip(),
    }
    manifest_path = OUT_DIR / "manifest.json"
    manifest_path.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print(f"Generated {len(manifest)} brushed-steel UI frame PNGs -> {OUT_DIR}")
    for name, info in manifest.items():
        p = OUT_DIR / info["file"]
        print(f"  - {name}: {info['size'][0]}x{info['size'][1]} ({p.stat().st_size // 1024} KB)")


if __name__ == "__main__":
    main()
