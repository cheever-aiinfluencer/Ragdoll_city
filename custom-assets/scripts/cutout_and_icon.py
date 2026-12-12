import argparse
import os
from collections import deque
import numpy as np
from PIL import Image


def chroma_or_white_cutout(
    src_path: str,
    dst_path: str,
    mode: str = "auto",
    icon_path: str | None = None,
    white_3d_path: str | None = None,
):
    img = Image.open(src_path).convert("RGBA")
    arr = np.array(img, dtype=np.int16)
    r, g, b, a = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2], arr[:, :, 3]
    h, w = r.shape

    # Sample corners to auto-detect transparent, green chroma, magenta chroma, or solid white background
    corners = np.array([arr[2, 2], arr[2, w - 3], arr[h - 3, 2], arr[h - 3, w - 3]])
    if mode == "auto":
        if np.mean(corners[:, 3]) < 50:
            mode = "alpha"
        elif np.mean(corners[:, 1] - np.maximum(corners[:, 0], corners[:, 2])) > 40:
            mode = "green"
        elif np.mean(np.minimum(corners[:, 0], corners[:, 2]) - corners[:, 1]) > 40:
            mode = "magenta"
        else:
            mode = "white"

    max_rb = np.maximum(r, b)
    green_excess = g - max_rb
    min_rb = np.minimum(r, b)
    magenta_excess = min_rb - g

    if mode == "alpha":
        clean_fg = a > 16
    elif mode == "green":
        # Strip both bright chroma green and darker green ground contact shadows under wheels/splitters
        is_bright_green = (g > 110) & (green_excess > 45)
        is_shadow_green = (g > 35) & (green_excess > 24) & (g > max_rb * 1.45)
        is_bg = is_bright_green | _border_flood(is_bright_green | is_shadow_green)
        fg = ~is_bg
        clean_fg = _keep_large_components(fg)
    elif mode == "magenta":
        is_bright_mag = (r > 110) & (b > 110) & (magenta_excess > 45)
        is_shadow_mag = (min_rb > 65) & (magenta_excess > 36) & (min_rb > g * 1.6)
        is_bg = is_bright_mag | _border_flood(is_bright_mag | is_shadow_mag)
        fg = ~is_bg
        clean_fg = _keep_large_components(fg)
    else:
        # Solid white background flood-fill from image borders (preserves white highlights inside object)
        is_near_white = (r > 236) & (g > 236) & (b > 236)
        bg = _border_flood(is_near_white)
        clean_fg = _keep_large_components(~bg)

    alpha = np.where(clean_fg, 255, 0).astype(np.uint8)
    pad_fg = np.pad(clean_fg, 1, mode="constant", constant_values=False)
    eroded = pad_fg[:-2, 1:-1] & pad_fg[2:, 1:-1] & pad_fg[1:-1, :-2] & pad_fg[1:-1, 2:] & clean_fg
    pad_er = np.pad(eroded, 1, mode="constant", constant_values=False)
    eroded2 = pad_er[:-2, 1:-1] & pad_er[2:, 1:-1] & pad_er[1:-1, :-2] & pad_er[1:-1, 2:] & eroded
    edge_ring = clean_fg & (~eroded2)

    out = arr.astype(np.uint8)
    if mode == "green":
        # Despill both outer rim and green studio bounce-light on neutral/dark materials (carbon, tires, metal)
        despill = (edge_ring & (g > max_rb)) | (clean_fg & (g > max_rb) & (max_rb < 140))
        out[:, :, 1] = np.where(despill, max_rb.astype(np.uint8), out[:, :, 1])
        rim1 = clean_fg & (~eroded) & (green_excess > 16)
        alpha = np.where(rim1, 128, alpha)
    elif mode == "magenta":
        # Remove magenta edge spill + purple studio bounce-light on dark/neutral materials, leaving cyan/blue untouched
        despill = (edge_ring & (magenta_excess > 12)) | (clean_fg & (magenta_excess > 10) & (g < 140) & (r < 170) & (b < 170))
        clamp_val = np.clip(g + 8, 0, 255).astype(np.uint8)
        out[:, :, 0] = np.where(despill & (r > clamp_val), clamp_val, out[:, :, 0])
        out[:, :, 2] = np.where(despill & (b > clamp_val), clamp_val, out[:, :, 2])
        rim1 = clean_fg & (~eroded) & (magenta_excess > 20)
        alpha = np.where(rim1, 128, alpha)
    out[:, :, 3] = alpha

    os.makedirs(os.path.dirname(os.path.abspath(dst_path)), exist_ok=True)
    res = Image.fromarray(out, mode="RGBA")
    res.save(dst_path, optimize=True)

    alpha0_cutout = int((alpha == 0).sum())
    total_px = h * w
    parts = [f"OK [{mode}]: {dst_path} ({w}x{h}, alpha==0: {alpha0_cutout}/{total_px} = {100.0 * alpha0_cutout / total_px:.1f}%)"]

    bbox = res.getbbox()
    if icon_path and bbox:
        os.makedirs(os.path.dirname(os.path.abspath(icon_path)), exist_ok=True)
        cropped = res.crop(bbox)
        cw, ch = cropped.size
        side = int(max(cw, ch) * 1.14)
        canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
        canvas.paste(cropped, ((side - cw) // 2, (side - ch) // 2), cropped)
        icon = canvas.resize((256, 256), Image.Resampling.LANCZOS)
        icon.save(icon_path, optimize=True)
        icon_a = np.array(icon)[:, :, 3]
        a0_i = int((icon_a == 0).sum())
        parts.append(f"icon: {icon_path} (256x256 RGBA, alpha==0: {a0_i}/65536 = {100.0 * a0_i / 65536:.1f}%)")

    if white_3d_path and bbox:
        os.makedirs(os.path.dirname(os.path.abspath(white_3d_path)), exist_ok=True)
        cropped = res.crop(bbox)
        cw, ch = cropped.size
        side = int(max(cw, ch) * 1.12)
        rgba_canvas = Image.new("RGBA", (side, side), (255, 255, 255, 255))
        rgba_canvas.paste(cropped, ((side - cw) // 2, (side - ch) // 2), cropped)
        white_3d = rgba_canvas.convert("RGB").resize((1024, 1024), Image.Resampling.LANCZOS)
        white_3d.save(white_3d_path, optimize=True)
        parts.append(f"3d-white: {white_3d_path} (1024x1024 RGB #FFFFFF)")

    print(" | ".join(parts))


def _border_flood(mask: np.ndarray) -> np.ndarray:
    h, w = mask.shape
    bg = np.zeros((h, w), dtype=np.bool_)
    q = deque()
    for x in range(w):
        if mask[0, x]:
            bg[0, x] = True
            q.append((0, x))
        if mask[h - 1, x] and not bg[h - 1, x]:
            bg[h - 1, x] = True
            q.append((h - 1, x))
    for y in range(h):
        if mask[y, 0] and not bg[y, 0]:
            bg[y, 0] = True
            q.append((y, 0))
        if mask[y, w - 1] and not bg[y, w - 1]:
            bg[y, w - 1] = True
            q.append((y, w - 1))
    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and not bg[ny, nx]:
                bg[ny, nx] = True
                q.append((ny, nx))
    return bg


def _keep_large_components(fg: np.ndarray) -> np.ndarray:
    h, w = fg.shape
    min_pixels = int(h * w * 0.003)
    try:
        from scipy import ndimage
        labeled, _ = ndimage.label(fg)
        counts = np.bincount(labeled.ravel())
        keep = counts >= min_pixels
        keep[0] = False
        return keep[labeled]
    except Exception:
        small = fg[::2, ::2]
        sh, sw = small.shape
        vis = np.zeros((sh, sw), dtype=np.bool_)
        keep_small = np.zeros((sh, sw), dtype=np.bool_)
        min_small = max(16, min_pixels // 4)
        for y in range(sh):
            row = small[y]
            for x in range(sw):
                if row[x] and not vis[y, x]:
                    q = deque([(y, x)])
                    vis[y, x] = True
                    pts = []
                    while q:
                        cy, cx = q.popleft()
                        pts.append((cy, cx))
                        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
                            if 0 <= ny < sh and 0 <= nx < sw and small[ny, nx] and not vis[ny, nx]:
                                vis[ny, nx] = True
                                q.append((ny, nx))
                    if len(pts) >= min_small:
                        for py, px in pts:
                            keep_small[py, px] = True
        up = np.repeat(np.repeat(keep_small, 2, axis=0), 2, axis=1)[:h, :w]
        pad = np.pad(up, 1, mode="constant", constant_values=False)
        dil = pad[:-2, 1:-1] | pad[2:, 1:-1] | pad[1:-1, :-2] | pad[1:-1, 2:] | up
        return fg & dil


if __name__ == "__main__":
    p = argparse.ArgumentParser(description="Chroma/white cutout + 256x256 Roblox UI icon + 1024x1024 white 3D concept exporter")
    p.add_argument("src", help="Input PNG/JPG path")
    p.add_argument("dst", help="Output transparent PNG path")
    p.add_argument("--mode", choices=["auto", "green", "magenta", "white", "alpha"], default="auto")
    p.add_argument("--icon", default=None, help="Optional 256x256 transparent UI icon output path")
    p.add_argument("--white-3d", dest="white_3d", default=None, help="Optional 1024x1024 solid #FFFFFF white background 3D-concept output path")
    args = p.parse_args()
    chroma_or_white_cutout(args.src, args.dst, args.mode, args.icon, args.white_3d)
