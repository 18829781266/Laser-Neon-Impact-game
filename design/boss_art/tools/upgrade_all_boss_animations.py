"""Generate silky-smooth articulated & wave-deformed multi-frame sprite sheets for B01, B03, B04, B05, B06, B07, B08.

Matches the 8-Boss side-view reference compilation (80s, 24fps, 10s per Boss) while keeping:
  - Exact atlas.json ingame frame dimensions & offset.y (0.0px zero-jump baseline!).
  - Exact {0, 255} binary pixel alpha matching original NEAREST downscale.
  - Zero dark sticker outline circles on joints (shadow-matched under-caps placed beneath armor overlaps).
  - idle[0] and break[0] strictly equal to original lossless NEAREST downscale.
  - recover[-1] strictly closed to idle[0].
  - attack[2..4] showing iconic signature attack poses for boss_sprite_verify.gd 8x3 overview.
"""
from __future__ import annotations

import json
import math
import os
import sys
import time
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

sys.stdout.reconfigure(encoding="utf-8")

REPO = r"C:\Users\admin\.gemini\antigravity\scratch\Laser-Neon-Impact-game"
SPRITES_ROOT = os.path.join(REPO, "design", "boss_art", "sprites")
OUT_ASSETS_DIR = os.path.join(REPO, "assets", "sprites", "boss")
OUT_DESIGN_DIR = os.path.join(REPO, "design", "boss_art", "atlas")
ATLAS_JSON = os.path.join(OUT_DESIGN_DIR, "atlas.json")
ARTIFACT_DIR = r"C:\Users\admin\.gemini\antigravity\brain\b8b49936-d29d-422f-84b9-97acf342ad4c"

W, H = 512, 512
GRID_COLS = 8
BASELINE_512 = 495
OUTLINE_COL = (12, 9, 20, 255)

Xg, Yg = np.meshgrid(np.arange(W), np.arange(H))


# =============================================================================
# Fast shared pixel-rig utilities (proven on TITAN-09!)
# =============================================================================
def rot_cw(vx: float, vy: float, deg: float) -> tuple[float, float]:
    th = math.radians(deg)
    c, s = math.cos(th), math.sin(th)
    return (c * vx - s * vy, s * vx + c * vy)


def place_cw(
    src_im: Image.Image,
    src_pivot: tuple[float, float],
    dst_pivot: tuple[float, float],
    angle_cw_deg: float,
    scale_x: float = 1.0,
    scale_y: float = 1.0,
    resample=Image.Resampling.BILINEAR,
) -> Image.Image:
    """Premultiplied-alpha affine warp around pivot with optional non-uniform scale."""
    if abs(angle_cw_deg) < 0.05 and abs(scale_x - 1.0) < 0.005 and abs(scale_y - 1.0) < 0.005:
        dx = round(dst_pivot[0] - src_pivot[0])
        dy = round(dst_pivot[1] - src_pivot[1])
        return shift_im(src_im, dx, dy)
    th = math.radians(angle_cw_deg)
    c, s = math.cos(th), math.sin(th)
    a, b = c / scale_x, s / scale_x
    d, e = -s / scale_y, c / scale_y
    dx0, dy0 = dst_pivot
    sx0, sy0 = src_pivot
    off_x = sx0 - (a * dx0 + b * dy0)
    off_y = sy0 - (d * dx0 + e * dy0)

    arr = np.asarray(src_im, dtype=np.float32)
    alpha = arr[:, :, 3:4] * (1.0 / 255.0)
    pm = np.empty_like(arr)
    pm[:, :, :3] = arr[:, :, :3] * alpha
    pm[:, :, 3:4] = arr[:, :, 3:4]
    warped = np.empty_like(arr)
    # PIL can transform RGB and A cleanly when using uint8
    pm_u8 = np.clip(pm, 0, 255).astype(np.uint8)
    rgb_w = Image.fromarray(pm_u8[:, :, :3], "RGB").transform(
        (W, H), Image.Transform.AFFINE, (a, b, off_x, d, e, off_y), resample=resample
    )
    a_w = Image.fromarray(pm_u8[:, :, 3], "L").transform(
        (W, H), Image.Transform.AFFINE, (a, b, off_x, d, e, off_y), resample=resample
    )
    warped[:, :, :3] = np.asarray(rgb_w, dtype=np.float32)
    wa = np.asarray(a_w, dtype=np.float32)[:, :, None]
    safe_a = np.where(wa > 1.0, wa * (1.0 / 255.0), 1.0)
    rgb = np.where(wa > 1.0, warped[:, :, :3] / safe_a, 0.0)
    out = np.empty((H, W, 4), dtype=np.uint8)
    out[:, :, :3] = np.clip(rgb, 0, 255).astype(np.uint8)
    out[:, :, 3] = np.where(wa[:, :, 0] >= 120.0, 255, 0).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def shift_im(im: Image.Image, dx: float, dy: float) -> Image.Image:
    ix, iy = int(round(dx)), int(round(dy))
    if ix == 0 and iy == 0:
        return im
    arr = np.asarray(im)
    out = np.zeros_like(arr)
    sx0 = max(0, -ix)
    sx1 = min(W, W - ix)
    sy0 = max(0, -iy)
    sy1 = min(H, H - iy)
    if sx1 > sx0 and sy1 > sy0:
        out[sy0 + iy:sy1 + iy, sx0 + ix:sx1 + ix] = arr[sy0:sy1, sx0:sx1]
    return Image.fromarray(out, "RGBA")


def mask_im(arr: np.ndarray, mask: np.ndarray) -> Image.Image:
    out = arr.copy()
    out[~mask] = [0, 0, 0, 0]
    return Image.fromarray(out, "RGBA")


def put_under_cap(im: Image.Image, center: tuple[float, float], rx: float, ry: float, fill_rgba) -> Image.Image:
    cap = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(cap)
    cx, cy = center
    d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=fill_rgba)
    cap.alpha_composite(im)
    return cap


def shade_far(im: Image.Image, factor: float = 0.74, keep_fn=None) -> Image.Image:
    arr = np.asarray(im, dtype=np.float32).copy()
    r, g, b, a = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2], arr[:, :, 3]
    lum = 0.299 * r + 0.587 * g + 0.114 * b
    m = (a > 128) & (lum >= 26.0)
    if keep_fn is not None:
        m &= ~keep_fn(r, g, b)
    arr[:, :, 0] = np.where(m, np.clip(r * factor * 0.95, 10, 255), r)
    arr[:, :, 1] = np.where(m, np.clip(g * factor * 0.95, 10, 255), g)
    arr[:, :, 2] = np.where(m, np.clip(b * factor * 1.07, 16, 255), b)
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def apply_glow(im: Image.Image, mask: np.ndarray, intensity: float, color=(255, 220, 80), white_thresh=0.45) -> Image.Image:
    if intensity <= 0.005 or not mask.any():
        return im
    arr = np.asarray(im, dtype=np.float32).copy()
    rgb = arr[:, :, :3]
    a = arr[:, :, 3]
    core = mask & (a > 128)
    k = min(1.0, intensity * 0.85)
    for ch, tgt in enumerate(color):
        rgb[:, :, ch] = np.where(core, np.clip(rgb[:, :, ch] + (tgt - rgb[:, :, ch]) * k, 0, 255), rgb[:, :, ch])
    if intensity > white_thresh:
        wf = min(1.0, (intensity - white_thresh) / 0.72) * 0.80
        for ch in range(3):
            rgb[:, :, ch] = np.where(core, np.clip(rgb[:, :, ch] + (255.0 - rgb[:, :, ch]) * wf, 0, 255), rgb[:, :, ch])
    if intensity > 0.25:
        iters = 2 if intensity < 0.72 else 3
        halo = ndimage.binary_dilation(core, iterations=iters) & (~core) & (a > 128)
        ha = min(0.65, (intensity - 0.15) * 0.42)
        for ch, tgt in enumerate(color):
            rgb[:, :, ch] = np.where(halo, np.clip(rgb[:, :, ch] * (1.0 - ha) + tgt * ha, 0, 255), rgb[:, :, ch])
    arr[:, :, :3] = np.clip(rgb, 0, 255)
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def wave_warp_im(
    src_im: Image.Image,
    axis: str,
    anchor: float,
    span: float,
    amp: float,
    freq: float,
    phase: float,
) -> Image.Image:
    """Smooth vectorized traveling-wave warp for ribbons, cloaks, robes, and living serpents.

    Keeps pixels near `anchor` completely pinned so zero tearing occurs at attachment seams!
    """
    arr = np.asarray(src_im)
    if axis == "x":
        # Displacement in Y as a function of X distance from anchor
        dist = np.clip((np.arange(W, dtype=np.float32) - anchor) / span, 0.0, 1.5)
        w = np.clip(dist, 0.0, 1.0) ** 1.35
        dy = (np.sin(dist * freq * math.tau - phase) * amp * w).astype(np.float32)
        src_y = np.rint(np.arange(H, dtype=np.float32)[:, None] - dy[None, :]).astype(np.int32)
        valid = (src_y >= 0) & (src_y < H)
        src_y_c = np.clip(src_y, 0, H - 1)
        out = np.zeros_like(arr)
        cols = np.broadcast_to(np.arange(W)[None, :], (H, W))
        out[valid] = arr[src_y_c[valid], cols[valid]]
        return Image.fromarray(out, "RGBA")
    else:
        # Displacement in X as a function of Y distance from anchor
        dist = np.clip((np.arange(H, dtype=np.float32) - anchor) / span, 0.0, 1.5)
        w = np.clip(dist, 0.0, 1.0) ** 1.35
        dx = (np.sin(dist * freq * math.tau - phase) * amp * w).astype(np.float32)
        src_x = np.rint(np.arange(W, dtype=np.float32)[None, :] - dx[:, None]).astype(np.int32)
        valid = (src_x >= 0) & (src_x < W)
        src_x_c = np.clip(src_x, 0, W - 1)
        out = np.zeros_like(arr)
        rows = np.broadcast_to(np.arange(H)[:, None], (H, W))
        out[valid] = arr[rows[valid], src_x_c[valid]]
        return Image.fromarray(out, "RGBA")


def binarize_and_outline(im: Image.Image, remove_small: int = 5, outline_col=OUTLINE_COL) -> Image.Image:
    arr = np.asarray(im).copy()
    solid = arr[:, :, 3] >= 120
    if remove_small > 0:
        lbl, n = ndimage.label(solid)
        if n > 1:
            sizes = ndimage.sum(solid, lbl, range(1, n + 1))
            for idx, sz in enumerate(sizes, start=1):
                if sz < remove_small:
                    solid[lbl == idx] = False
    arr[:, :, 3] = np.where(solid, 255, 0).astype(np.uint8)
    arr[~solid, :3] = 0
    border = ndimage.binary_dilation(solid, iterations=1) & (~solid)
    arr[border] = outline_col
    return Image.fromarray(arr, "RGBA")


def anchor_to_baseline(im: Image.Image, baseline_y: int = BASELINE_512) -> Image.Image:
    arr = np.asarray(im)
    ys = np.where(arr[:, :, 3] > 128)[0]
    if len(ys) == 0:
        return im
    dy = baseline_y - int(ys.max())
    return shift_im(im, 0, dy) if dy != 0 else im


def downscale_exact(im512: Image.Image, frame_sz: int) -> Image.Image:
    im_s = im512.resize((frame_sz, frame_sz), Image.Resampling.NEAREST)
    arr = np.asarray(im_s).copy()
    solid = arr[:, :, 3] >= 128
    arr[:, :, 3] = np.where(solid, 255, 0).astype(np.uint8)
    arr[~solid, :3] = 0
    return Image.fromarray(arr, "RGBA")


def draw_leg_3seg(
    canvas: Image.Image,
    thigh_im: Image.Image,
    shin_im: Image.Image,
    foot_im: Image.Image,
    hip_src: tuple[float, float],
    knee_src: tuple[float, float],
    ankle_src: tuple[float, float],
    hip_dst: tuple[float, float],
    hip_deg: float,
    knee_deg: float,
    foot_world_deg: float,
) -> None:
    th_im = place_cw(thigh_im, hip_src, hip_dst, hip_deg)
    canvas.alpha_composite(th_im)
    rk = rot_cw(knee_src[0] - hip_src[0], knee_src[1] - hip_src[1], hip_deg)
    knee_dst = (hip_dst[0] + rk[0], hip_dst[1] + rk[1])
    shin_w = hip_deg + knee_deg
    sh_im = place_cw(shin_im, knee_src, knee_dst, shin_w)
    canvas.alpha_composite(sh_im)
    ra = rot_cw(ankle_src[0] - knee_src[0], ankle_src[1] - knee_src[1], shin_w)
    ankle_dst = (knee_dst[0] + ra[0], knee_dst[1] + ra[1])
    ft_im = place_cw(foot_im, ankle_src, ankle_dst, foot_world_deg)
    canvas.alpha_composite(ft_im)


def leg_angles(phase: float, amp: float = 19.0, knee_amp: float = 22.0) -> tuple[float, float, float]:
    th = phase * math.tau
    hip_deg = amp * math.cos(th)
    swing = max(0.0, -math.sin(th))
    knee_deg = -knee_amp * (swing ** 1.15) - 3.0 * max(0.0, math.cos(th))
    foot_deg = -9.0 * swing if (0.46 < phase < 0.90) else 0.0
    return hip_deg, knee_deg, foot_deg


def draw_pixel_puff(layer: Image.Image, cx: float, cy: float, r: float, rgb=(210, 214, 224), shade=None, outline=False) -> None:
    d = ImageDraw.Draw(layer)
    if outline:
        d.ellipse([cx - r - 2, cy - r - 2, cx + r + 2, cy + r + 2], fill=OUTLINE_COL)
    if shade is None:
        shade = (max(0, rgb[0] - 58), max(0, rgb[1] - 52), max(0, rgb[2] - 42), 255)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=shade)
    d.ellipse([cx - r * 0.85, cy - r * 0.88, cx + r * 0.72, cy + r * 0.56], fill=(rgb[0], rgb[1], rgb[2], 255))


def draw_pixel_star(layer: Image.Image, cx: float, cy: float, length: float, width: float, outer_rgba, core_rgba=(255, 255, 255, 255)) -> None:
    d = ImageDraw.Draw(layer)
    d.polygon([(cx - length, cy), (cx, cy - width), (cx + length, cy), (cx, cy + width)], fill=outer_rgba)
    d.polygon([(cx - width, cy), (cx, cy - length), (cx + width, cy), (cx, cy + length)], fill=outer_rgba)
    il, iw = length * 0.65, max(1.5, width * 0.45)
    d.polygon([(cx - il, cy), (cx, cy - iw), (cx + il, cy), (cx, cy + iw)], fill=core_rgba)
    d.polygon([(cx - iw, cy), (cx, cy - il), (cx + iw, cy), (cx, cy + il)], fill=core_rgba)


def load_boss_masters(st: str, code: str, name: str):
    pre = f"{st}_{code}_{name}"
    p_i = os.path.join(SPRITES_ROOT, "idle", pre + "_sprite.png")
    p_a = os.path.join(SPRITES_ROOT, "attack", pre + "_attack.png")
    p_b = os.path.join(SPRITES_ROOT, "break", pre + "_break.png")
    return (
        Image.open(p_i).convert("RGBA"),
        Image.open(p_a).convert("RGBA"),
        Image.open(p_b).convert("RGBA"),
        pre,
    )


def save_boss_pack(st: str, code: str, name: str, frame_sz: int, anims: list[tuple[str, float, bool, list[Image.Image]]], preview_attack_slot: int = 2) -> str:
    total = sum(len(frs) for _, _, _, frs in anims)
    rows = math.ceil(total / GRID_COLS)
    sw, sh = GRID_COLS * frame_sz, rows * frame_sz
    assert sw <= 4096 and sh <= 4096, f"{st} sheet too big: {sw}x{sh}"

    pre = f"{st}_{code}_{name}"
    sheet_name = f"{pre}_sheet_ingame_{sw}x{sh}.png"
    sheet_path = os.path.join(OUT_ASSETS_DIR, sheet_name)
    sheet = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))

    # Measure original baseline on idle[0] so every frame stays tightly locked!
    idle0_ys = np.where(np.asarray(anims[0][3][0])[:, :, 3] == 255)[0]
    base_314 = int(idle0_ys.max())

    slot_map: dict[str, list[int]] = {}
    cur = 0
    for aname, _fps, _loop, frs in anims:
        slots = []
        for idx, fr in enumerate(frs):
            assert fr.size == (frame_sz, frame_sz), f"{st} {aname}[{idx}] size {fr.size}"
            a_arr = np.asarray(fr)[:, :, 3]
            uvals = set(np.unique(a_arr).tolist())
            assert uvals.issubset({0, 255}), f"{st} {aname}[{idx}] non-binary alpha {uvals}"
            ys = np.where(a_arr == 255)[0]
            assert len(ys) > 0 and abs(int(ys.max()) - base_314) <= 2, f"{st} {aname}[{idx}] drift {int(ys.max())} vs {base_314}"
            sheet.paste(fr, ((cur % GRID_COLS) * frame_sz, (cur // GRID_COLS) * frame_sz))
            slots.append(cur)
            cur += 1
        slot_map[aname] = slots

    sheet.save(sheet_path)

    # Write Godot SpriteFrames .tres to both assets/ and design/
    lines = [
        f'[gd_resource type="SpriteFrames" load_steps={total + 2} format=3]',
        "",
        f'[ext_resource type="Texture2D" path="res://assets/sprites/boss/{sheet_name}" id="1"]',
        "",
    ]
    for i in range(total):
        rx = (i % GRID_COLS) * frame_sz
        ry = (i // GRID_COLS) * frame_sz
        lines += [
            f'[sub_resource type="AtlasTexture" id="AtlasTexture_{i}"]',
            'atlas = ExtResource("1")',
            f'region = Rect2({rx}, {ry}, {frame_sz}, {frame_sz})',
            "",
        ]
    blocks = []
    for aname, fps, loop, _frs in anims:
        fe = ", ".join(
            f'{{\n"duration": 1.0,\n"texture": SubResource("AtlasTexture_{s}")\n}}'
            for s in slot_map[aname]
        )
        blocks.append(f'{{\n"frames": [{fe}],\n"loop": {"true" if loop else "false"},\n"name": &"{aname}",\n"speed": {fps:.1f}\n}}')

    atk_slots = slot_map["attack"]
    p_atk = atk_slots[min(preview_attack_slot, len(atk_slots) - 1)]
    p_slots = [slot_map["idle"][0], p_atk, slot_map["break"][0]]
    pe = ", ".join(f'{{\n"duration": 1.0,\n"texture": SubResource("AtlasTexture_{s}")\n}}' for s in p_slots)
    blocks.append(f'{{\n"frames": [{pe}],\n"loop": true,\n"name": &"preview",\n"speed": 1.2\n}}')

    lines += ["[resource]", "animations = [" + ", ".join(blocks) + "]", ""]
    tres_txt = "\n".join(lines)
    for dst in (os.path.join(OUT_ASSETS_DIR, f"{pre}_frames.tres"), os.path.join(OUT_DESIGN_DIR, f"{pre}_frames.tres")):
        with open(dst, "w", encoding="utf-8", newline="\n") as fh:
            fh.write(tres_txt)

    print(f"  [{st} {code}] saved {sheet_name} ({sw}x{sh}, {total} frames, base={base_314})")
    return sheet_name


# =============================================================================
# B01: S03 ARES-01 重盾破城者 (257x257)
# =============================================================================
def build_b01(frame_sz: int):
    idle_i, atk_i, brk_i, _ = load_boss_masters("S03", "ARES-01", "重盾破城者")
    a = np.asarray(idle_i)
    aa = np.asarray(atk_i)
    op = a[:, :, 3] > 128
    opa = aa[:, :, 3] > 128
    jf = (34, 32, 38, 255)

    # Extract clean idle parts (NO double hammer!)
    shield_m = op & (Xg <= 206) & (Yg >= 145) & (Yg <= 436)
    shield_im = mask_im(a, shield_m)
    shield_glow_m = shield_m & (a[:, :, 2].astype(int) > 165) & (a[:, :, 1].astype(int) > 145) & ((a[:, :, 2].astype(int) - a[:, :, 0].astype(int)) > 75)

    hammer_m = op & (Xg >= 326) & (Yg >= 306) & (Yg <= 496)
    # Exclude rear foot toes inside y>430, x<392 if overlapping
    hammer_m &= ~((Xg < 388) & (Yg >= 418))
    # Also sweep any stray hammer shaft/shadow corner pixels past x>=398, y>=405 so zero remnant sticks to legs!
    hammer_remnant_m = op & (Xg >= 398) & (Yg >= 402) & (Yg <= 496)
    hammer_im = put_under_cap(mask_im(a, hammer_m), (336.0, 314.0), 18.0, 18.0, jf)

    legs_static_m = op & (Yg >= 338) & (~hammer_m) & (~hammer_remnant_m) & (~shield_m)
    legs_static_im = mask_im(a, legs_static_m)

    torso_m = op & (~shield_m) & (~hammer_m) & (Yg <= 362)
    torso_im = put_under_cap(mask_im(a, torso_m), (186.0, 255.0), 26.0, 30.0, jf)
    torso_im = put_under_cap(torso_im, (336.0, 310.0), 22.0, 22.0, jf)
    tank_glow_m = torso_m & (Xg >= 295) & (a[:, :, 2].astype(int) > 165) & (a[:, :, 1].astype(int) > 145) & ((a[:, :, 2].astype(int) - a[:, :, 0].astype(int)) > 75)

    # Clean hip-cut torso for walking
    torso_walk_m = torso_m & ((Yg <= 340) | ((Xg >= 220) & (Xg <= 290) & (Yg <= 360)))
    torso_walk_im = put_under_cap(mask_im(a, torso_walk_m), (186.0, 255.0), 26.0, 30.0, jf)
    torso_walk_im = put_under_cap(torso_walk_im, (265.0, 336.0), 44.0, 28.0, jf)

    # 3-segment leg rig from near leg (x=276..430, y=336..495)
    leg_m = op & (Xg >= 276) & (Xg <= 426) & (Yg >= 338) & (Yg <= 496) & (~hammer_m)
    hip_s, knee_s, ankle_s = (318.0, 344.0), (344.0, 412.0), (356.0, 468.0)
    thigh_im = put_under_cap(put_under_cap(mask_im(a, leg_m & (Yg <= 416)), hip_s, 26, 26, jf), knee_s, 22, 22, jf)
    shin_im = put_under_cap(put_under_cap(mask_im(a, leg_m & (Yg >= 402) & (Yg <= 468)), knee_s, 21, 21, jf), ankle_s, 18, 16, jf)
    foot_im = put_under_cap(mask_im(a, leg_m & (Yg >= 458)), ankle_s, 17, 14, jf)
    keep_cyan = lambda r, g, b: (b > 170) & ((b - r) > 75)
    thigh_f, shin_f, foot_f = shade_far(thigh_im, 0.72, keep_cyan), shade_far(shin_im, 0.72, keep_cyan), shade_far(foot_im, 0.72, keep_cyan)

    # Attack master extracted FX (SINGLE raised hammer + red steam + floor golden burst!)
    ra, ga, ba = aa[:, :, 0].astype(int), aa[:, :, 1].astype(int), aa[:, :, 2].astype(int)
    red_steam_m = opa & (ra > 140) & ((ra - ga) > 65) & ((ra - ba) > 55) & (Yg <= 332) & (Xg >= 210)
    red_steam_m = ndimage.binary_dilation(red_steam_m, iterations=2) & opa & (Yg <= 332) & (Xg >= 210) & (~((ba > 150) & (ga > 140)))
    red_steam_im = mask_im(aa, red_steam_m)

    top_hammer_m = opa & (Yg <= 198) & (Xg >= 190) & (Xg <= 355) & (~red_steam_m)
    top_hammer_im = put_under_cap(mask_im(aa, top_hammer_m), (222.0, 192.0), 18, 18, jf)

    gold_burst_m = opa & (Yg >= 384) & (Xg >= 170) & (Xg <= 440) & (ra > 175) & (ga > 95) & (ba < 110)
    gold_burst_m = ndimage.binary_dilation(gold_burst_m, iterations=2) & opa & (Yg >= 384) & (Xg >= 170) & (Xg <= 440)
    gold_burst_im = mask_im(aa, gold_burst_m)

    sh_pivot = (182.0, 250.0)
    hm_pivot = (318.0, 294.0)

    def compose_stand(tdx=0, tdy=0, sh_dx=0, sh_dy=0, sh_deg=0.0, sh_glow=0.0, tk_glow=0.0,
                      hm_mode="idle", hm_deg=0.0, hm_dx=0, hm_dy=0, back_fx=None, front_fx=None):
        cv = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        cv.alpha_composite(legs_static_im)
        if back_fx is not None:
            cv.alpha_composite(back_fx)
        t_im = apply_glow(torso_im, tank_glow_m, tk_glow, (58, 240, 255))
        cv.alpha_composite(shift_im(t_im, tdx, tdy))
        if hm_mode == "idle":
            cv.alpha_composite(place_cw(hammer_im, hm_pivot, (hm_pivot[0] + tdx + hm_dx, hm_pivot[1] + tdy + hm_dy), hm_deg))
        elif hm_mode == "raised":
            cv.alpha_composite(place_cw(top_hammer_im, (238.0, 188.0), (238.0 + tdx + hm_dx, 188.0 + tdy + hm_dy), hm_deg))
        sh = apply_glow(shield_im, shield_glow_m, sh_glow, (80, 245, 255))
        cv.alpha_composite(place_cw(sh, sh_pivot, (sh_pivot[0] + tdx + sh_dx, sh_pivot[1] + tdy + sh_dy), sh_deg))
        if front_fx is not None:
            cv.alpha_composite(front_fx)
        return downscale_exact(anchor_to_baseline(binarize_and_outline(cv)), frame_sz)

    def compose_walk(fh, fk, ff, nh, nk, nf, tdy, sh_dx=0, sh_deg=0.0, hm_deg=0.0, back_fx=None):
        cv = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        draw_leg_3seg(cv, thigh_f, shin_f, foot_f, hip_s, knee_s, ankle_s, (226.0, 344.0 + tdy), fh, fk, ff)
        if back_fx is not None:
            cv.alpha_composite(back_fx)
        cv.alpha_composite(shift_im(torso_walk_im, 0, tdy))
        draw_leg_3seg(cv, thigh_im, shin_im, foot_im, hip_s, knee_s, ankle_s, (318.0, 344.0 + tdy), nh, nk, nf)
        cv.alpha_composite(place_cw(hammer_im, hm_pivot, (hm_pivot[0], hm_pivot[1] + tdy), hm_deg))
        cv.alpha_composite(place_cw(shield_im, sh_pivot, (sh_pivot[0] + sh_dx, sh_pivot[1] + tdy), sh_deg))
        return downscale_exact(anchor_to_baseline(binarize_and_outline(cv)), frame_sz)

    # idle (6f)
    idle_f = [downscale_exact(idle_i, frame_sz)]
    for i in range(1, 6):
        u = i / 6.0
        idle_f.append(compose_stand(tdy=round(math.sin(u * math.tau) * 1.8), sh_glow=0.08 + 0.14 * (0.5 - 0.5 * math.cos(u * math.tau)), tk_glow=0.10 + 0.18 * math.sin(u * math.pi)))

    # walk (12f)
    walk_f = []
    for i in range(12):
        ph = i / 12.0
        fh, fk, ff = leg_angles((ph + 0.5) % 1.0, 17.5, 20.0)
        nh, nk, nf = leg_angles(ph, 17.5, 20.0)
        walk_f.append(compose_walk(fh, fk, ff, nh, nk, nf, 3.0 * abs(math.sin((ph - 0.06) * math.tau)), sh_dx=round(math.sin(ph * math.tau) * 3.0), hm_deg=math.cos(ph * math.tau) * 7.0))

    # attack (8f — raised hammer + billowing red steam, NO bottom double hammer!)
    atk_f = []
    for i in range(8):
        bfx = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        if i >= 1:
            stm = shift_im(red_steam_im, (i - 2) * 4, -(i - 1) * 5)
            bfx.alpha_composite(stm)
        if i == 0:
            atk_f.append(compose_stand(tdy=3, sh_dx=-4, hm_mode="idle", hm_deg=-18.0, tk_glow=0.45, back_fx=bfx))
        elif i == 1:
            atk_f.append(compose_stand(tdy=1, sh_dx=-6, sh_deg=-3.0, hm_mode="raised", hm_deg=24.0, tk_glow=0.72, back_fx=bfx))
        else:
            tilt = [10.0, 2.0, -4.0, -8.0, -11.0, -13.0][i - 2]
            atk_f.append(compose_stand(tdy=0 if i in (2, 3, 4) else -2, sh_dx=-6, sh_deg=-4.0, hm_mode="raised", hm_deg=tilt, sh_glow=0.25, tk_glow=0.88, back_fx=bfx))

    # hammer_slam (8f — massive overhead swing to molten ground burst!)
    slam_f = []
    for i in range(8):
        bfx = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        ffx = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        if i <= 1:
            bfx.alpha_composite(shift_im(red_steam_im, 4, -8))
            slam_f.append(compose_stand(tdy=-3, sh_dx=2, hm_mode="raised", hm_deg=-14.0 if i == 0 else -42.0, tk_glow=0.95, back_fx=bfx))
        elif i == 2:
            slam_f.append(compose_stand(tdx=-6, tdy=5, sh_dx=8, hm_mode="raised", hm_deg=-78.0, hm_dx=-36, hm_dy=44, tk_glow=0.80, back_fx=bfx))
        elif i in (3, 4, 5):
            sc = [1.0, 1.08, 0.92][i - 3]
            ffx.alpha_composite(place_cw(gold_burst_im, (295.0, 490.0), (275.0, 492.0), 0.0, scale_x=sc, scale_y=sc))
            draw_pixel_puff(bfx, 346, 200 - (i - 3) * 14, 14, (220, 90, 88))
            slam_f.append(compose_stand(tdx=-8, tdy=7 - (i - 3), sh_dx=-4, hm_mode="idle", hm_deg=44.0, hm_dx=-116, hm_dy=62, sh_glow=0.32, tk_glow=0.55, back_fx=bfx, front_fx=ffx))
        else:
            draw_pixel_puff(bfx, 360, 178 - (i - 6) * 16, 12 - (i - 6) * 3, (190, 188, 202))
            slam_f.append(compose_stand(tdx=-3 if i == 6 else 0, tdy=3 if i == 6 else 1, hm_mode="idle", hm_deg=26.0 if i == 6 else 10.0, hm_dx=-42 if i == 6 else -14, hm_dy=18 if i == 6 else 6, tk_glow=0.25, back_fx=bfx))

    # bull_charge (8f — lowered shield high-speed ramming sprint + trailing red steam!)
    chg_f = []
    for i in range(8):
        ph = i / 8.0
        fh, fk, ff = leg_angles((ph + 0.5) % 1.0, 24.0, 26.0)
        nh, nk, nf = leg_angles(ph, 24.0, 26.0)
        bfx = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        draw_pixel_puff(bfx, 405 + (i % 3) * 14, 246 - (i % 2) * 12, 14, (235, 62, 74))
        draw_pixel_puff(bfx, 434 + (i % 2) * 12, 232, 10, (255, 130, 110))
        chg_f.append(compose_walk(fh, fk, ff, nh, nk, nf, 5.0 + 3.0 * abs(math.sin(ph * math.tau)), sh_dx=-16, sh_deg=-4.0, hm_deg=-22.0, back_fx=bfx))

    # shield_bash (6f)
    bash_f = []
    specs = [(6, 0, 0.25), (12, 0, 0.55), (-18, -5.0, 1.05), (-22, -6.0, 1.25), (-10, -2.0, 0.65), (0, 0, 0.15)]
    for (sdx, sdeg, sg) in specs:
        ffx = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        if sg > 0.9:
            draw_pixel_star(ffx, 62, 286, 48, 8, (60, 235, 255, 255))
        bash_f.append(compose_stand(tdx=round(sdx * 0.45), sh_dx=sdx, sh_deg=sdeg, sh_glow=sg, tk_glow=sg * 0.5, front_fx=ffx))

    # recover (6f — white cooling steam + hammer lowers to idle[0])
    rec_f = []
    for i in range(5):
        u = i / 5.0
        bfx = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        for k in range(3):
            draw_pixel_puff(bfx, 360 + i * 6 + k * 10, 186 - i * 14 - k * 12, max(4, 11 - i - k * 2), (205, 210, 222))
        rec_f.append(compose_stand(tdy=round(3 * (1 - u)), hm_mode="idle", hm_deg=-10.0 * (1 - u), tk_glow=0.45 * (1 - u), back_fx=bfx))
    rec_f.append(downscale_exact(idle_i, frame_sz))

    anims = [
        ("idle", 7.5, True, idle_f),
        ("walk", 16.0, True, walk_f),
        ("attack", 12.0, False, atk_f),
        ("hammer_slam", 15.0, False, slam_f),
        ("bull_charge", 20.0, True, chg_f),
        ("shield_bash", 13.0, False, bash_f),
        ("recover", 11.0, False, rec_f),
        ("break", 8.0, False, [downscale_exact(brk_i, frame_sz)]),
    ]
    return save_boss_pack("S03", "ARES-01", "重盾破城者", frame_sz, anims, preview_attack_slot=3)


# =============================================================================
# B03: S10 VALKYRIE-07 苍穹裂风使 (183x183)
# =============================================================================
def build_b03(frame_sz: int):
    idle_i, atk_i, brk_i, _ = load_boss_masters("S10", "VALKYRIE-07", "苍穹裂风使")
    a = np.asarray(idle_i)
    aa = np.asarray(atk_i)
    op = a[:, :, 3] > 128

    r, g, b = a[:, :, 0].astype(int), a[:, :, 1].astype(int), a[:, :, 2].astype(int)
    wings_m = op & (Yg <= 262) & (Xg >= 200) & (Xg <= 425)
    # Exclude silver hair/head below y=220, x<268
    wings_m &= ~((Xg <= 272) & (Yg >= 218))
    wings_im = mask_im(a, wings_m)

    ribbons_m = op & (Xg >= 292) & (Yg >= 190) & (Yg <= 416) & (r > 135) & (r > b + 35)
    ribbons_m = ndimage.binary_dilation(ribbons_m, iterations=2) & op & (Xg >= 292) & (Yg >= 190) & (Yg <= 416)
    ribbons_im = mask_im(a, ribbons_m)

    lance_m = op & (Xg <= 240) & (Yg >= 254)
    lance_m &= ~((Xg >= 200) & (Yg <= 290))
    lance_im = mask_im(a, lance_m)
    ring_glow_m = lance_m & (r > 180) & (g > 110) & (b < 110)

    body_m = op & (~wings_m) & (~ribbons_m) & (~lance_m)
    body_im = mask_im(a, body_m)

    w_piv = (268.0, 238.0)
    l_piv = (224.0, 286.0)

    def compose(ph, wing_deg, body_dy=0, lance_deg=0.0, rib_amp=10.0, ring_glow=0.0, star=False, cone=False, feathers=False, use_atk_base=False):
        cv = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        if use_atk_base:
            cv.alpha_composite(shift_im(atk_i, 0, body_dy))
        else:
            rib = wave_warp_im(ribbons_im, "x", 296.0, 120.0, rib_amp, 0.9, ph * math.tau)
            cv.alpha_composite(shift_im(rib, 0, body_dy))
            w_im = place_cw(wings_im, w_piv, (w_piv[0], w_piv[1] + body_dy), wing_deg)
            cv.alpha_composite(w_im)
            cv.alpha_composite(shift_im(body_im, 0, body_dy))
            ln = apply_glow(lance_im, ring_glow_m, ring_glow, (255, 224, 92))
            ln = place_cw(ln, l_piv, (l_piv[0], l_piv[1] + body_dy), lance_deg)
            cv.alpha_composite(ln)
        fx = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        if star:
            d = ImageDraw.Draw(fx)
            d.ellipse([96, 338, 192, 434], outline=(255, 218, 88, 255), width=4)
            draw_pixel_star(fx, 144, 386, 62, 9, (255, 220, 90, 255))
        if cone:
            d = ImageDraw.Draw(fx)
            d.polygon([(52, 480), (168, 326), (204, 360)], fill=(95, 226, 255, 165))
            d.polygon([(58, 474), (156, 344), (182, 370)], fill=(235, 252, 255, 255))
            d.line([(210, 290), (290, 220)], fill=(120, 240, 255, 255), width=3)
            d.line([(238, 360), (318, 290)], fill=(120, 240, 255, 255), width=3)
        if feathers:
            d = ImageDraw.Draw(fx)
            for k in range(5):
                ang = ph * math.tau + k * (math.tau / 5.0)
                fx_x = 256 + math.cos(ang) * 145
                fx_y = 260 + math.sin(ang) * 115
                d.ellipse([fx_x - 12, fx_y - 5, fx_x + 12, fx_y + 5], fill=(95, 236, 255, 255))
                d.ellipse([fx_x - 6, fx_y - 3, fx_x + 6, fx_y + 3], fill=(245, 255, 255, 255))
        cv.alpha_composite(fx)
        return downscale_exact(anchor_to_baseline(binarize_and_outline(cv)), frame_sz)

    idle_f = [downscale_exact(idle_i, frame_sz)]
    for i in range(1, 8):
        u = i / 8.0
        idle_f.append(compose(u, math.sin(u * math.tau) * 8.5, round(math.sin(u * math.tau) * 2.5), math.sin(u * math.tau) * 1.2, 9.0, 0.08))

    glide_f = []
    for i in range(10):
        u = i / 10.0
        glide_f.append(compose(u, math.sin(u * math.tau) * 13.0 - 4.0, round(math.sin(u * math.tau) * 3.0), -3.0, 14.0, 0.14))

    atk_f = []
    for i in range(8):
        u = i / 7.0
        atk_f.append(compose(u, -10.0 * math.sin(u * math.pi), 0, 5.0 * u, 13.0, 0.25 + 1.0 * u, star=(i in (2, 3, 4, 5, 6)), use_atk_base=(i in (2, 3))))

    dive_f = []
    for i in range(6):
        u = i / 6.0
        dive_f.append(compose(u, -14.0 + (i % 2) * 3.0, 0, -2.0, 18.0, 1.05, cone=True))

    spin_f = []
    for i in range(8):
        u = i / 8.0
        spin_f.append(compose(u, 14.0 * math.sin(u * math.tau), 0, 8.0 * math.cos(u * math.tau), 16.0, 0.65, feathers=True))

    rec_f = [compose(i / 6.0, -6.0 * (1 - i / 6.0), 0, 3.0 * (1 - i / 6.0), 9.0, 0.35 * (1 - i / 6.0)) for i in range(5)]
    rec_f.append(downscale_exact(idle_i, frame_sz))

    anims = [
        ("idle", 11.0, True, idle_f),
        ("glide", 16.0, True, glide_f),
        ("attack", 12.0, False, atk_f),
        ("dive_thrust", 18.0, True, dive_f),
        ("spin_storm", 15.0, False, spin_f),
        ("recover", 11.0, False, rec_f),
        ("break", 8.0, False, [downscale_exact(brk_i, frame_sz)]),
    ]
    return save_boss_pack("S10", "VALKYRIE-07", "苍穹裂风使", frame_sz, anims, preview_attack_slot=3)


# =============================================================================
# B04: S15 ARCADIA-X 神圣蜂巢母舰 (224x224)
# =============================================================================
def build_b04(frame_sz: int):
    idle_i, atk_i, brk_i, _ = load_boss_masters("S15", "ARCADIA-X", "神圣蜂巢母舰")
    a = np.asarray(idle_i)
    aa = np.asarray(atk_i)
    op = a[:, :, 3] > 128

    # Natural connected components: CC#2 top-left diamond, CC#3 bottom-left diamond!
    lbl, n = ndimage.label(op)
    tl_m = np.zeros_like(op)
    bl_m = np.zeros_like(op)
    for cc_i in range(1, n + 1):
        m = lbl == cc_i
        if m.sum() > 1000 and Xg[m].max() < 140:
            if Yg[m].mean() < 260:
                tl_m |= m
            else:
                bl_m |= m
    # Right floating diamond sits attached weakly at x>=380, y>=296
    br_m = op & (Xg >= 384) & (Yg >= 296) & (Yg <= 448)
    hull_m = op & (~tl_m) & (~bl_m) & (~br_m)

    tl_im, bl_im, br_im = mask_im(a, tl_m), mask_im(a, bl_m), mask_im(a, br_m)
    hull_im = mask_im(a, hull_m)
    eye_m = hull_m & (a[:, :, 1].astype(int) > 145) & ((a[:, :, 1].astype(int) - a[:, :, 0].astype(int)) > 60) & (Xg >= 180) & (Xg <= 330) & (Yg >= 248) & (Yg <= 410)

    def compose(tl_off=(0, 0), bl_off=(0, 0), br_off=(0, 0), eye_glow=0.0, beams=False, ring=0.0, use_atk=False):
        cv = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        if use_atk:
            cv.alpha_composite(atk_i)
        else:
            cv.alpha_composite(apply_glow(hull_im, eye_m, eye_glow, (70, 255, 175)))
            cv.alpha_composite(shift_im(tl_im, tl_off[0], tl_off[1]))
            cv.alpha_composite(shift_im(bl_im, bl_off[0], bl_off[1]))
            cv.alpha_composite(shift_im(br_im, br_off[0], br_off[1]))
        fx = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        d = ImageDraw.Draw(fx)
        if beams:
            for (px, py) in [(82 + tl_off[0], 194 + tl_off[1]), (86 + bl_off[0], 390 + bl_off[1]), (420 + br_off[0], 372 + br_off[1])]:
                d.line([(px, py), (237, 341)], fill=(65, 255, 165, 255), width=7)
                d.line([(px, py), (237, 341)], fill=(235, 255, 245, 255), width=3)
            draw_pixel_star(fx, 237, 341, 46, 8, (80, 255, 180, 255))
        if ring > 0.05:
            rr = 28 + ring * 78
            d.ellipse([237 - rr, 341 - rr, 237 + rr, 341 + rr], outline=(95, 255, 185, 255), width=4)
        cv.alpha_composite(fx)
        return downscale_exact(anchor_to_baseline(binarize_and_outline(cv)), frame_sz)

    idle_f = [downscale_exact(idle_i, frame_sz)]
    for i in range(1, 8):
        u = i / 8.0
        s1 = round(math.sin(u * math.tau) * 8)
        s2 = round(math.cos(u * math.tau) * 7)
        idle_f.append(compose((0, s1), (0, -s1), (0, s2), 0.12 + 0.18 * (0.5 - 0.5 * math.cos(u * math.tau))))

    atk_f = []
    for i in range(8):
        u = i / 7.0
        spread = round(10 * math.sin(u * math.pi * 0.85))
        atk_f.append(compose((-spread, -spread // 2), (-spread, spread // 2), (spread, 0), 0.3 + 0.9 * u, beams=(i >= 2), use_atk=(i in (2, 3, 4))))

    mat_f = []
    for i in range(8):
        u = i / 8.0
        j = 3 if i % 2 == 0 else -3
        mat_f.append(compose((-10, j), (-10, -j), (10, j), 0.95 + 0.25 * (i % 2), beams=True, ring=0.2 + 0.35 * (0.5 + 0.5 * math.sin(u * math.tau))))

    orb_f = [compose((-6, 0), (-6, 0), (6, 0), 0.5 + 0.7 * (i / 5.0), ring=i / 5.0) for i in range(6)]
    rec_f = [compose((-round(8 * (1 - i / 5.0)), 0), (-round(8 * (1 - i / 5.0)), 0), (round(8 * (1 - i / 5.0)), 0), 0.4 * (1 - i / 5.0)) for i in range(5)]
    rec_f.append(downscale_exact(idle_i, frame_sz))

    anims = [
        ("idle", 9.0, True, idle_f),
        ("attack", 11.0, False, atk_f),
        ("laser_matrix", 16.0, True, mat_f),
        ("orb_cast", 12.0, False, orb_f),
        ("recover", 11.0, False, rec_f),
        ("break", 8.0, False, [downscale_exact(brk_i, frame_sz)]),
    ]
    return save_boss_pack("S15", "ARCADIA-X", "神圣蜂巢母舰", frame_sz, anims, preview_attack_slot=3)


# =============================================================================
# B05: S18 KAGERO-ZERO 影流剑圣·零式 (293x293)
# =============================================================================
def build_b05(frame_sz: int):
    idle_i, atk_i, brk_i, _ = load_boss_masters("S18", "KAGERO-ZERO", "影流剑圣零式")
    a = np.asarray(idle_i)
    aa = np.asarray(atk_i)
    op = a[:, :, 3] > 128
    opa = aa[:, :, 3] > 128
    jf = (24, 18, 36, 255)

    # Extract flowing purple cloak & white hair on right side
    cloak_m = op & (Xg >= 292) & (Yg >= 248) & (Yg <= 466)
    cloak_m &= ~((Xg <= 350) & (Yg >= 412))  # keep rear boot on legs
    cloak_im = mask_im(a, cloak_m)

    # Katana + sword arm
    kat_m = op & (Xg <= 212) & (Yg >= 332) & (Yg <= 493)
    kat_im = put_under_cap(mask_im(a, kat_m), (218.0, 344.0), 14, 14, jf)

    # Static legs vs torso
    legs_m = op & (Yg >= 398) & (~kat_m) & (~cloak_m)
    legs_im = mask_im(a, legs_m)
    torso_m = op & (~kat_m) & (~cloak_m) & (Yg <= 410)
    torso_im = put_under_cap(mask_im(a, torso_m), (222.0, 344.0), 16, 18, jf)
    torso_walk_im = put_under_cap(mask_im(a, torso_m & (Yg <= 394)), (266.0, 388.0), 34, 24, jf)

    # Leg rig from front knee-shin-boot (x=196..270, y=384..495)
    l_m = op & (Xg >= 198) & (Xg <= 274) & (Yg >= 384) & (Yg <= 496) & (~kat_m)
    hip_s, knee_s, ankle_s = (242.0, 392.0), (228.0, 440.0), (232.0, 474.0)
    thigh_im = put_under_cap(put_under_cap(mask_im(a, l_m & (Yg <= 444)), hip_s, 18, 18, jf), knee_s, 15, 15, jf)
    shin_im = put_under_cap(put_under_cap(mask_im(a, l_m & (Yg >= 434) & (Yg <= 478)), knee_s, 14, 14, jf), ankle_s, 13, 12, jf)
    foot_im = put_under_cap(mask_im(a, l_m & (Yg >= 470)), ankle_s, 13, 10, jf)
    keep_pur = lambda r, g, b: (b > 130) & (r > 100) & ((b - g) > 45)
    thigh_f, shin_f, foot_f = shade_far(thigh_im, 0.72, keep_pur), shade_far(shin_im, 0.72, keep_pur), shade_far(foot_im, 0.72, keep_pur)

    # Golden crescent slash extracted from attack master!
    ra, ga, ba = aa[:, :, 0].astype(int), aa[:, :, 1].astype(int), aa[:, :, 2].astype(int)
    cresc_m = opa & (ra > 165) & (ga > 85) & ((ra - ba) > 75) & (Xg <= 325)
    cresc_m = ndimage.binary_dilation(cresc_m, iterations=1) & opa & (Xg <= 325) & (ra > 110) & (ga > 55) & ((ra - ba) > 40)
    cresc_im = mask_im(aa, cresc_m)

    def compose_stand(ph, tdy=0, kat_deg=0.0, cloak_amp=9.0, fx=None, use_atk=False):
        cv = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        if use_atk:
            cv.alpha_composite(atk_i)
        else:
            cv.alpha_composite(legs_im)
            clk = wave_warp_im(cloak_im, "x", 294.0, 140.0, cloak_amp, 1.0, ph * math.tau)
            cv.alpha_composite(shift_im(clk, 0, tdy))
            cv.alpha_composite(shift_im(torso_im, 0, tdy))
            cv.alpha_composite(place_cw(kat_im, (218.0, 344.0), (218.0, 344.0 + tdy), kat_deg))
        if fx is not None:
            cv.alpha_composite(fx)
        return downscale_exact(anchor_to_baseline(binarize_and_outline(cv)), frame_sz)

    idle_f = [downscale_exact(idle_i, frame_sz)]
    for i in range(1, 6):
        u = i / 6.0
        idle_f.append(compose_stand(u, round(math.sin(u * math.tau) * 2.0), math.sin(u * math.tau) * 1.6, 8.5))

    walk_f = []
    for i in range(12):
        ph = i / 12.0
        fh, fk, ff = leg_angles((ph + 0.5) % 1.0, 22.0, 25.0)
        nh, nk, nf = leg_angles(ph, 22.0, 25.0)
        cv = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        tdy = round(2.5 * abs(math.sin(ph * math.tau))) + 3
        draw_leg_3seg(cv, thigh_f, shin_f, foot_f, hip_s, knee_s, ankle_s, (242.0, 392.0 + tdy), fh, fk, ff)
        clk = wave_warp_im(cloak_im, "x", 294.0, 140.0, 14.0, 1.15, ph * math.tau)
        cv.alpha_composite(shift_im(clk, 0, tdy))
        cv.alpha_composite(shift_im(torso_walk_im, 0, tdy))
        draw_leg_3seg(cv, thigh_im, shin_im, foot_im, hip_s, knee_s, ankle_s, (292.0, 392.0 + tdy), nh, nk, nf)
        cv.alpha_composite(place_cw(kat_im, (218.0, 344.0), (218.0, 344.0 + tdy), -10.0 + math.sin(ph * math.tau) * 4.0))
        walk_f.append(downscale_exact(anchor_to_baseline(binarize_and_outline(cv)), frame_sz))

    # zanshin_guard (6f — upright katana parry stance!)
    guard_f = []
    for i in range(6):
        u = i / 6.0
        fx = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        draw_pixel_star(fx, 186, 302, 16 + (i % 2) * 4, 3, (220, 238, 255, 255))
        guard_f.append(compose_stand(u, 2, 74.0, 6.0, fx=fx))

    # iai_windup (6f — low crouch sheathing stance with purple sparks!)
    iai_f = []
    for i in range(6):
        u = i / 6.0
        fx = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        draw_pixel_star(fx, 290, 382, 12 + i * 3, 2.5, (235, 110, 255, 255))
        iai_f.append(compose_stand(u, 6 + (i % 2), -26.0, 12.0, fx=fx))

    # attack (8f — iconic golden crescent slash!)
    atk_f = []
    for i in range(8):
        fx = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        if i == 0:
            atk_f.append(compose_stand(0.0, 6, -24.0, 12.0))
        elif i == 1:
            arr_c = np.asarray(cresc_im).copy()
            arr_c[:360, :, 3] = 0
            fx.alpha_composite(Image.fromarray(arr_c, "RGBA"))
            atk_f.append(compose_stand(0.2, 4, -4.0, 13.0, fx=fx))
        elif i in (2, 3):
            atk_f.append(compose_stand(0.4, 3, 0.0, 14.0, use_atk=True))
        elif i in (4, 5):
            fx.alpha_composite(shift_im(cresc_im, -8 * (i - 3), -4))
            atk_f.append(compose_stand(0.6, 3, 10.0, 13.0, fx=fx))
        else:
            atk_f.append(compose_stand(0.85, 2, 4.0, 9.0))

    # dash_lunge (6f — extreme forward cut with violet afterimage streaks)
    dash_f = []
    for i in range(6):
        u = i / 6.0
        fx = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        d = ImageDraw.Draw(fx)
        for k in range(3):
            yy = 310 + k * 34
            d.line([(260 + k * 14, yy), (458, yy)], fill=(195, 78, 255, 255), width=4)
        dash_f.append(compose_stand(u, 8, 8.0, 20.0, fx=fx))

    # recover (6f — chiburi flick sparkle back to idle[0])
    rec_f = []
    for i in range(5):
        fx = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        if i in (1, 2):
            draw_pixel_star(fx, 100 + i * 24, 420 - i * 16, 20, 3, (235, 195, 255, 255))
        rec_f.append(compose_stand(i / 5.0, round(3 * (1 - i / 5.0)), 6.0 * (1 - i / 5.0), 8.0, fx=fx))
    rec_f.append(downscale_exact(idle_i, frame_sz))

    anims = [
        ("idle", 8.5, True, idle_f),
        ("walk", 20.0, True, walk_f),
        ("zanshin_guard", 10.0, True, guard_f),
        ("iai_windup", 12.0, False, iai_f),
        ("attack", 15.0, False, atk_f),
        ("dash_lunge", 18.0, True, dash_f),
        ("recover", 11.5, False, rec_f),
        ("break", 8.0, False, [downscale_exact(brk_i, frame_sz)]),
    ]
    return save_boss_pack("S18", "KAGERO-ZERO", "影流剑圣零式", frame_sz, anims, preview_attack_slot=2)


# =============================================================================
# B06: S20 CHRONOS-IV 时空裁决官 (221x221)
# =============================================================================
def build_b06(frame_sz: int):
    idle_i, atk_i, brk_i, _ = load_boss_masters("S20", "CHRONOS-IV", "时空裁决官")
    a = np.asarray(idle_i)
    aa = np.asarray(atk_i)
    op = a[:, :, 3] > 128
    opa = aa[:, :, 3] > 128

    r, g, b = a[:, :, 0].astype(int), a[:, :, 1].astype(int), a[:, :, 2].astype(int)
    orb_m = op & (Xg <= 228) & (Yg >= 190) & (Yg <= 306) & ((b > 110) | (r > 110))
    orb_m = ndimage.binary_dilation(orb_m, iterations=2) & op & (Xg <= 228) & (Yg >= 186) & (Yg <= 310)
    orb_im = mask_im(a, orb_m)

    ring_m = op & (Xg >= 306) & (Yg <= 380) & (r > 110) & (g > 75)
    ring_im = mask_im(a, ring_m)

    body_m = op & (~orb_m) & (~ring_m)
    body_im = mask_im(a, body_m)

    # Extract giant purple vortex from attack master
    ra, ga, ba = aa[:, :, 0].astype(int), aa[:, :, 1].astype(int), aa[:, :, 2].astype(int)
    vortex_m = opa & (Xg <= 212) & (Yg >= 128) & (Yg <= 406) & ((ba > 95) & ((ba - ga) > 38))
    vortex_m = ndimage.binary_dilation(vortex_m, iterations=2) & opa & (Xg <= 214) & (Yg >= 126) & (Yg <= 408)
    vortex_im = mask_im(aa, vortex_m)

    def compose(ph, body_wave=4.0, orb_scale=1.0, vortex_deg=0.0, vortex_sc=0.0, ring_glow=0.0, use_atk=False):
        cv = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        if use_atk:
            cv.alpha_composite(atk_i)
        else:
            rg = apply_glow(ring_im, ring_m, ring_glow, (255, 226, 108))
            cv.alpha_composite(place_cw(rg, (344.0, 260.0), (344.0, 260.0), math.sin(ph * math.tau) * 3.0))
            bd = wave_warp_im(body_im, "y", 260.0, 200.0, body_wave, 0.85, ph * math.tau)
            cv.alpha_composite(bd)
            if vortex_sc <= 0.05:
                cv.alpha_composite(place_cw(orb_im, (192.0, 250.0), (192.0, 250.0), ph * 45.0, orb_scale, orb_scale))
            else:
                cv.alpha_composite(place_cw(vortex_im, (146.0, 252.0), (146.0, 252.0), vortex_deg, vortex_sc, vortex_sc))
        return downscale_exact(anchor_to_baseline(binarize_and_outline(cv)), frame_sz)

    idle_f = [downscale_exact(idle_i, frame_sz)]
    for i in range(1, 8):
        u = i / 8.0
        idle_f.append(compose(u, 4.5, 0.96 + 0.08 * math.sin(u * math.tau), ring_glow=0.10 + 0.14 * math.sin(u * math.pi)))

    atk_f = []
    for i in range(8):
        u = i / 7.0
        if i <= 1:
            atk_f.append(compose(u, 5.0, 1.15 + 0.25 * i, ring_glow=0.45 + 0.3 * i))
        elif i in (2, 3, 4):
            atk_f.append(compose(u, 6.0, 1.0, vortex_deg=(i - 2) * 28.0, vortex_sc=0.88 + 0.08 * (i - 2), ring_glow=0.95, use_atk=(i == 3)))
        else:
            atk_f.append(compose(u, 6.5, 1.0, vortex_deg=(i - 2) * 38.0, vortex_sc=1.02 + 0.06 * (i % 2), ring_glow=1.05))

    sus_f = []
    for i in range(8):
        u = i / 8.0
        sus_f.append(compose(u, 7.0, 1.0, vortex_deg=u * 360.0, vortex_sc=1.0 + 0.07 * math.sin(u * math.tau), ring_glow=1.05))

    rec_f = [compose(i / 6.0, 4.0 * (1 - i / 6.0), 1.0, vortex_deg=i * 35.0, vortex_sc=0.85 * (1 - i / 5.0), ring_glow=0.6 * (1 - i / 5.0)) for i in range(5)]
    rec_f.append(downscale_exact(idle_i, frame_sz))

    anims = [
        ("idle", 9.0, True, idle_f),
        ("attack", 11.5, False, atk_f),
        ("cast_sustain", 15.0, True, sus_f),
        ("recover", 11.0, False, rec_f),
        ("break", 8.0, False, [downscale_exact(brk_i, frame_sz)]),
    ]
    return save_boss_pack("S20", "CHRONOS-IV", "时空裁决官", frame_sz, anims, preview_attack_slot=3)


# =============================================================================
# B07: S23 SURTR-08 炼狱熔炉巨神 (265x265)
# =============================================================================
def build_b07(frame_sz: int):
    idle_i, atk_i, brk_i, _ = load_boss_masters("S23", "SURTR-08", "炼狱熔炉巨神")
    a = np.asarray(idle_i)
    aa = np.asarray(atk_i)
    op = a[:, :, 3] > 128
    opa = aa[:, :, 3] > 128
    jf = (34, 24, 28, 255)

    r, g, b = a[:, :, 0].astype(int), a[:, :, 1].astype(int), a[:, :, 2].astype(int)
    # Greatsword + upper right arm: capture ENTIRE blade INCLUDING white-yellow core & dark outline (zero ghost blade!)
    is_cryo_vent = (b > 135) & (g > 125) & ((b - r) > 35)
    is_cryo_box = (Xg >= 294) & (Yg >= 118) & (~((r > 165) & (g > 85) & (b < 115)))
    is_head_horn = (Xg >= 198) & (Xg <= 278) & (Yg >= 158)
    sword_m = op & (Yg <= 214) & (Xg <= 462) & (~is_cryo_vent) & (~is_cryo_box) & (~is_head_horn)
    sword_m |= op & (Xg <= 160) & (Yg >= 120) & (Yg <= 214)
    # Also absorb the 1px dark outline attached directly around the fiery blade so nothing stays behind!
    sword_m = ndimage.binary_dilation(sword_m, iterations=1) & op & (Yg <= 216) & (~is_cryo_vent) & (~is_cryo_box) & (~is_head_horn)
    sword_im = put_under_cap(mask_im(a, sword_m), (144.0, 206.0), 18, 18, jf)

    # Lower molten sub-claw
    sub_claw_m = op & (Xg <= 166) & (Yg >= 266) & (Yg <= 386)
    sub_claw_im = put_under_cap(mask_im(a, sub_claw_m), (154.0, 286.0), 16, 16, jf)

    # Left heavy fist arm
    l_arm_m = op & (Xg >= 352) & (Yg >= 224) & (Yg <= 398)
    l_arm_im = put_under_cap(mask_im(a, l_arm_m), (366.0, 242.0), 18, 18, jf)

    legs_static_m = op & (Yg >= 356) & (~sub_claw_m) & (~l_arm_m)
    legs_static_im = mask_im(a, legs_static_m)

    torso_m = op & (~sword_m) & (~sub_claw_m) & (~l_arm_m) & (Yg <= 376)
    torso_im = put_under_cap(mask_im(a, torso_m), (144.0, 206.0), 22, 22, jf)
    torso_im = put_under_cap(torso_im, (366.0, 242.0), 22, 22, jf)
    torso_walk_im = put_under_cap(mask_im(a, torso_m & ((Yg <= 346) | ((Xg >= 225) & (Xg <= 285) & (Yg <= 370)))), (256.0, 344.0), 48, 28, jf)
    core_m = torso_m & (Xg >= 195) & (Xg <= 300) & (Yg >= 220) & (Yg <= 332) & (r > 180) & (g > 100)

    # 3-segment molten leg rig
    leg_m = op & (Xg >= 274) & (Xg <= 410) & (Yg >= 340) & (Yg <= 496) & (~l_arm_m)
    hip_s, knee_s, ankle_s = (318.0, 350.0), (336.0, 418.0), (344.0, 468.0)
    thigh_im = put_under_cap(put_under_cap(mask_im(a, leg_m & (Yg <= 422)), hip_s, 26, 26, jf), knee_s, 22, 22, jf)
    shin_im = put_under_cap(put_under_cap(mask_im(a, leg_m & (Yg >= 410) & (Yg <= 470)), knee_s, 20, 20, jf), ankle_s, 18, 15, jf)
    foot_im = put_under_cap(mask_im(a, leg_m & (Yg >= 460)), ankle_s, 17, 13, jf)
    keep_lava = lambda rr, gg, bb: (rr > 185) & (gg > 95) & (bb < 90)
    thigh_f, shin_f, foot_f = shade_far(thigh_im, 0.72, keep_lava), shade_far(shin_im, 0.72, keep_lava), shade_far(foot_im, 0.72, keep_lava)

    # Attack cryo steam jet (cool hint matching liquid-nitrogen vent!)
    ra, ga, ba = aa[:, :, 0].astype(int), aa[:, :, 1].astype(int), aa[:, :, 2].astype(int)
    cryo_m = opa & (ba > 155) & (ga > 140) & ((ba - ra) > 45) & (Xg >= 325) & (Yg <= 265)
    cryo_im = mask_im(aa, cryo_m)

    def compose_stand(tdx=0, tdy=0, sw_deg=0.0, cl_deg=0.0, la_deg=0.0, core_g=0.0, back_fx=None, front_fx=None, use_atk=False):
        cv = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        if use_atk:
            cv.alpha_composite(atk_i)
        else:
            cv.alpha_composite(legs_static_im)
            if back_fx is not None:
                cv.alpha_composite(back_fx)
            t_im = apply_glow(torso_im, core_m, core_g, (255, 190, 56), 0.35)
            cv.alpha_composite(shift_im(t_im, tdx, tdy))
            cv.alpha_composite(place_cw(l_arm_im, (366.0, 242.0), (366.0 + tdx, 242.0 + tdy), la_deg))
            cv.alpha_composite(place_cw(sub_claw_im, (154.0, 286.0), (154.0 + tdx, 286.0 + tdy), cl_deg))
            cv.alpha_composite(place_cw(sword_im, (144.0, 206.0), (144.0 + tdx, 206.0 + tdy), sw_deg))
        if front_fx is not None:
            cv.alpha_composite(front_fx)
        return downscale_exact(anchor_to_baseline(binarize_and_outline(cv)), frame_sz)

    idle_f = [downscale_exact(idle_i, frame_sz)]
    for i in range(1, 6):
        u = i / 6.0
        idle_f.append(compose_stand(tdy=round(math.sin(u * math.tau) * 2.0), sw_deg=math.sin(u * math.tau) * 1.8, core_g=0.14 + 0.20 * math.sin(u * math.pi)))

    walk_f = []
    for i in range(14):
        ph = i / 14.0
        fh, fk, ff = leg_angles((ph + 0.5) % 1.0, 17.5, 20.0)
        nh, nk, nf = leg_angles(ph, 17.5, 20.0)
        tdy = round(3.0 * abs(math.sin((ph - 0.06) * math.tau)))
        cv = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        draw_leg_3seg(cv, thigh_f, shin_f, foot_f, hip_s, knee_s, ankle_s, (206.0, 350.0 + tdy), fh, fk, ff)
        cv.alpha_composite(shift_im(torso_walk_im, 0, tdy))
        draw_leg_3seg(cv, thigh_im, shin_im, foot_im, hip_s, knee_s, ankle_s, (306.0, 350.0 + tdy), nh, nk, nf)
        cv.alpha_composite(place_cw(l_arm_im, (366.0, 242.0), (366.0, 242.0 + tdy), -11.0 * math.cos(ph * math.tau)))
        cv.alpha_composite(place_cw(sub_claw_im, (154.0, 286.0), (154.0, 286.0 + tdy), 8.0 * math.sin(ph * math.tau)))
        cv.alpha_composite(place_cw(sword_im, (144.0, 206.0), (144.0, 206.0 + tdy), 3.0 * math.sin(ph * math.tau)))
        walk_f.append(downscale_exact(anchor_to_baseline(binarize_and_outline(cv)), frame_sz))

    atk_f = []
    for i in range(8):
        if i == 0:
            atk_f.append(compose_stand(tdx=4, sw_deg=20.0, core_g=0.6))
        elif i == 1:
            atk_f.append(compose_stand(tdx=6, sw_deg=34.0, core_g=0.95))
        elif i in (2, 3, 4):
            fx = Image.new("RGBA", (W, H), (0, 0, 0, 0))
            if i == 4:
                fx.alpha_composite(shift_im(cryo_im, 8, -10))
            atk_f.append(compose_stand(use_atk=True, front_fx=fx))
        else:
            bfx = Image.new("RGBA", (W, H), (0, 0, 0, 0))
            bfx.alpha_composite(shift_im(cryo_im, (i - 4) * 10, -(i - 4) * 8))
            atk_f.append(compose_stand(tdx=-4, sw_deg=-16.0 * (1 - (i - 5) / 3.0), core_g=0.45, back_fx=bfx))

    wind_f = [compose_stand(tdx=2 + i, tdy=-i // 2, sw_deg=8.0 + i * 6.5, core_g=0.25 + 0.16 * i) for i in range(6)]

    claw_f = []
    for i in range(8):
        fx = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        d = ImageDraw.Draw(fx)
        if i <= 2:
            claw_f.append(compose_stand(tdx=4, cl_deg=-22.0 - i * 8.0, core_g=0.35 + i * 0.15))
        elif i <= 5:
            # Tapered pixel-art molten claw slash crescent (no thin wireframe arc!)
            pts_out = [(118, 224), (72, 248), (44, 290), (48, 336), (82, 376), (134, 386), (96, 358), (74, 322), (76, 286), (98, 252)]
            pts_in = [(108, 236), (72, 260), (54, 292), (58, 328), (86, 362), (118, 372), (88, 346), (72, 316), (76, 286), (94, 260)]
            d.polygon(pts_out, fill=(255, 118, 28, 255))
            d.polygon(pts_in, fill=(255, 238, 152, 255))
            claw_f.append(compose_stand(tdx=-8, cl_deg=32.0 - (i - 3) * 8.0, core_g=0.75, front_fx=fx))
        else:
            claw_f.append(compose_stand(tdx=-2, cl_deg=6.0 * (7 - i), core_g=0.25))

    rec_f = []
    for i in range(7):
        u = i / 7.0
        bfx = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        for k in range(3):
            draw_pixel_puff(bfx, 344 + i * 9 + k * 14, 152 - i * 10 - k * 8, max(5, 16 - i - k * 2), (205, 246, 255))
        rec_f.append(compose_stand(sw_deg=10.0 * (1 - u), core_g=0.45 * (1 - u), back_fx=bfx))
    rec_f.append(downscale_exact(idle_i, frame_sz))

    anims = [
        ("idle", 7.5, True, idle_f),
        ("walk", 17.0, True, walk_f),
        ("attack", 13.0, False, atk_f),
        ("cleave_windup", 10.0, False, wind_f),
        ("claw_sweep", 14.0, False, claw_f),
        ("recover", 11.5, False, rec_f),
        ("break", 8.0, False, [downscale_exact(brk_i, frame_sz)]),
    ]
    return save_boss_pack("S23", "SURTR-08", "炼狱熔炉巨神", frame_sz, anims, preview_attack_slot=2)


# =============================================================================
# B08: S25 OUROBOROS-Ω 衔尾蛇神明核心 (220x220)
# =============================================================================
def build_b08(frame_sz: int):
    idle_i, atk_i, brk_i, _ = load_boss_masters("S25", "OUROBOROS-Ω", "衔尾蛇神明核心")
    a = np.asarray(idle_i)
    aa = np.asarray(atk_i)
    op = a[:, :, 3] > 128

    r, g, b = a[:, :, 0].astype(int), a[:, :, 1].astype(int), a[:, :, 2].astype(int)
    cyan_m = op & (b > 130) & (g > 120) & ((b - r) > 35) & (Xg <= 252) & (Yg <= 325)
    cyan_m = ndimage.binary_dilation(cyan_m, iterations=2) & op & (Xg <= 252) & (Yg <= 325)
    crim_m = op & (r > 130) & ((r - g) > 55) & (Xg >= 256) & (Yg <= 345)
    crim_m = ndimage.binary_dilation(crim_m, iterations=2) & op & (Xg >= 256) & (Yg <= 345)
    body_m = op & (~cyan_m) & (~crim_m)

    cyan_im, crim_im, body_im = mask_im(a, cyan_m), mask_im(a, crim_m), mask_im(a, body_m)
    core_m = body_m & (Xg >= 215) & (Xg <= 265) & (Yg >= 200) & (Yg <= 265)

    def compose(ph, amp=9.0, core_g=0.0, use_atk=False, strike=False, release=False):
        cv = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        if use_atk:
            cv.alpha_composite(atk_i)
        else:
            cs = wave_warp_im(cyan_im, "x", 248.0, 150.0, amp, 0.9, ph * math.tau)
            cr = wave_warp_im(crim_im, "x", 258.0, 150.0, amp, 0.9, ph * math.tau + math.pi)
            cv.alpha_composite(cs)
            cv.alpha_composite(cr)
            cv.alpha_composite(apply_glow(body_im, core_m, core_g, (255, 232, 120), 0.35))
        fx = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        if strike:
            d = ImageDraw.Draw(fx)
            d.line([(120, 165), (42, 230)], fill=(70, 248, 255, 255), width=6)
            d.line([(120, 165), (42, 230)], fill=(255, 255, 255, 255), width=2)
            d.line([(358, 175), (448, 235)], fill=(255, 72, 138, 255), width=6)
            d.line([(358, 175), (448, 235)], fill=(255, 245, 248, 255), width=2)
        if release:
            # Multi-layered radiating golden-white singularity flare + cyan/crimson sparks (no flat hollow circle!)
            draw_pixel_star(fx, 174, 200, 88, 16, (255, 198, 62, 255))
            draw_pixel_star(fx, 174, 200, 56, 10, (255, 250, 225, 255))
            d = ImageDraw.Draw(fx)
            for k in range(6):
                ang = k * (math.tau / 6.0) + 0.4
                px = 174 + math.cos(ang) * 62
                py = 200 + math.sin(ang) * 62
                col_e = (88, 248, 255, 255) if k % 2 == 0 else (255, 86, 148, 255)
                d.rectangle([px - 4, py - 4, px + 4, py + 4], fill=col_e)
        cv.alpha_composite(fx)
        return downscale_exact(anchor_to_baseline(binarize_and_outline(cv)), frame_sz)

    idle_f = [downscale_exact(idle_i, frame_sz)]
    for i in range(1, 8):
        u = i / 8.0
        idle_f.append(compose(u, 8.0, 0.12 + 0.18 * math.sin(u * math.pi)))

    atk_f = []
    for i in range(8):
        u = i / 7.0
        if i in (2, 3, 4, 5):
            atk_f.append(compose(u, 11.0, 0.9, use_atk=True))
        else:
            atk_f.append(compose(u, 10.0, 0.35 + 0.45 * u))

    strike_f = [compose(i / 8.0, 14.0, 0.55, strike=True) for i in range(8)]
    rel_f = [compose(i / 8.0, 12.0, 1.0, use_atk=(i <= 3), release=(i <= 4)) for i in range(8)]
    rec_f = [compose(i / 6.0, 8.0 * (1 - i / 6.0), 0.35 * (1 - i / 6.0)) for i in range(5)]
    rec_f.append(downscale_exact(idle_i, frame_sz))

    anims = [
        ("idle", 9.5, True, idle_f),
        ("attack", 12.0, False, atk_f),
        ("serpent_strike", 15.0, True, strike_f),
        ("genesis_release", 15.0, False, rel_f),
        ("recover", 11.0, False, rec_f),
        ("break", 8.0, False, [downscale_exact(brk_i, frame_sz)]),
    ]
    return save_boss_pack("S25", "OUROBOROS-Ω", "衔尾蛇神明核心", frame_sz, anims, preview_attack_slot=3)


def render_overview_sheet(entries: list[tuple[str, str, int, list[tuple[str, Image.Image]]]], out_path: str) -> None:
    """Render compact 4-column visual QA grid per Boss (idle | move/sustain | attack | recover/break)."""
    cw, ch = 190, 198
    rows = len(entries)
    pw = 200 + 5 * cw
    ph = rows * ch + 28
    canvas = Image.new("RGB", (pw, ph), (16, 18, 30))
    draw = ImageDraw.Draw(canvas)
    headers = ["idle[0]", "move/alt", "attack[2]", "peak/fx", "recover/break"]
    for c_i, h in enumerate(headers):
        draw.text((200 + c_i * cw + 12, 6), h, fill=(96, 240, 255))
    for r_i, (st, code, _fsz, thumbs) in enumerate(entries):
        ry = 24 + r_i * ch
        draw.text((14, ry + 86), f"{st} {code}", fill=(255, 165, 220))
        draw.line([(190, ry + ch - 14), (pw - 10, ry + ch - 14)], fill=(45, 92, 120), width=1)
        for c_i, (lbl, im) in enumerate(thumbs):
            rx = 200 + c_i * cw
            th = im.resize((170, 170), Image.Resampling.NEAREST)
            canvas.paste(th, (rx + 10, ry + 14), th)
            draw.text((rx + 10, ry + 2), lbl, fill=(175, 190, 215))
    canvas.save(out_path)
    print("Saved QA preview:", out_path)


def main() -> None:
    t0 = time.time()
    with open(ATLAS_JSON, "r", encoding="utf-8") as fh:
        atlas_data = json.load(fh)
    sizes = {e["stage"]: e["frame_size_ingame"][0] for e in atlas_data}

    builders = [
        ("S03", "ARES-01", build_b01),
        ("S10", "VALKYRIE-07", build_b03),
        ("S15", "ARCADIA-X", build_b04),
        ("S18", "KAGERO-ZERO", build_b05),
        ("S20", "CHRONOS-IV", build_b06),
        ("S23", "SURTR-08", build_b07),
        ("S25", "OUROBOROS-Ω", build_b08),
    ]
    new_sheets: dict[str, str] = {}
    for st, _code, fn in builders:
        new_sheets[st] = fn(sizes[st])

    for entry in atlas_data:
        st = entry.get("stage")
        if st in new_sheets:
            entry["sheet_ingame"] = new_sheets[st]
    with open(ATLAS_JSON, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(atlas_data, fh, ensure_ascii=False, indent=2)

    # Render two crisp QA preview artifacts from generated .tres/PNG sheets
    qa_rows = []
    for entry in atlas_data:
        st = entry["stage"]
        code = entry["code"]
        name = entry["name"]
        fsz = entry["frame_size_ingame"][0]
        sheet_im = Image.open(os.path.join(OUT_ASSETS_DIR, entry["sheet_ingame"])).convert("RGBA")
        def grab(slot_idx: int) -> Image.Image:
            cx, cy = (slot_idx % GRID_COLS) * fsz, (slot_idx // GRID_COLS) * fsz
            return sheet_im.crop((cx, cy, cx + fsz, cy + fsz))
        tres_p = os.path.join(OUT_ASSETS_DIR, f"{st}_{code}_{name}_frames.tres")
        txt = open(tres_p, encoding="utf-8").read()
        # Parse animation -> slot list
        import re
        anim_slots = {}
        for blk in re.findall(r'\{\s*"frames": \[(.*?)\],\s*"loop": \w+,\s*"name": &"([^"]+)"', txt, re.S):
            anim_slots[blk[1]] = [int(x) for x in re.findall(r'AtlasTexture_(\d+)', blk[0])]
        move_k = next((k for k in ("walk", "glide", "laser_matrix", "cast_sustain", "serpent_strike") if k in anim_slots), "idle")
        peak_k = next((k for k in ("hammer_slam", "laser_fire", "dive_thrust", "laser_matrix", "dash_lunge", "cast_sustain", "claw_sweep", "genesis_release") if k in anim_slots), "attack")
        mv = anim_slots[move_k]
        ak = anim_slots["attack"]
        pk = anim_slots[peak_k]
        rc = anim_slots["recover"]
        qa_rows.append((st, code, fsz, [
            ("idle[0]", grab(anim_slots["idle"][0])),
            (f"{move_k}[{len(mv)//3}]", grab(mv[len(mv) // 3])),
            ("attack[2]", grab(ak[min(2, len(ak) - 1)])),
            (f"{peak_k}[{len(pk)//2}]", grab(pk[len(pk) // 2])),
            ("recover[1]", grab(rc[min(1, len(rc) - 1)])),
        ]))

    render_overview_sheet(qa_rows[:4], os.path.join(ARTIFACT_DIR, "all_bosses_anim_preview_1_to_4.png"))
    render_overview_sheet(qa_rows[4:], os.path.join(ARTIFACT_DIR, "all_bosses_anim_preview_5_to_8.png"))
    print(f"All 8 Boss packs ready in {time.time() - t0:.1f}s!")


if __name__ == "__main__":
    main()
