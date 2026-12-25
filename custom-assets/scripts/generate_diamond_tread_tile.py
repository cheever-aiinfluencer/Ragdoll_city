"""Generate seamless industrial truck-bed / trailer star-and-diamond tread plate tile PNG."""
import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

OUT_DIR = Path(r"C:\projects\ragdoll-project\custom-assets\ui-frames")
OUT_DIR.mkdir(parents=True, exist_ok=True)
PREVIEW_PATH = Path(
    r"C:\Users\admin\.gemini\antigravity\brain\eda5623e-da39-4001-8b13-66229fcea665\diamond_tread_preview.png"
)


def _lug_polys(half: float, angle_deg: float, L: float, W: float, ss: int):
    """Return (shadow_poly, body_poly, highlight_poly) for one tapered metallic diamond lug."""
    rad = math.radians(angle_deg)
    ca, sa = math.cos(rad), math.sin(rad)

    def rot(px: float, py: float):
        return (half + px * ca - py * sa, half + px * sa + py * ca)

    pts_local = [
        (-L, 0.0),
        (-L * 0.55, -W * 0.82),
        (0.0, -W),
        (L * 0.55, -W * 0.82),
        (L, 0.0),
        (L * 0.55, W * 0.82),
        (0.0, W),
        (-L * 0.55, W * 0.82),
    ]
    sh_pts = [rot(x + 1.35 * ss, y + 1.55 * ss) for (x, y) in pts_local]
    body_pts = [rot(x, y) for (x, y) in pts_local]
    hi_pts = [
        rot(-L * 0.78, -W * 0.06),
        rot(-L * 0.35, -W * 0.62),
        rot(L * 0.25, -W * 0.55),
        rot(L * 0.68, -W * 0.08),
        rot(L * 0.12, -W * 0.14),
        rot(-L * 0.32, -W * 0.14),
    ]
    return sh_pts, body_pts, hi_pts


def _stamp_wrapped(img: Image.Image, stamp: Image.Image, cx: float, cy: float):
    px = int(round(cx - stamp.width / 2))
    py = int(round(cy - stamp.height / 2))
    W_img, H_img = img.size
    for ox in (-W_img, 0, W_img):
        for oy in (-H_img, 0, H_img):
            img.alpha_composite(stamp, (px + ox, py + oy))


def draw_lug(img: Image.Image, cx: float, cy: float, angle_deg: float, length: float, width: float):
    """Draw a single stamped metallic diamond-tread lug with bevel highlight and shadow."""
    ss = 4
    box = int(max(length, width) * 2.4) * ss
    layer = Image.new("RGBA", (box, box), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    sh, body, hi = _lug_polys(box / 2.0, angle_deg, length * ss * 0.5, width * ss * 0.5, ss)
    d.polygon(sh, fill=(4, 8, 14, 155))
    d.polygon(body, fill=(142, 164, 188, 120))
    d.polygon(hi, fill=(232, 246, 255, 198))
    layer = layer.filter(ImageFilter.GaussianBlur(radius=0.55))
    down = layer.resize((box // ss, box // ss), Image.Resampling.LANCZOS)
    _stamp_wrapped(img, down, cx, cy)


def draw_crossed_star_lug(img: Image.Image, cx: float, cy: float, length: float, width: float):
    """Draw two identical metallic diamond lugs crossing at 0° & 90° meeting in the center."""
    ss = 4
    box = int(max(length, width) * 2.4) * ss
    layer = Image.new("RGBA", (box, box), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    half = box / 2.0
    L = length * ss * 0.5
    W = width * ss * 0.5

    sh_h, body_h, hi_h = _lug_polys(half, 0.0, L, W, ss)
    sh_v, body_v, hi_v = _lug_polys(half, 90.0, L, W, ss)

    # Layer shadows first, then steel bodies, then specular highlights so the cross reads as one crisp stamped star
    d.polygon(sh_h, fill=(4, 8, 14, 155))
    d.polygon(sh_v, fill=(4, 8, 14, 155))
    d.polygon(body_h, fill=(142, 164, 188, 125))
    d.polygon(body_v, fill=(142, 164, 188, 125))
    d.polygon(hi_h, fill=(232, 246, 255, 200))
    d.polygon(hi_v, fill=(232, 246, 255, 200))

    layer = layer.filter(ImageFilter.GaussianBlur(radius=0.55))
    down = layer.resize((box // ss, box // ss), Image.Resampling.LANCZOS)
    _stamp_wrapped(img, down, cx, cy)


def build_diamond_tread_tile(size: int = 128) -> Image.Image:
    """Create a seamless 128x128 tile: alternating +/-45° lugs + crossed 0°/90° star lugs in every center gap."""
    tile = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    cells = 4
    step = size / cells

    # 1. Alternating +/-45° diagonal diamond lugs at cell centers
    diag_len = step * 0.56
    diag_wid = step * 0.21
    for gy in range(cells):
        for gx in range(cells):
            cx = (gx + 0.5) * step
            cy = (gy + 0.5) * step
            angle = 45.0 if (gx + gy) % 2 == 0 else -45.0
            draw_lug(tile, cx, cy, angle, diag_len, diag_wid)

    # 2. Crossed 0° + 90° star lugs right in the middle between every 4 diagonal lugs (seamless wrap!)
    star_len = step * 0.52
    star_wid = step * 0.18
    for gy in range(cells):
        for gx in range(cells):
            cx = gx * step
            cy = gy * step
            draw_crossed_star_lug(tile, cx, cy, star_len, star_wid)

    return tile


def save_preview(tile: Image.Image):
    """Save a side-by-side preview: enlarged 256x256 tile on light gray + 24px micro-tiled dark steel panel."""
    w, h = 540, 276
    canvas = Image.new("RGBA", (w, h), (16, 22, 31, 255))
    # Left half: crisp 256x256 closeup on pale steel so shape detail is obvious
    left = Image.new("RGBA", (256, 256), (236, 240, 246, 255))
    left.alpha_composite(tile.resize((256, 256), Image.Resampling.LANCZOS), (0, 0))
    canvas.alpha_composite(left, (10, 10))

    # Right half: tiled micro-scale (32px) over dark smoked glass
    right = Image.new("RGBA", (256, 256), (18, 25, 35, 255))
    micro = tile.resize((64, 64), Image.Resampling.LANCZOS)
    # Soften alpha slightly to match in-game subtle glass look
    r, g, b, a = micro.split()
    a = a.point(lambda p: int(p * 0.52))
    micro_soft = Image.merge("RGBA", (r, g, b, a))
    for y in range(0, 256, 64):
        for x in range(0, 256, 64):
            right.alpha_composite(micro_soft, (x, y))
    canvas.alpha_composite(right, (274, 10))
    canvas.save(PREVIEW_PATH)


def main():
    tile = build_diamond_tread_tile(128)
    out_path = OUT_DIR / "DiamondTreadTile.png"
    tile.save(out_path)
    save_preview(tile)
    print(f"Saved {out_path} ({tile.size[0]}x{tile.size[1]}) and preview {PREVIEW_PATH}")


if __name__ == "__main__":
    main()
