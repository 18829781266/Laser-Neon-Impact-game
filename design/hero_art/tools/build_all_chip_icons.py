# -*- coding: utf-8 -*-
"""
Build all 40 high-density 128x128 transparent cyberpunk neon pixel-art icons
for Laser-Neon-Impact-game weapon/upgrade cards:
  1. Re-extract the 16 new card illustrations from the two uploaded 4x2 JPG sheets
     using flood-fill exterior detection + color-unmixing soft-alpha glow (zero black blobs, zero card border).
  2. Build 24 matching 128x128 neon pixel-art icons for the original 12 Ryan + 12 Hoshino cards,
     combining crisp existing pixel sprites with high-contrast 64x64->128x128 NEAREST pixel artwork
     and matching cyan/magenta/gold neon glow outlines.
  3. Export a dual-background QA preview sheet (dark card bg + light alpha check bg).
"""
from __future__ import annotations

import math
import os
from pathlib import Path
from typing import Tuple

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

ROOT = Path(r"C:\Users\admin\.gemini\antigravity\scratch\Laser-Neon-Impact-game")
OUT_DIR = ROOT / "assets" / "ui" / "chip_icons"
QA_PATH = Path(
    r"C:\Users\admin\.gemini\antigravity\brain\b8b49936-d29d-422f-84b9-97acf342ad4c\all_40_weapon_cards_icons_preview.png"
)

HOSHINO_SHEET = Path(
    r"C:/Users/admin/.gemini/antigravity/brain/b8b49936-d29d-422f-84b9-97acf342ad4c/.user_uploaded/media_1797933748320_70d9f15c.jpg"
)
RYAN_SHEET = Path(
    r"C:/Users/admin/.gemini/antigravity/brain/b8b49936-d29d-422f-84b9-97acf342ad4c/.user_uploaded/media_1797933756547_d27d40ac.jpg"
)

# Card order matches the 4x2 grids left-to-right, top-to-bottom.
HOSHINO_NEW_IDS = [
    ["hoshino_drone_swarm", "hoshino_scatter_shotgun", "hoshino_weakpoint_scope", "hoshino_charge_railgun"],
    ["hoshino_mothership_swarm", "hoshino_acid_rounds", "hoshino_chrono_circuit", "hoshino_orbital_beacon"],
]
RYAN_NEW_IDS = [
    ["ryan_twin_crimson_vortex", "ryan_abyss_wave_breach", "ryan_soul_judgment_pillar", "ryan_triple_afterimage"],
    ["ryan_thorn_blood_pact", "ryan_gravity_collapse", "ryan_thunder_counter_flash", "ryan_frostfire_blades"],
]

# Tight inner crop bounds strictly inside the outer neon card frames & corner ticks.
HOSHINO_COLS = [(34, 236), (284, 488), (536, 740), (787, 989)]
HOSHINO_ROWS = [(164, 472), (546, 858)]
RYAN_COLS = [(30, 234), (283, 489), (534, 740), (786, 992)]
RYAN_ROWS = [(58, 456), (558, 962)]


def strip_border_components(mask: np.ndarray, margin: int = 12) -> np.ndarray:
    """Remove thin neon frame remnants and corner bracket ticks."""
    labeled, n = ndimage.label(mask)
    if n == 0:
        return mask
    h, w = mask.shape
    keep = mask.copy()
    for cid in range(1, n + 1):
        ys, xs = np.where(labeled == cid)
        if ys.size == 0:
            continue
        touches_edge = (
            ys.min() <= 4 or ys.max() >= h - 5 or xs.min() <= 4 or xs.max() >= w - 5
        )
        if not touches_edge:
            continue
        bw = xs.max() - xs.min() + 1
        bh = ys.max() - ys.min() + 1
        # Thin strips hugging an edge or small corner bracket ticks are leftover card frame lines.
        if (ys.max() <= margin) or (ys.min() >= h - 1 - margin) or (xs.max() <= margin) or (xs.min() >= w - 1 - margin):
            keep[labeled == cid] = False
        elif (bh <= 14 and bw >= 20) or (bw <= 14 and bh >= 20):
            keep[labeled == cid] = False
        elif ys.size < 260 and ((xs.min() <= 24 and ys.min() <= 24) or (xs.max() >= w - 25 and ys.min() <= 24) or (xs.min() <= 24 and ys.max() >= h - 25) or (xs.max() >= w - 25 and ys.max() >= h - 25)):
            keep[labeled == cid] = False
    return keep


def extract_sheet_icon(cell_rgb: np.ndarray, target_size: int = 128, fill_ratio: float = 0.91, bg_peak_cut: float = 28.0) -> Image.Image:
    """Color-unmix dark navy/black background with flood-fill interior protection."""
    rgb = cell_rgb.astype(np.float32)
    h, w, _ = rgb.shape

    # Zero out tiny outer corner triangles where frame ticks sometimes hide.
    yy, xx = np.ogrid[:h, :w]
    corner_clear = (
        ((xx + yy) < 18)
        | (((w - 1 - xx) + yy) < 18)
        | ((xx + (h - 1 - yy)) < 18)
        | (((w - 1 - xx) + (h - 1 - yy)) < 18)
    )

    # Estimate local dark background from outer border strip (20th percentile).
    border_pixels = np.concatenate(
        [
            rgb[:10, :, :].reshape(-1, 3),
            rgb[-10:, :, :].reshape(-1, 3),
            rgb[:, :10, :].reshape(-1, 3),
            rgb[:, -10:, :].reshape(-1, 3),
        ],
        axis=0,
    )
    bg = np.percentile(border_pixels, 20, axis=0)
    bg = np.clip(bg, 0.0, 28.0)

    diff = np.maximum(0.0, rgb - bg[None, None, :])
    diff[corner_clear] = 0.0
    peak = diff.max(axis=2)
    chroma = peak - diff.min(axis=2)

    # Clear residual frame pixels in the outermost rim if they are bright thin lines.
    rim_mask = peak > 24.0
    rim_clean = strip_border_components(rim_mask, margin=10)
    diff[~rim_clean & rim_mask] = 0.0
    peak = diff.max(axis=2)
    chroma = peak - diff.min(axis=2)

    # Exterior low-energy region reachable from image border (also eats dim navy clouds).
    is_bg_cand = (peak < bg_peak_cut) | ((peak < 46.0) & (chroma < 26.0))
    seed = np.zeros((h, w), dtype=bool)
    seed[0, :] = is_bg_cand[0, :]
    seed[-1, :] = is_bg_cand[-1, :]
    seed[:, 0] = is_bg_cand[:, 0]
    seed[:, -1] = is_bg_cand[:, -1]
    exterior_bg = ndimage.binary_propagation(seed, mask=is_bg_cand)

    # Strong foreground mask, closed slightly so dark armor/ninja/gun handles stay solid.
    strong_fg = peak >= 50.0
    strong_closed = ndimage.binary_closing(strong_fg, structure=np.ones((7, 7)))
    solid_body = ndimage.binary_fill_holes(strong_closed) & (~exterior_bg)

    # Soft-alpha falloff on exterior neon glow pixels; unmix color to eliminate black halos!
    alpha = np.zeros((h, w), dtype=np.float32)
    alpha[~exterior_bg] = 1.0
    alpha[solid_body] = 1.0

    glow_band = exterior_bg & (peak >= 16.0)
    edge_zone = ndimage.binary_dilation(exterior_bg, iterations=3) & (~exterior_bg) & (peak < 42.0)
    soft_alpha = np.clip((peak - 16.0) / 58.0, 0.0, 1.0) ** 0.90
    alpha = np.where(glow_band, soft_alpha, alpha)
    alpha = np.where(edge_zone, np.maximum(soft_alpha, (peak / 46.0) ** 0.95), alpha)

    # Remove tiny isolated dust specks (< 28 px) and dim wispy corner debris.
    nz = alpha > 0.16
    lbl, cnt = ndimage.label(nz)
    if cnt > 0:
        sizes = ndimage.sum(nz, lbl, range(1, cnt + 1))
        for idx, sz in enumerate(sizes, start=1):
            if sz < 28:
                alpha[lbl == idx] = 0.0

    # Unmix color on semi-transparent glow pixels so edges glow pure neon instead of muddy black.
    denom = np.maximum(alpha, 0.24)
    unmixed = np.clip(diff / denom[:, :, None], 0.0, 255.0)
    out_rgb = np.where(alpha[:, :, None] < 0.96, unmixed, rgb)
    out_rgb = np.clip(out_rgb, 0.0, 255.0)

    alpha = np.where(alpha < 0.06, 0.0, alpha)
    out_rgb = np.where(alpha[:, :, None] <= 0.0, 0.0, out_rgb)

    rgba = np.dstack([out_rgb, alpha * 255.0]).astype(np.uint8)
    img = Image.fromarray(rgba, mode="RGBA")

    # Tight bbox on visible pixels (alpha >= 28).
    vis = rgba[:, :, 3] >= 28
    ys, xs = np.where(vis)
    if ys.size == 0:
        return Image.new("RGBA", (target_size, target_size), (0, 0, 0, 0))
    pad = 2
    y0 = max(0, int(ys.min()) - pad)
    y1 = min(h, int(ys.max()) + 1 + pad)
    x0 = max(0, int(xs.min()) - pad)
    x1 = min(w, int(xs.max()) + 1 + pad)
    cropped = img.crop((x0, y0, x1, y1))

    # Scale preserving aspect ratio to fill ~90% of 128x128 canvas.
    max_dim = int(round(target_size * fill_ratio))
    cw, ch = cropped.size
    sc = min(max_dim / max(1, cw), max_dim / max(1, ch))
    nw = max(1, int(round(cw * sc)))
    nh = max(1, int(round(ch * sc)))
    # Crisp Lanczos downscale with slight pixel quantization flavor, clean alpha.
    resized = cropped.resize((nw, nh), Image.Resampling.LANCZOS)

    canvas = Image.new("RGBA", (target_size, target_size), (0, 0, 0, 0))
    ox = (target_size - nw) // 2
    oy = (target_size - nh) // 2
    canvas.alpha_composite(resized, (ox, oy))

    # Final corner sanity clean (ensure 0 alpha at strict image corners).
    arr = np.array(canvas)
    arr[0:2, 0:2, 3] = 0
    arr[0:2, -2:, 3] = 0
    arr[-2:, 0:2, 3] = 0
    arr[-2:, -2:, 3] = 0
    # Zero RGB where alpha == 0.
    arr[arr[:, :, 3] == 0] = 0
    return Image.fromarray(arr, mode="RGBA")


def add_neon_glow(img: Image.Image, glow_color: Tuple[int, int, int], radius: float = 3.2, intensity: float = 0.85) -> Image.Image:
    """Add a clean outer neon glow halo + crisp 1px pixel rim behind an RGBA icon."""
    arr = np.array(img)
    alpha = arr[:, :, 3].astype(np.float32) / 255.0

    # Soft outer blur glow
    a_img = Image.fromarray((alpha * 255.0).astype(np.uint8), mode="L")
    blur_wide = np.array(a_img.filter(ImageFilter.GaussianBlur(radius=radius * 1.4)), dtype=np.float32) / 255.0
    blur_tight = np.array(a_img.filter(ImageFilter.GaussianBlur(radius=radius * 0.55)), dtype=np.float32) / 255.0
    glow_a = np.clip((blur_wide * 0.55 + blur_tight * 0.72) * intensity, 0.0, 1.0)

    # Dark crisp 1px outline around solid silhouette for readability on both dark and light BGs
    solid = alpha > 0.35
    dil = ndimage.binary_dilation(solid, iterations=1)
    outline_mask = dil & (~solid)

    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    glow_layer = np.zeros((img.size[1], img.size[0], 4), dtype=np.uint8)
    glow_layer[:, :, 0] = glow_color[0]
    glow_layer[:, :, 1] = glow_color[1]
    glow_layer[:, :, 2] = glow_color[2]
    glow_layer[:, :, 3] = (glow_a * 255.0).astype(np.uint8)
    out.alpha_composite(Image.fromarray(glow_layer, "RGBA"))

    ol_layer = np.zeros((img.size[1], img.size[0], 4), dtype=np.uint8)
    ol_layer[outline_mask, 0] = 10
    ol_layer[outline_mask, 1] = 14
    ol_layer[outline_mask, 2] = 28
    ol_layer[outline_mask, 3] = 225
    out.alpha_composite(Image.fromarray(ol_layer, "RGBA"))

    out.alpha_composite(img)
    return out


def fit_sprite(path: Path, box_w: int, box_h: int, crop_box=None, flip_x: bool = False) -> Image.Image:
    im = Image.open(path).convert("RGBA")
    if crop_box is not None:
        im = im.crop(crop_box)
    if flip_x:
        im = im.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    arr = np.array(im)
    ys, xs = np.where(arr[:, :, 3] > 24)
    if ys.size > 0:
        im = im.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))
    cw, ch = im.size
    sc = min(box_w / max(1, cw), box_h / max(1, ch))
    nw = max(1, int(round(cw * sc)))
    nh = max(1, int(round(ch * sc)))
    return im.resize((nw, nh), Image.Resampling.NEAREST)


def finalize_pixel_icon(im64: Image.Image, glow_color: Tuple[int, int, int], fill_ratio: float = 0.88) -> Image.Image:
    """Scale 64x64 pixel canvas to 128x128 NEAREST centered with neon halo."""
    arr = np.array(im64)
    ys, xs = np.where(arr[:, :, 3] > 20)
    if ys.size > 0:
        crop = im64.crop((max(0, int(xs.min()) - 1), max(0, int(ys.min()) - 1), min(im64.width, int(xs.max()) + 2), min(im64.height, int(ys.max()) + 2)))
    else:
        crop = im64
    # Render crisp pixel grid onto 128x128 using NEAREST
    max_dim = int(round(128 * fill_ratio))
    cw, ch = crop.size
    sc = min(max_dim / max(1, cw), max_dim / max(1, ch))
    nw = max(1, int(round(cw * sc)))
    nh = max(1, int(round(ch * sc)))
    up = crop.resize((nw, nh), Image.Resampling.NEAREST)
    base = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    base.alpha_composite(up, ((128 - nw) // 2, (128 - nh) // 2))
    glowed = add_neon_glow(base, glow_color, radius=2.8, intensity=0.80)
    arr2 = np.array(glowed)
    arr2[0:2, 0:2, 3] = 0
    arr2[0:2, -2:, 3] = 0
    arr2[-2:, 0:2, 3] = 0
    arr2[-2:, -2:, 3] = 0
    arr2[arr2[:, :, 3] == 0] = 0
    return Image.fromarray(arr2, "RGBA")


def px_canvas() -> Tuple[Image.Image, ImageDraw.ImageDraw]:
    im = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def draw_star(d: ImageDraw.ImageDraw, cx: float, cy: float, r: float, col, core=(255, 255, 255, 255)):
    pts = []
    for i in range(8):
        a = i * math.pi / 4.0
        rad = r if i % 2 == 0 else r * 0.34
        pts.append((cx + math.cos(a) * rad, cy + math.sin(a) * rad))
    d.polygon(pts, fill=col)
    if r >= 4:
        d.rectangle([cx - 1, cy - 1, cx + 1, cy + 1], fill=core)


def draw_katana(d: ImageDraw.ImageDraw, p0: Tuple[float, float], p1: Tuple[float, float], edge_col, blade_col=(235, 245, 255, 255), hilt_col=(36, 20, 48, 255), wrap_col=(255, 62, 130, 255), tsuba_col=(255, 210, 72, 255)):
    x0, y0 = p0
    x1, y1 = p1
    dx, dy = x1 - x0, y1 - y0
    L = max(1e-3, math.hypot(dx, dy))
    ux, uy = dx / L, dy / L
    nx, ny = -uy, ux
    # Hilt (first 26% of vector)
    hx, hy = x0 + ux * (L * 0.24), y0 + uy * (L * 0.24)
    d.line([(x0, y0), (hx, hy)], fill=hilt_col, width=4)
    for t in [0.06, 0.12, 0.18]:
        wx, wy = x0 + ux * (L * t), y0 + uy * (L * t)
        d.rectangle([wx - 1, wy - 1, wx + 1, wy + 1], fill=wrap_col)
    # Tsuba guard
    d.line([(hx - nx * 5, hy - ny * 5), (hx + nx * 5, hy + ny * 5)], fill=tsuba_col, width=3)
    # Blade glow + steel core
    d.line([(hx, hy), (x1, y1)], fill=edge_col, width=5)
    d.line([(hx, hy), (x1, y1)], fill=blade_col, width=2)
    # Sharp tip pixel
    d.line([(x1, y1), (x1 + ux * 3, y1 + uy * 3)], fill=(255, 255, 255, 255), width=1)


def draw_missile(d: ImageDraw.ImageDraw, cx: float, cy: float, angle_deg: float, body_col=(218, 232, 252, 255), head_col=(255, 58, 152, 255), flame_col=(255, 160, 48, 255), length: float = 16.0):
    ang = math.radians(angle_deg)
    ux, uy = math.cos(ang), math.sin(ang)
    nx, ny = -uy, ux
    tail = (cx - ux * length * 0.5, cy - uy * length * 0.5)
    nose = (cx + ux * length * 0.5, cy + uy * length * 0.5)
    fl = (tail[0] - ux * 7, tail[1] - uy * 7)
    d.polygon([fl, (tail[0] + nx * 2.5, tail[1] + ny * 2.5), (tail[0] - nx * 2.5, tail[1] - ny * 2.5)], fill=flame_col)
    d.line([tail, nose], fill=body_col, width=4)
    # Nose cone
    d.polygon([
        (nose[0] + ux * 4, nose[1] + uy * 4),
        (nose[0] - ux * 2 + nx * 2.8, nose[1] - uy * 2 + ny * 2.8),
        (nose[0] - ux * 2 - nx * 2.8, nose[1] - uy * 2 - ny * 2.8),
    ], fill=head_col)
    # Fins
    for s in (-1, 1):
        d.line([(tail[0] + ux * 2, tail[1] + uy * 2), (tail[0] - ux * 2 + nx * 4.5 * s, tail[1] - uy * 2 + ny * 4.5 * s)], fill=head_col, width=2)


def draw_hex(d: ImageDraw.ImageDraw, cx: float, cy: float, r: float, fill=None, outline=None, width: int = 2, rot_deg: float = -30.0):
    pts = []
    for i in range(6):
        a = math.radians(rot_deg + i * 60.0)
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    if fill is not None:
        d.polygon(pts, fill=fill)
    if outline is not None:
        d.line(pts + [pts[0]], fill=outline, width=width)


def build_original_24() -> dict[str, Image.Image]:
    out: dict[str, Image.Image] = {}

    # ================= HOSHINO ORIGINAL 12 =================
    # 1. hoshino_orbit_drone (uses real wingman_drone.png + 3 pink-tipped missiles!)
    im, d = px_canvas()
    # Curved missile trails from belly
    for idx, pts in enumerate([
        [(30, 38), (38, 43), (47, 45), (56, 40)],
        [(28, 39), (34, 49), (44, 54), (55, 52)],
        [(31, 36), (40, 36), (49, 32), (57, 26)],
    ]):
        d.line(pts, fill=(255, 110, 200, 170), width=2)
        d.line(pts, fill=(255, 240, 250, 210), width=1)
    drone = fit_sprite(ROOT / "assets/sprites/hoshino/wingman_drone.png", 48, 38)
    im.alpha_composite(drone, (4, 6))
    draw_missile(d, 50, 29, -28, head_col=(255, 52, 168, 255), flame_col=(255, 196, 245, 255), length=10)
    draw_missile(d, 52, 42, -10, head_col=(255, 52, 168, 255), flame_col=(255, 196, 245, 255), length=10)
    draw_missile(d, 49, 53, 8, head_col=(255, 52, 168, 255), flame_col=(255, 196, 245, 255), length=10)
    out["hoshino_orbit_drone"] = finalize_pixel_icon(im, (255, 64, 182))

    # 2. hoshino_emp_cluster (3 fanned EMP grenades from real strip + lightning)
    im, d = px_canvas()
    d.arc([4, 8, 60, 52], 195, 345, fill=(24, 240, 255, 220), width=2)
    g0 = fit_sprite(ROOT / "assets/sprites/vfx/emp_grenade_strip.png", 30, 30, crop_box=(0, 0, 128, 128))
    g1 = fit_sprite(ROOT / "assets/sprites/vfx/emp_grenade_strip.png", 36, 36, crop_box=(640, 0, 768, 128))
    im.alpha_composite(g0, (1, 22))
    im.alpha_composite(g0, (33, 22))
    im.alpha_composite(g1, (14, 12))
    d.line([(16, 20), (24, 11), (20, 4)], fill=(120, 250, 255, 255), width=2)
    d.line([(48, 20), (40, 11), (45, 4)], fill=(255, 92, 210, 255), width=2)
    d.line([(32, 46), (25, 54), (35, 57), (29, 62)], fill=(42, 248, 255, 255), width=2)
    out["hoshino_emp_cluster"] = finalize_pixel_icon(im, (24, 236, 255))

    # 3. hoshino_heavy_arsenal (supply crate + twin glowing thermal rockets & crisp flame bursts)
    im, d = px_canvas()
    crate = fit_sprite(ROOT / "assets/sprites/props/supply_crate.png", 36, 36)
    im.alpha_composite(crate, (3, 24))
    draw_star(d, 38, 14, 8, (255, 118, 28, 230), (255, 238, 120, 255))
    draw_star(d, 48, 34, 6, (255, 78, 24, 220), (255, 220, 88, 255))
    draw_missile(d, 39, 19, -35, body_col=(240, 244, 252, 255), head_col=(255, 64, 28, 255), flame_col=(255, 224, 64, 255), length=22)
    draw_missile(d, 47, 35, -22, body_col=(240, 244, 252, 255), head_col=(255, 128, 28, 255), flame_col=(255, 240, 110, 255), length=18)
    draw_star(d, 16, 15, 5.5, (255, 216, 64, 255))
    out["hoshino_heavy_arsenal"] = finalize_pixel_icon(im, (255, 138, 36))

    # 4. hoshino_cannon_overclock (ancient cannon sprite + gold/cyan super laser beam)
    im, d = px_canvas()
    # Energy beam shooting top-right
    d.line([(28, 31), (62, 13)], fill=(28, 238, 255, 255), width=12)
    d.line([(28, 31), (62, 13)], fill=(255, 212, 64, 255), width=7)
    d.line([(28, 31), (62, 13)], fill=(255, 255, 255, 255), width=3)
    cannon = fit_sprite(ROOT / "assets/sprites/hoshino_forge/ancient_cannon.png", 54, 24)
    cannon = cannon.rotate(26, resample=Image.Resampling.NEAREST, expand=True)
    im.alpha_composite(cannon, (1, 16))
    draw_star(d, 43, 22, 10, (255, 214, 58, 255))
    draw_star(d, 55, 15, 5, (72, 248, 255, 255))
    d.ellipse([20, 44, 44, 58], outline=(38, 245, 255, 235), width=2)
    draw_hex(d, 32, 51, 5.5, fill=(255, 220, 82, 255))
    out["hoshino_cannon_overclock"] = finalize_pixel_icon(im, (255, 204, 46))

    # 5. hoshino_prism_split (neon prism splitting 1 cyan ray into 3 beams)
    im, d = px_canvas()
    # Input beam
    d.line([(2, 32), (24, 32)], fill=(24, 242, 255, 255), width=6)
    d.line([(2, 32), (24, 32)], fill=(255, 255, 255, 255), width=2)
    # 3 split output beams
    for ty, col in [(10, (255, 68, 210, 255)), (32, (28, 248, 255, 255)), (54, (255, 214, 68, 255))]:
        d.line([(36, 32), (61, ty)], fill=col, width=5)
        d.line([(36, 32), (61, ty)], fill=(255, 255, 255, 255), width=2)
        draw_star(d, 58, ty, 4.5, col)
    # Diamond glass prism
    prism = [(30, 12), (44, 32), (30, 52), (16, 32)]
    d.polygon(prism, fill=(14, 38, 72, 245))
    d.polygon([(30, 12), (44, 32), (30, 32)], fill=(48, 228, 255, 190))
    d.polygon([(30, 32), (44, 32), (30, 52)], fill=(238, 72, 210, 175))
    d.line(prism + [prism[0]], fill=(180, 252, 255, 255), width=2)
    d.line([(30, 12), (30, 52)], fill=(255, 255, 255, 180), width=1)
    out["hoshino_prism_split"] = finalize_pixel_icon(im, (24, 242, 255))

    # 6. hoshino_micro_missiles (hex shoulder pod launching 2 curving missiles)
    im, d = px_canvas()
    # Arc smoke trails
    d.arc([-6, 8, 52, 54], 270, 360, fill=(255, 186, 110, 200), width=2)
    d.arc([2, 16, 56, 62], 260, 355, fill=(255, 110, 186, 200), width=2)
    # Hex pod body
    draw_hex(d, 20, 42, 15, fill=(32, 42, 72, 255), outline=(255, 148, 42, 255), width=2)
    for lx, ly in [(15, 37), (25, 37), (12, 43), (20, 43), (28, 43), (15, 49), (25, 49)]:
        d.ellipse([lx - 2.5, ly - 2.5, lx + 2.5, ly + 2.5], fill=(12, 18, 32, 255), outline=(255, 210, 96, 255))
        d.rectangle([lx - 1, ly - 1, lx + 1, ly + 1], fill=(255, 78, 48, 255))
    draw_missile(d, 44, 15, -24, head_col=(255, 92, 34, 255), flame_col=(255, 232, 84, 255), length=15)
    draw_missile(d, 48, 34, -8, head_col=(255, 58, 162, 255), flame_col=(255, 198, 72, 255), length=14)
    out["hoshino_micro_missiles"] = finalize_pixel_icon(im, (255, 146, 42))

    # 7. hoshino_arc_conductor (high-voltage Tesla core with cyan/purple chain lightning)
    im, d = px_canvas()
    # Coil ring
    draw_hex(d, 32, 32, 18, fill=(14, 26, 54, 255), outline=(24, 238, 255, 255), width=2, rot_deg=0)
    # Chain lightning bolts shooting outward
    bolts = [
        [(32, 32), (22, 18), (12, 18), (6, 6)],
        [(32, 32), (44, 18), (52, 20), (59, 9)],
        [(32, 32), (18, 42), (12, 52), (5, 56)],
        [(32, 32), (46, 44), (54, 42), (59, 55)],
    ]
    for idx, b in enumerate(bolts):
        c = (28, 248, 255, 255) if idx % 2 == 0 else (218, 88, 255, 255)
        d.line(b, fill=c, width=4)
        d.line(b, fill=(255, 255, 255, 255), width=2)
    # Glowing core bolt icon
    d.ellipse([22, 22, 42, 42], fill=(22, 220, 255, 240), outline=(255, 255, 255, 255), width=2)
    d.polygon([(35, 20), (25, 34), (32, 34), (29, 44), (40, 30), (33, 30)], fill=(255, 248, 128, 255))
    out["hoshino_arc_conductor"] = finalize_pixel_icon(im, (30, 242, 255))

    # 8. hoshino_rail_piercer (glowing piercing round shattering a blue riot shield)
    im, d = px_canvas()
    # Shattered riot shield
    shield_l = [(28, 8), (38, 12), (40, 29), (29, 28)]
    shield_r = [(30, 36), (40, 34), (38, 52), (28, 56)]
    d.polygon(shield_l, fill=(24, 124, 210, 230), outline=(140, 242, 255, 255))
    d.polygon(shield_r, fill=(24, 124, 210, 230), outline=(140, 242, 255, 255))
    # Floating shards
    for sx, sy in [(44, 18), (47, 25), (43, 44), (48, 39)]:
        d.polygon([(sx, sy - 3), (sx + 4, sy), (sx + 1, sy + 3)], fill=(110, 246, 255, 255))
    # Hyper-velocity rail beam & piercing slug
    d.line([(2, 32), (60, 32)], fill=(38, 244, 255, 255), width=7)
    d.line([(2, 32), (60, 32)], fill=(255, 255, 255, 255), width=3)
    d.polygon([(62, 32), (46, 24), (49, 32), (46, 40)], fill=(255, 255, 255, 255))
    d.line([(46, 24), (62, 32), (46, 40)], fill=(38, 244, 255, 255), width=2)
    draw_star(d, 34, 32, 9, (255, 255, 255, 235))
    out["hoshino_rail_piercer"] = finalize_pixel_icon(im, (42, 248, 255))

    # 9. hoshino_cryo_rounds (frost snowflake crystal exploding from cryo bullet)
    im, d = px_canvas()
    # Hexagonal ice burst
    for i in range(6):
        a = math.radians(i * 60.0)
        ex, ey = 32 + math.cos(a) * 24, 32 + math.sin(a) * 24
        d.line([(32, 32), (ex, ey)], fill=(72, 224, 255, 255), width=4)
        d.line([(32, 32), (ex, ey)], fill=(224, 252, 255, 255), width=2)
        bx, by = 32 + math.cos(a) * 15, 32 + math.sin(a) * 15
        for sa in (-0.85, 0.85):
            d.line([(bx, by), (bx + math.cos(a + sa) * 7, by + math.sin(a + sa) * 7)], fill=(168, 244, 255, 255), width=2)
    draw_hex(d, 32, 32, 11, fill=(24, 152, 238, 255), outline=(230, 252, 255, 255), width=2)
    draw_hex(d, 32, 32, 5, fill=(255, 255, 255, 255))
    # Floating ice shards
    for sx, sy in [(11, 14), (53, 14), (10, 49), (54, 48)]:
        d.polygon([(sx, sy - 4), (sx + 3, sy), (sx, sy + 4), (sx - 3, sy)], fill=(158, 242, 255, 255))
    out["hoshino_cryo_rounds"] = finalize_pixel_icon(im, (96, 236, 255))

    # 10. hoshino_dash_mines (triple-jump chevrons + real emp_box mine)
    im, d = px_canvas()
    # Triple dash wing chevrons in magenta/cyan
    for i, (cx, col) in enumerate([(12, (168, 72, 255, 200)), (23, (255, 62, 198, 230)), (34, (40, 242, 255, 255))]):
        pts = [(cx - 5, 11), (cx + 4, 20), (cx - 5, 29)]
        d.line(pts, fill=col, width=4)
        d.line(pts, fill=(255, 255, 255, 220), width=1)
    # Two mines (one real sprite + glowing dome)
    m_spr = fit_sprite(ROOT / "assets/sprites/props/emp_box.png", 24, 26)
    im.alpha_composite(m_spr, (35, 30))
    # Glowing foreground proximity mine
    d.ellipse([10, 40, 34, 56], fill=(34, 28, 62, 255), outline=(255, 64, 214, 255), width=2)
    d.ellipse([16, 42, 28, 50], fill=(255, 62, 188, 255))
    d.rectangle([20, 44, 24, 47], fill=(255, 255, 255, 255))
    d.arc([8, 34, 36, 58], 200, 340, fill=(255, 112, 230, 235), width=2)
    out["hoshino_dash_mines"] = finalize_pixel_icon(im, (238, 74, 255))

    # 11. hoshino_quick_magazine (golden quantum drum mag + circular speed arrow)
    im, d = px_canvas()
    # Reload speed ring
    d.arc([5, 5, 59, 59], -45, 245, fill=(38, 244, 255, 255), width=4)
    d.polygon([(55, 14), (44, 14), (53, 24)], fill=(38, 244, 255, 255))
    # Golden drum magazine body
    d.ellipse([14, 16, 50, 52], fill=(32, 36, 58, 255), outline=(255, 206, 52, 255), width=3)
    d.ellipse([24, 26, 40, 42], fill=(14, 22, 40, 255), outline=(255, 240, 128, 255), width=2)
    # 6 bright crit rounds arranged around the drum
    for i in range(6):
        a = math.radians(i * 60.0 - 90.0)
        bx, by = 32 + math.cos(a) * 13, 34 + math.sin(a) * 13
        d.ellipse([bx - 3.5, by - 3.5, bx + 3.5, by + 3.5], fill=(255, 212, 54, 255), outline=(255, 255, 210, 255))
    d.rectangle([29, 7, 35, 17], fill=(255, 206, 52, 255), outline=(255, 255, 220, 255))
    draw_star(d, 32, 34, 5, (48, 248, 255, 255))
    out["hoshino_quick_magazine"] = finalize_pixel_icon(im, (255, 212, 54))

    # 12. hoshino_nano_barrier (emerald-cyan honeycomb shield dome + medical cross core)
    im, d = px_canvas()
    # Hex shield silhouette
    pts = [(32, 5), (54, 15), (51, 41), (32, 59), (13, 41), (10, 15)]
    d.polygon(pts, fill=(10, 62, 68, 240))
    d.polygon([(32, 9), (49, 17), (47, 39), (32, 54), (17, 39), (15, 17)], fill=(18, 126, 118, 230))
    # Subtle inner hex cells
    draw_hex(d, 32, 31, 13, fill=(28, 198, 158, 165), outline=(140, 255, 220, 220), width=1)
    d.line(pts + [pts[0]], fill=(44, 255, 186, 255), width=3)
    # Bright glowing cross in center
    d.rectangle([28, 20, 36, 42], fill=(224, 255, 242, 255))
    d.rectangle([21, 27, 43, 35], fill=(224, 255, 242, 255))
    d.rectangle([29, 21, 35, 41], fill=(120, 255, 202, 255))
    d.rectangle([22, 28, 42, 34], fill=(120, 255, 202, 255))
    d.rectangle([30, 29, 34, 33], fill=(255, 255, 255, 255))
    out["hoshino_nano_barrier"] = finalize_pixel_icon(im, (42, 248, 168))

    # ================= RYAN ORIGINAL 12 =================
    # 13. ryan_crimson_wave (giant crimson crescent slash wave + katana)
    im, d = px_canvas()
    # Thick crescent wave
    d.ellipse([8, 4, 58, 60], fill=(255, 36, 98, 235))
    d.ellipse([-2, 6, 46, 58], fill=(0, 0, 0, 0))
    d.arc([10, 6, 55, 58], -76, 76, fill=(255, 168, 205, 255), width=4)
    d.arc([12, 8, 53, 56], -70, 70, fill=(255, 255, 255, 255), width=2)
    # Sweeping katana slicing forward
    draw_katana(d, (5, 54), (36, 12), edge_col=(255, 44, 132, 255), wrap_col=(255, 72, 120, 255))
    # Energy speed sparks
    for sx, sy in [(55, 16), (60, 32), (54, 48)]:
        d.line([(sx - 6, sy), (sx, sy)], fill=(255, 210, 230, 255), width=2)
    out["ryan_crimson_wave"] = finalize_pixel_icon(im, (255, 44, 118))

    # 14. ryan_whirlwind_slash (360° dual-layer pink/cyan tornado ring)
    im, d = px_canvas()
    d.arc([5, 5, 59, 59], 0, 145, fill=(255, 68, 182, 255), width=6)
    d.arc([5, 5, 59, 59], 180, 325, fill=(255, 68, 182, 255), width=6)
    d.arc([12, 12, 52, 52], 45, 200, fill=(44, 244, 255, 255), width=4)
    d.arc([12, 12, 52, 52], 225, 380, fill=(44, 244, 255, 255), width=4)
    d.arc([10, 10, 54, 54], 10, 130, fill=(255, 255, 255, 255), width=2)
    d.arc([10, 10, 54, 54], 190, 310, fill=(255, 255, 255, 255), width=2)
    # Crossed mini blades at center + flash
    draw_star(d, 32, 32, 12, (255, 148, 224, 255))
    draw_star(d, 32, 32, 6, (255, 255, 255, 255))
    # Parry golden sparks
    for px, py in [(12, 18), (52, 46), (48, 12)]:
        draw_star(d, px, py, 3.5, (255, 220, 68, 255))
    out["ryan_whirlwind_slash"] = finalize_pixel_icon(im, (255, 74, 192))

    # 15. ryan_iaido_flash (real Ryan silhouette + blazing purple-white horizontal flash slash)
    im, d = px_canvas()
    ryan_spr = fit_sprite(ROOT / "assets/sprites/ryan/ryan_full.png", 44, 54)
    # Darken slightly into dramatic cyber-silhouette backlit by slash
    r_arr = np.array(ryan_spr, dtype=np.float32)
    r_arr[:, :, 0] *= 0.85
    r_arr[:, :, 1] *= 0.65
    r_arr[:, :, 2] = np.clip(r_arr[:, :, 2] * 1.15, 0, 255)
    im.alpha_composite(Image.fromarray(r_arr.astype(np.uint8), "RGBA"), (8, 6))
    # Diagonal blinding iaido slash ribbon
    d.line([(2, 44), (62, 14)], fill=(214, 56, 255, 255), width=8)
    d.line([(2, 44), (62, 14)], fill=(255, 142, 238, 255), width=4)
    d.line([(2, 44), (62, 14)], fill=(255, 255, 255, 255), width=2)
    draw_star(d, 50, 20, 9, (255, 130, 255, 255))
    draw_star(d, 15, 38, 5, (48, 244, 255, 255))
    out["ryan_iaido_flash"] = finalize_pixel_icon(im, (226, 66, 255))

    # 16. ryan_magma_fissure (3 erupting lava pillars from cracked obsidian ground)
    im, d = px_canvas()
    # Ground fissure base
    d.rectangle([4, 46, 60, 56], fill=(38, 22, 24, 255))
    d.line([(4, 48), (18, 52), (32, 47), (46, 53), (60, 48)], fill=(255, 128, 24, 255), width=3)
    # 3 lava pillars
    for px, top_y, pw in [(14, 24, 10), (32, 8, 14), (50, 22, 10)]:
        d.polygon([(px - pw // 2, 49), (px - pw // 3, top_y + 8), (px, top_y), (px + pw // 3, top_y + 8), (px + pw // 2, 49)], fill=(255, 78, 16, 255))
        d.polygon([(px - pw // 4, 49), (px - 1, top_y + 10), (px, top_y + 4), (px + 1, top_y + 10), (px + pw // 4, 49)], fill=(255, 206, 52, 255))
        d.line([(px, top_y + 8), (px, 48)], fill=(255, 250, 198, 255), width=2)
    # Embers
    for ex, ey in [(8, 18), (22, 12), (42, 10), (56, 16)]:
        d.rectangle([ex, ey, ex + 2, ey + 2], fill=(255, 214, 72, 255))
    out["ryan_magma_fissure"] = finalize_pixel_icon(im, (255, 108, 28))

    # 17. ryan_phantom_clone (dual crossed soul katanas + ghostly echo blade)
    im, d = px_canvas()
    # Ghostly magenta clone arc behind
    d.arc([2, 6, 46, 52], 120, 310, fill=(198, 48, 220, 185), width=6)
    d.arc([18, 10, 62, 56], -60, 130, fill=(255, 42, 126, 235), width=6)
    # Phantom katana (translucent neon purple/pink)
    draw_katana(d, (10, 52), (40, 10), edge_col=(202, 52, 255, 210), blade_col=(246, 188, 255, 220), hilt_col=(52, 16, 68, 220), wrap_col=(214, 72, 255, 220))
    # Real katana (bright crimson/white)
    draw_katana(d, (54, 52), (24, 10), edge_col=(255, 36, 110, 255), blade_col=(255, 248, 252, 255), wrap_col=(255, 68, 132, 255))
    draw_star(d, 32, 24, 8, (255, 148, 226, 255))
    out["ryan_phantom_clone"] = finalize_pixel_icon(im, (238, 62, 212))

    # 18. ryan_floating_blades (3 orbiting cyan-magenta nano flying swords)
    im, d = px_canvas()
    # Orbital dashed ellipse
    d.arc([8, 18, 56, 50], 0, 360, fill=(255, 64, 176, 165), width=2)
    # 3 floating glowing swords
    blades = [
        ((14, 46), (14, 12), (40, 244, 255, 255)),
        ((32, 42), (32, 5), (255, 58, 176, 255)),
        ((50, 46), (50, 12), (40, 244, 255, 255)),
    ]
    for p0, p1, ecol in blades:
        d.polygon([(p1[0], p1[1] - 3), (p1[0] + 5, p1[1] + 10), (p1[0] + 3, p0[1] - 10), (p1[0] - 3, p0[1] - 10), (p1[0] - 5, p1[1] + 10)], fill=ecol)
        d.line([(p1[0], p1[1] + 2), (p1[0], p0[1] - 11)], fill=(255, 255, 255, 255), width=2)
        d.line([(p1[0] - 6, p0[1] - 9), (p1[0] + 6, p0[1] - 9)], fill=(255, 214, 72, 255), width=3)
        d.line([(p1[0], p0[1] - 7), (p1[0], p0[1] + 2)], fill=(44, 22, 54, 255), width=3)
    out["ryan_floating_blades"] = finalize_pixel_icon(im, (255, 72, 182))

    # 19. ryan_blood_thirst (crimson blade dripping blood + rising heal cross orb)
    im, d = px_canvas()
    # Blood aura pool
    d.ellipse([8, 42, 46, 59], fill=(168, 14, 48, 220))
    d.ellipse([16, 46, 38, 55], fill=(255, 42, 92, 240))
    # Katana dipped crimson
    draw_katana(d, (8, 54), (50, 10), edge_col=(255, 24, 72, 255), blade_col=(255, 212, 224, 255), wrap_col=(255, 44, 88, 255))
    # Falling crimson drops
    for dx, dy in [(26, 34), (36, 28), (18, 42)]:
        d.polygon([(dx, dy - 4), (dx + 3, dy + 2), (dx, dy + 4), (dx - 3, dy + 2)], fill=(255, 38, 86, 255))
    # Floating heal cross orb
    d.ellipse([38, 34, 58, 54], fill=(255, 40, 102, 235), outline=(255, 198, 214, 255), width=2)
    d.rectangle([46, 38, 50, 50], fill=(255, 255, 255, 255))
    d.rectangle([42, 42, 54, 46], fill=(255, 255, 255, 255))
    out["ryan_blood_thirst"] = finalize_pixel_icon(im, (255, 44, 92))

    # 20. ryan_aegis_thorns (gold-orange armored shield emitting thorny crimson shockwave spikes)
    im, d = px_canvas()
    # Radial thorn spikes
    for i in range(8):
        a = math.radians(i * 45.0)
        p0 = (32 + math.cos(a) * 18, 32 + math.sin(a) * 18)
        p1 = (32 + math.cos(a) * 29, 32 + math.sin(a) * 29)
        pl = (32 + math.cos(a - 0.18) * 19, 32 + math.sin(a - 0.18) * 19)
        pr = (32 + math.cos(a + 0.18) * 19, 32 + math.sin(a + 0.18) * 19)
        d.polygon([pl, p1, pr], fill=(255, 72, 48, 255))
    # Golden heavy shield core
    s_pts = [(32, 11), (48, 19), (46, 40), (32, 53), (18, 40), (16, 19)]
    d.polygon(s_pts, fill=(138, 58, 16, 255))
    d.line(s_pts + [s_pts[0]], fill=(255, 196, 52, 255), width=3)
    d.polygon([(32, 18), (41, 23), (39, 37), (32, 45), (25, 37), (23, 23)], fill=(255, 148, 34, 255))
    d.rectangle([29, 25, 35, 38], fill=(255, 246, 178, 255))
    out["ryan_aegis_thorns"] = finalize_pixel_icon(im, (255, 152, 44))

    # 21. ryan_parry_judgment (katana parrying golden orb + descending judgment beam)
    im, d = px_canvas()
    # Descending golden pillar of judgment
    d.rectangle([22, 0, 42, 62], fill=(255, 206, 48, 165))
    d.rectangle([27, 0, 37, 62], fill=(255, 244, 156, 225))
    d.rectangle([30, 0, 34, 62], fill=(255, 255, 255, 255))
    # Ground ring
    d.ellipse([12, 48, 52, 59], outline=(255, 220, 68, 255), width=3)
    # Crossed katana parry spark
    draw_katana(d, (8, 52), (52, 18), edge_col=(255, 212, 54, 255), wrap_col=(255, 86, 132, 255))
    draw_star(d, 32, 34, 13, (255, 226, 62, 255))
    draw_star(d, 32, 34, 7, (255, 255, 255, 255))
    out["ryan_parry_judgment"] = finalize_pixel_icon(im, (255, 218, 58))

    # 22. ryan_gravity_vortex (purple vortex sword-aura pulling shards toward blade)
    im, d = px_canvas()
    d.ellipse([6, 6, 58, 58], fill=(42, 10, 74, 185))
    # Spiral rings
    d.arc([8, 8, 56, 56], 0, 220, fill=(198, 72, 255, 255), width=5)
    d.arc([14, 14, 50, 50], 110, 320, fill=(255, 78, 210, 255), width=4)
    d.arc([20, 20, 44, 44], 200, 410, fill=(116, 232, 255, 255), width=3)
    # Dark core + katana plunging diagonally
    d.ellipse([24, 24, 40, 40], fill=(16, 6, 32, 255), outline=(238, 132, 255, 255), width=2)
    draw_katana(d, (10, 56), (48, 16), edge_col=(208, 82, 255, 255), wrap_col=(255, 86, 210, 255))
    for rx, ry in [(10, 14), (54, 22), (50, 50), (14, 40)]:
        d.rectangle([rx, ry, rx + 3, ry + 3], fill=(224, 148, 255, 255))
    out["ryan_gravity_vortex"] = finalize_pixel_icon(im, (206, 84, 255))

    # 23. ryan_execution_guillotine (giant crimson-gold cleaver blade + execution slash arc)
    im, d = px_canvas()
    d.line([(8, 10), (56, 56)], fill=(255, 36, 76, 195), width=3)
    d.line([(56, 10), (8, 56)], fill=(255, 36, 76, 195), width=3)
    # Metallic execution blade body
    blade = [(10, 12), (52, 12), (44, 34), (20, 50), (10, 32)]
    d.polygon(blade, fill=(64, 72, 98, 255))
    d.polygon([(12, 14), (48, 14), (42, 26), (12, 26)], fill=(120, 134, 168, 255))
    # Glowing crimson-edged razor bevel
    d.polygon([(10, 32), (20, 50), (44, 34), (52, 12), (40, 26), (19, 41)], fill=(255, 32, 76, 255))
    d.line([(10, 32), (20, 50), (44, 34), (52, 12)], fill=(255, 232, 240, 255), width=3)
    # Gold collar & chain bolt
    d.rectangle([22, 5, 42, 13], fill=(255, 198, 56, 255), outline=(255, 248, 200, 255))
    d.ellipse([28, 7, 36, 11], fill=(120, 48, 16, 255))
    draw_star(d, 20, 48, 8, (255, 212, 62, 255))
    d.arc([6, 26, 58, 60], 10, 115, fill=(255, 86, 128, 240), width=3)
    out["ryan_execution_guillotine"] = finalize_pixel_icon(im, (255, 38, 82))

    # 24. ryan_abyss_resonance (real abyssal whale sprite + glowing violet/blue wave ring)
    im, d = px_canvas()
    d.ellipse([6, 10, 58, 54], fill=(18, 38, 104, 165))
    d.arc([6, 10, 58, 54], 15, 165, fill=(48, 188, 255, 255), width=4)
    d.arc([8, 8, 56, 56], 200, 340, fill=(188, 72, 255, 255), width=3)
    whale = fit_sprite(ROOT / "assets/sprites/ryan_forge/abyssal_whale_horizontal.png", 56, 36)
    im.alpha_composite(whale, (4, 14))
    draw_star(d, 16, 14, 5, (112, 228, 255, 255))
    draw_star(d, 50, 48, 5, (214, 108, 255, 255))
    out["ryan_abyss_resonance"] = finalize_pixel_icon(im, (92, 164, 255))

    return out


def build_qa_sheet(icons: dict[str, Image.Image], order_ids: list[str]) -> None:
    cols = 8
    rows = 5
    cell = 136
    pad = 12
    title_h = 44
    half_h = title_h + rows * cell + pad
    w = cols * cell + pad * 2
    h = half_h * 2 + 10

    sheet = Image.new("RGBA", (w, h), (7, 11, 24, 255))
    draw = ImageDraw.Draw(sheet)

    # Bottom half light alpha-check background (#dde5f0)
    draw.rectangle([0, half_h + 10, w, h], fill=(221, 229, 240, 255))
    draw.text((16, 12), "ALL 40 WEAPON CARD ICONS (128x128 RGBA) - DARK CARD BG (#070B18)", fill=(40, 240, 255, 255))
    draw.text((16, half_h + 22), "ALPHA CHECK - LIGHT BG (#DDE5F0) - VERIFY ZERO BLACK CUTOUT BLOBS / BORDERS", fill=(16, 32, 64, 255))

    for idx, cid in enumerate(order_ids):
        r = idx // cols
        c = idx % cols
        im = icons[cid]
        x = pad + c * cell + 4
        y_dark = title_h + r * cell + 4
        y_light = half_h + 10 + title_h + r * cell + 4
        draw.rectangle([x - 2, y_dark - 2, x + 130, y_dark + 130], outline=(30, 56, 92, 255))
        draw.rectangle([x - 2, y_light - 2, x + 130, y_light + 130], outline=(168, 182, 200, 255))
        sheet.alpha_composite(im, (x, y_dark))
        sheet.alpha_composite(im, (x, y_light))
        short = cid.replace("hoshino_", "H:").replace("ryan_", "R:")
        draw.text((x + 2, y_dark + 114), short[:18], fill=(220, 240, 255, 230))
        draw.text((x + 2, y_light + 114), short[:18], fill=(20, 36, 64, 230))

    QA_PATH.parent.mkdir(parents=True, exist_ok=True)
    sheet.convert("RGB").save(QA_PATH)
    print(f"Saved QA sheet: {QA_PATH} ({w}x{h})")


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    all_icons: dict[str, Image.Image] = {}

    # 1. Re-extract 8 Hoshino new icons
    h_sheet = np.array(Image.open(HOSHINO_SHEET).convert("RGB"))
    for ri, (y0, y1) in enumerate(HOSHINO_ROWS):
        for ci, (x0, x1) in enumerate(HOSHINO_COLS):
            cid = HOSHINO_NEW_IDS[ri][ci]
            icon = extract_sheet_icon(h_sheet[y0:y1, x0:x1], 128, fill_ratio=0.90)
            icon.save(OUT_DIR / f"{cid}.png")
            all_icons[cid] = icon

    # 2. Re-extract 8 Ryan new icons
    r_sheet = np.array(Image.open(RYAN_SHEET).convert("RGB"))
    for ri, (y0, y1) in enumerate(RYAN_ROWS):
        for ci, (x0, x1) in enumerate(RYAN_COLS):
            cid = RYAN_NEW_IDS[ri][ci]
            icon = extract_sheet_icon(r_sheet[y0:y1, x0:x1], 128, fill_ratio=0.91, bg_peak_cut=38.0 if cid in ("ryan_thunder_counter_flash", "ryan_frostfire_blades") else 30.0)
            icon.save(OUT_DIR / f"{cid}.png")
            all_icons[cid] = icon

    # 3. Build 24 original card icons
    orig_24 = build_original_24()
    for cid, icon in orig_24.items():
        icon.save(OUT_DIR / f"{cid}.png")
        all_icons[cid] = icon

    ordered = [
        # Row 0-1: Hoshino new 8 + Ryan new 8
        "hoshino_drone_swarm", "hoshino_scatter_shotgun", "hoshino_weakpoint_scope", "hoshino_charge_railgun",
        "hoshino_mothership_swarm", "hoshino_acid_rounds", "hoshino_chrono_circuit", "hoshino_orbital_beacon",
        "ryan_twin_crimson_vortex", "ryan_abyss_wave_breach", "ryan_soul_judgment_pillar", "ryan_triple_afterimage",
        "ryan_thorn_blood_pact", "ryan_gravity_collapse", "ryan_thunder_counter_flash", "ryan_frostfire_blades",
        # Row 2-3: Hoshino orig 12 + Ryan orig 12
        "hoshino_prism_split", "hoshino_micro_missiles", "hoshino_arc_conductor", "hoshino_rail_piercer",
        "hoshino_orbit_drone", "hoshino_cryo_rounds", "hoshino_emp_cluster", "hoshino_dash_mines",
        "hoshino_quick_magazine", "hoshino_heavy_arsenal", "hoshino_nano_barrier", "hoshino_cannon_overclock",
        "ryan_crimson_wave", "ryan_whirlwind_slash", "ryan_iaido_flash", "ryan_magma_fissure",
        "ryan_phantom_clone", "ryan_floating_blades", "ryan_blood_thirst", "ryan_aegis_thorns",
        "ryan_parry_judgment", "ryan_gravity_vortex", "ryan_execution_guillotine", "ryan_abyss_resonance",
    ]
    assert len(ordered) == 40 and set(ordered) == set(all_icons.keys())
    build_qa_sheet(all_icons, ordered)

    # Quick quantitative hygiene check on all 40 PNGs
    for cid in ordered:
        arr = np.array(Image.open(OUT_DIR / f"{cid}.png").convert("RGBA"))
        assert arr.shape == (128, 128, 4), f"Bad size {cid}: {arr.shape}"
        cov = float((arr[:, :, 3] > 32).mean())
        corners = int(arr[0, 0, 3]) + int(arr[0, -1, 3]) + int(arr[-1, 0, 3]) + int(arr[-1, -1, 3])
        assert cov >= 0.14, f"Low coverage {cid}: {cov:.2f}"
        assert corners == 0, f"Opaque corner {cid}: {corners}"
    print(f"SUCCESS: Generated and validated {len(ordered)}/40 icons in {OUT_DIR}")


if __name__ == "__main__":
    main()
