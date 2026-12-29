"""Build smooth 16-frame @ 21-24 FPS articulated running/walking cycles for E05, E02, E03.

Uses measured 512x512 master landmarks (E05_mortar_a, E02_heavy_shield_a, E03_cyber_ninja_a)
with our proven premultiplied-alpha orthonormal affine_place + put_under_cap rig pipeline:
- NO dark sticker outline circles on top of joints.
- Soft joint extensions placed strictly UNDER limb pixels.
- Exact same src_scale, anchor_x, and y=496 -> fh ground baseline across all 21 frames
  (frames 0..15: 16-frame symmetric 2-step cycle; 16..19: existing 4-stage attack; 20: idle).
"""
import json
import math
import os
import sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

sys.stdout.reconfigure(encoding="utf-8")

REPO = r"C:\Users\admin\.gemini\antigravity\scratch\Laser-Neon-Impact-game"
SRC_DIR = os.path.join(REPO, "design", "enemy_art", "sprites")
OUT_DIR = os.path.join(REPO, "assets", "sprites", "enemies_new")
STAGE_DIR = os.path.join(REPO, "assets", "sprites", "_forge_staging")
ATLAS_JSON = os.path.join(REPO, "design", "enemy_art", "enemy_atlas.json")

os.makedirs(STAGE_DIR, exist_ok=True)
sys.path.insert(0, os.path.dirname(__file__))
import upgrade_enemy_animations as uea

W, H = 512, 512
BASELINE_Y = 496


def keep_cc(mask: np.ndarray, min_area: int = 20) -> np.ndarray:
    lbl, n = ndimage.label(mask)
    if n == 0:
        return mask
    sizes = ndimage.sum(mask, lbl, range(1, n + 1))
    out = np.zeros_like(mask, dtype=bool)
    for idx, sz in enumerate(sizes, start=1):
        if sz >= min_area:
            out |= lbl == idx
    return out


def crop_mask(arr: np.ndarray, mask: np.ndarray) -> Image.Image:
    out = arr.copy()
    out[~mask] = [0, 0, 0, 0]
    return Image.fromarray(out, "RGBA")


def put_under_cap(im: Image.Image, center: tuple[float, float], radius: float, fill_rgba: tuple[int, int, int, int]) -> Image.Image:
    cap = Image.new("RGBA", im.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(cap)
    cx, cy = center
    d.ellipse([cx - radius, cy - radius, cx + radius, cy + radius], fill=fill_rgba)
    cap.alpha_composite(im)
    return cap


def add_outline(im: Image.Image, color=(14, 10, 24, 255), iters: int = 1) -> Image.Image:
    arr = np.array(im.convert("RGBA")).copy()
    solid = arr[:, :, 3] > 96
    border = ndimage.binary_dilation(solid, iterations=iters) & (~solid)
    arr[border] = color
    return Image.fromarray(arr, "RGBA")


def shade_leg(im: Image.Image, factor: float = 0.74, cool_shift: tuple[float, float, float] = (0.94, 0.96, 1.08)) -> Image.Image:
    """Shadow-shade far leg armor while preserving dark outlines and bright neon accents."""
    arr = np.array(im.convert("RGBA"), dtype=np.float32)
    r, g, b, a = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2], arr[:, :, 3]
    lum = 0.299 * r + 0.587 * g + 0.114 * b
    is_out = lum < 36.0
    is_neon = ((b > r + 42) & (g > r + 26) & (b > 155)) | ((r > g + 70) & (r > 185))
    m = (a > 32) & (~is_out) & (~is_neon)
    arr[:, :, 0] = np.where(m, np.clip(r * factor * cool_shift[0], 14, 245), r)
    arr[:, :, 1] = np.where(m, np.clip(g * factor * cool_shift[1], 12, 245), g)
    arr[:, :, 2] = np.where(m, np.clip(b * factor * cool_shift[2], 24, 252), b)
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def rot_vec(vx: float, vy: float, deg: float) -> tuple[float, float]:
    th = math.radians(deg)
    s, c = math.sin(th), math.cos(th)
    return (c * vx + s * vy, -s * vx + c * vy)


def affine_place(
    src_im: Image.Image,
    src_pivot: tuple[float, float],
    dst_pivot: tuple[float, float],
    angle_deg: float,
    out_size=(W, H),
) -> Image.Image:
    """Angle convention: 0 = straight down (+Y), +deg swings forward (+X right), -deg swings back (-X left)."""
    th = math.radians(angle_deg)
    s, c = math.sin(th), math.cos(th)
    i00, i01, i10, i11 = c, -s, s, c
    dx0, dy0 = dst_pivot
    sx0, sy0 = src_pivot
    off_x = sx0 - (i00 * dx0 + i01 * dy0)
    off_y = sy0 - (i10 * dx0 + i11 * dy0)
    arr = np.array(src_im.convert("RGBA"), dtype=np.float32)
    alpha = arr[:, :, 3:4] / 255.0
    pm = np.concatenate([arr[:, :, :3] * alpha, arr[:, :, 3:4]], axis=2)
    warped = np.zeros((out_size[1], out_size[0], 4), dtype=np.float32)
    for ch in range(4):
        ch_im = Image.fromarray(np.clip(pm[:, :, ch], 0, 255).astype(np.uint8), mode="L")
        w_im = ch_im.transform(
            out_size, Image.Transform.AFFINE, (i00, i01, off_x, i10, i11, off_y), resample=Image.Resampling.BICUBIC
        )
        warped[:, :, ch] = np.asarray(w_im, dtype=np.float32)
    wa = np.clip(warped[:, :, 3:4], 0.0, 255.0)
    safe_a = np.where(wa > 1.0, wa / 255.0, 1.0)
    rgb = np.where(wa > 1.0, warped[:, :, :3] / safe_a, 0.0)
    wa = np.where(wa < 24.0, 0.0, wa)
    out = np.concatenate([np.clip(rgb, 0, 255), wa], axis=2).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def norm_seg(src_im: Image.Image, p_top: tuple[float, float], p_bot: tuple[float, float], out_pivot=(140.0, 90.0), out_size=(280, 280)) -> tuple[Image.Image, float]:
    dx = p_bot[0] - p_top[0]
    dy = p_bot[1] - p_top[1]
    seg_len = math.hypot(dx, dy)
    src_deg = math.degrees(math.atan2(dx, dy))
    return affine_place(src_im, p_top, out_pivot, -src_deg, out_size=out_size), seg_len


def render_leg(
    canvas: Image.Image,
    hip_dst: tuple[float, float],
    thigh: Image.Image,
    thigh_len: float,
    shin: Image.Image,
    shin_len: float,
    boot: Image.Image,
    kp: Image.Image,
    thigh_deg: float,
    shin_deg: float,
    foot_rel_deg: float,
    piv=(140.0, 90.0),
) -> None:
    dx_k, dy_k = rot_vec(0.0, thigh_len, thigh_deg)
    knee = (hip_dst[0] + dx_k, hip_dst[1] + dy_k)
    dx_a, dy_a = rot_vec(0.0, shin_len, shin_deg)
    ankle = (knee[0] + dx_a, knee[1] + dy_a)
    foot_deg = shin_deg + foot_rel_deg
    kp_deg = 0.5 * (thigh_deg + shin_deg)
    canvas.alpha_composite(affine_place(thigh, piv, hip_dst, thigh_deg))
    canvas.alpha_composite(affine_place(shin, piv, knee, shin_deg))
    canvas.alpha_composite(affine_place(boot, piv, ankle, foot_deg))
    canvas.alpha_composite(affine_place(kp, piv, knee, kp_deg))


def pin_ground(canvas: Image.Image, air_lift_px: int = 0) -> Image.Image:
    arr = np.array(canvas)
    ys, _ = np.where(arr[:, :, 3] > 90)
    if len(ys) == 0:
        return canvas
    cur_bot = int(ys.max())
    target_bot = (BASELINE_Y - 1) - air_lift_px
    dy = target_bot - cur_bot
    if dy == 0:
        return canvas
    out = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    out.alpha_composite(canvas, (0, dy))
    return out


# ==============================================================================
# Gait Curves (16 frames, symmetric 2-step cycle: Far = GAIT[(k+8)%16])
# (thigh_abs_deg, shin_abs_deg, foot_rel_deg)
# +deg swings forward (+X right); +foot_abs lifts toe up (heel strike), -foot_abs points toe down
# ==============================================================================
E05_GAIT = [
    (-30.0, -86.0, -18.0),  # 0: rear kick
    (-18.0, -80.0, -14.0),  # 1: recovery drop
    (0.0, -64.0, -10.0),    # 2: pre-pass
    (18.0, -40.0, -6.0),    # 3: crossing under hip
    (36.0, -14.0, -2.0),    # 4: knee drive
    (38.0, 4.0, 6.0),       # 5: flight peak
    (34.0, 14.0, 12.0),     # 6: front reach
    (30.0, 18.0, 12.0),     # 7: pre-strike
    (26.0, 16.0, 8.0),      # 8: heel contact
    (18.0, -4.0, 4.0),      # 9: weight absorb (flat!)
    (6.0, -10.0, 10.0),     # 10: mid-support (flat!)
    (-8.0, -16.0, 8.0),     # 11: late support
    (-20.0, -28.0, -6.0),   # 12: toe push-off
    (-28.0, -46.0, -16.0),  # 13: airborne launch
    (-32.0, -68.0, -18.0),  # 14: rear fold
    (-32.0, -82.0, -18.0),  # 15: high tuck
]
E05_AIR = {5: 9, 6: 7, 7: 3, 13: 9, 14: 7, 15: 3}

E02_GAIT = [
    (-32.0, -84.0, -16.0),  # 0: heavy rear kick
    (-20.0, -78.0, -12.0),  # 1
    (-2.0, -62.0, -8.0),    # 2
    (18.0, -40.0, -4.0),    # 3: passing under hip
    (36.0, -16.0, 0.0),     # 4: hydraulic knee drive
    (40.0, 2.0, 8.0),       # 5: heavy power bound
    (36.0, 14.0, 10.0),     # 6
    (31.0, 18.0, 10.0),     # 7
    (27.0, 16.0, 6.0),      # 8: heavy contact
    (18.0, -4.0, 4.0),      # 9: flat absorb
    (6.0, -10.0, 10.0),     # 10: mid-support
    (-8.0, -16.0, 8.0),     # 11
    (-22.0, -28.0, -6.0),   # 12: toe push
    (-30.0, -46.0, -14.0),  # 13: launch
    (-34.0, -68.0, -16.0),  # 14
    (-34.0, -80.0, -16.0),  # 15
]
E02_AIR = {5: 8, 6: 6, 13: 8, 14: 6}

E03_GAIT = [
    (-40.0, -106.0, -20.0), # 0: high ninja kick
    (-24.0, -98.0, -16.0),  # 1
    (-4.0, -80.0, -12.0),   # 2
    (22.0, -52.0, -8.0),    # 3: fast crossing under hip
    (46.0, -22.0, -2.0),    # 4: high knee drive
    (52.0, -2.0, 8.0),      # 5: airborne sprint leap!
    (46.0, 18.0, 14.0),     # 6: front reach
    (39.0, 24.0, 12.0),     # 7: descent
    (34.0, 22.0, 8.0),      # 8: front strike
    (22.0, -4.0, 4.0),      # 9: absorb
    (8.0, -12.0, 12.0),     # 10: mid-support
    (-8.0, -22.0, 10.0),    # 11: late support
    (-24.0, -38.0, -10.0),  # 12: push-off
    (-38.0, -58.0, -22.0),  # 13: airborne launch
    (-42.0, -84.0, -22.0),  # 14: rear fold
    (-42.0, -100.0, -22.0), # 15: high tuck
]
E03_AIR = {5: 18, 6: 14, 7: 7, 13: 18, 14: 14, 15: 7}


# ==============================================================================
# 1A. E05 Plasma Mortar Tech Rig
# ==============================================================================
def build_e05_rig() -> dict:
    a = uea.clean_green_spill(uea.load_rgba("E05_mortar_a.png"))
    yy, xx = np.mgrid[:H, :W]
    al = a[:, :, 3] > 60
    r, g, b = a[:, :, 0].astype(int), a[:, :, 1].astype(int), a[:, :, 2].astype(int)

    # Pauldron cap (white right shoulder guard x=184..264, y=193..264)
    p_ell = ((xx - 218.0) / 42.0) ** 2 + ((yy - 228.0) / 36.0) ** 2
    pauldron = crop_mask(a, keep_cc(al & (p_ell <= 1.0) & (yy >= 190), 80))

    # Right arm (shoulder (218,232) -> hand (258,324)), excluding blue backpack left of x=184
    rarm_m = al & (xx >= 182) & (xx <= 280) & (yy >= 230) & (yy <= 340) & (~((xx < 194) & (yy > 276)))
    rarm_norm, rarm_len = norm_seg(crop_mask(a, keep_cc(rarm_m, 100)), (218.0, 232.0), (258.0, 324.0))
    rarm_norm = put_under_cap(rarm_norm, (140.0, 90.0), 17.0, (175, 198, 224, 255))

    # Belt / waist cap (x=186..304, y=306..348)
    belt = add_outline(crop_mask(a, keep_cc(al & (xx >= 186) & (xx <= 304) & (yy >= 306) & (yy <= 348), 80)), iters=1)

    # Core torso: mortar tube, helmet, backpack, chest, forward left pistol hand (y <= 344)
    torso_m = al & (yy <= 344)
    # Trim right arm hanging section so arm counter-swings cleanly without doubling
    is_rarm_cut = (xx >= 184) & (xx <= 272) & (yy >= 254) & (yy <= 344)
    # Keep dark chest core to the right of x=258 above y=304
    is_rarm_cut &= ~((xx > 260) & (yy < 292))
    # Keep left backpack (blue battery pack x<184)
    is_rarm_cut &= ~(xx < 184)
    torso = add_outline(crop_mask(a, keep_cc(torso_m & (~is_rarm_cut), 200)), iters=1)

    # Legs from E05_a front right leg (super clean unoccluded leg!)
    th_m = al & (xx >= 224) & (xx <= 336) & (yy >= 316) & (yy <= 394) & (~((xx < 238) & (yy < 340)))
    th_norm, th_len = norm_seg(crop_mask(a, keep_cc(th_m, 150)), (264.0, 344.0), (318.0, 378.0))
    th_norm = put_under_cap(th_norm, (140.0, 90.0), 26.0, (42, 54, 82, 255))
    th_norm = put_under_cap(th_norm, (140.0, 90.0 + th_len), 24.0, (42, 54, 82, 255))

    sh_m = al & (xx >= 282) & (xx <= 362) & (yy >= 370) & (yy <= 458)
    sh_norm, sh_len = norm_seg(crop_mask(a, keep_cc(sh_m, 150)), (318.0, 378.0), (326.0, 452.0))
    sh_norm = put_under_cap(sh_norm, (140.0, 90.0), 23.0, (44, 56, 86, 255))
    sh_norm = put_under_cap(sh_norm, (140.0, 90.0 + sh_len), 20.0, (44, 56, 86, 255))

    bt_m = al & (xx >= 292) & (xx <= 410) & (yy >= 444) & (yy <= 496)
    bt_norm = affine_place(crop_mask(a, keep_cc(bt_m, 150)), (326.0, 452.0), (140.0, 90.0), 0.0, out_size=(280, 280))
    bt_norm = put_under_cap(bt_norm, (140.0, 90.0), 19.0, (48, 62, 94, 255))

    kp_m = al & (xx >= 290) & (xx <= 346) & (yy >= 354) & (yy <= 412)
    kp_norm = affine_place(crop_mask(a, keep_cc(kp_m, 80)), (319.0, 378.0), (140.0, 90.0), 0.0, out_size=(280, 280))

    return {
        "a": a,
        "core_torso": torso,
        "pauldron": pauldron,
        "belt": belt,
        "right_arm": rarm_norm,
        "near_thigh": th_norm, "near_thigh_len": th_len,
        "near_shin": sh_norm, "near_shin_len": sh_len,
        "near_boot": bt_norm, "near_kp": kp_norm,
        "far_thigh": shade_leg(th_norm, 0.72), "far_thigh_len": th_len,
        "far_shin": shade_leg(sh_norm, 0.72), "far_shin_len": sh_len,
        "far_boot": shade_leg(bt_norm, 0.72), "far_kp": shade_leg(kp_norm, 0.72),
    }


def render_e05_frame(rig: dict, k: int) -> Image.Image:
    c = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    lean = 1.4 * math.sin(4.0 * math.pi * k / 16.0)
    t_piv = (254.0, 336.0)
    far_hip, near_hip = (258.0, 342.0), (246.0, 342.0)
    np_, fp_ = E05_GAIT[k], E05_GAIT[(k + 8) % 16]
    # Counter-swinging right arm opposite Near leg
    arm_deg = -22.0 * math.sin(2.0 * math.pi * (k + 1) / 16.0)

    render_leg(c, far_hip, rig["far_thigh"], rig["far_thigh_len"], rig["far_shin"], rig["far_shin_len"], rig["far_boot"], rig["far_kp"], fp_[0], fp_[1], fp_[2])
    c.alpha_composite(affine_place(rig["core_torso"], t_piv, t_piv, lean))
    render_leg(c, near_hip, rig["near_thigh"], rig["near_thigh_len"], rig["near_shin"], rig["near_shin_len"], rig["near_boot"], rig["near_kp"], np_[0], np_[1], np_[2])
    c.alpha_composite(affine_place(rig["belt"], t_piv, t_piv, lean))
    sdx, sdy = rot_vec(218.0 - t_piv[0], 232.0 - t_piv[1], lean)
    sh_dst = (t_piv[0] + sdx, t_piv[1] + sdy)
    c.alpha_composite(affine_place(rig["right_arm"], (140.0, 90.0), sh_dst, arm_deg))
    c.alpha_composite(affine_place(rig["pauldron"], (218.0, 228.0), sh_dst, lean))
    return pin_ground(c, E05_AIR.get(k, 0))


# ==============================================================================
# 1B. E02 Heavy Shield Mech Rig
# ==============================================================================
def build_e02_rig() -> dict:
    a = uea.clean_green_spill(uea.load_rgba("E02_heavy_shield_a.png"))
    yy, xx = np.mgrid[:H, :W]
    al = a[:, :, 3] > 60
    r, g, b = a[:, :, 0].astype(int), a[:, :, 1].astype(int), a[:, :, 2].astype(int)
    lum = 0.299 * r + 0.587 * g + 0.114 * b

    # Cyan shield foreground layer (never sliced!)
    is_cyan_sh = al & (xx >= 302) & ((b > r + 52) | (g > r + 42))
    # Include the shield's own crisp dark border rim (excluding bottom front white boot toes!)
    sh_box = al & (xx >= 300) & ((yy <= 440) | (xx >= 326))
    sh_core = ndimage.binary_dilation(is_cyan_sh, iterations=3) & sh_box & (is_cyan_sh | (lum < 68))
    # Also remove lower-left non-cyan toe that sneaks under shield rim
    sh_mask = keep_cc(sh_core, 800)
    cyan_shield = crop_mask(a, sh_mask)

    body = a.copy()
    body[sh_mask] = [0, 0, 0, 0]
    bal = body[:, :, 3] > 60

    # Belt / pelvis trim (covers hip joints cleanly)
    belt = add_outline(crop_mask(body, keep_cc(bal & (xx >= 180) & (xx <= 286) & (yy >= 264) & (yy <= 306), 80)), iters=1)
    # Core torso (helmet + backpack LEDs + heavy chest & bracing arms)
    torso = add_outline(crop_mask(body, keep_cc(bal & (yy <= 302), 200)), iters=1)

    # Legs from E02 front leg (white thigh plate w/ vents, twin-piston shin, flat mech boot, cyan knee pod)
    th_m = bal & (xx >= 190) & (xx <= 298) & (yy >= 268) & (yy <= 368) & (~((xx < 200) & (yy < 292)))
    th_norm, th_len = norm_seg(crop_mask(body, keep_cc(th_m, 150)), (236.0, 294.0), (284.0, 356.0))
    th_norm = put_under_cap(th_norm, (140.0, 90.0), 28.0, (44, 56, 78, 255))
    th_norm = put_under_cap(th_norm, (140.0, 90.0 + th_len), 25.0, (44, 56, 78, 255))

    sh_m = bal & (xx >= 254) & (xx <= 338) & (yy >= 348) & (yy <= 460)
    sh_norm, sh_len = norm_seg(crop_mask(body, keep_cc(sh_m, 150)), (284.0, 356.0), (300.0, 456.0))
    sh_norm = put_under_cap(sh_norm, (140.0, 90.0), 24.0, (44, 56, 78, 255))
    sh_norm = put_under_cap(sh_norm, (140.0, 90.0 + sh_len), 21.0, (44, 56, 78, 255))

    bt_m = bal & (xx >= 262) & (xx <= 394) & (yy >= 446) & (yy <= 496)
    bt_norm = affine_place(crop_mask(body, keep_cc(bt_m, 150)), (300.0, 456.0), (140.0, 90.0), 0.0, out_size=(280, 280))
    bt_norm = put_under_cap(bt_norm, (140.0, 90.0), 20.0, (48, 60, 84, 255))

    kp_m = bal & (xx >= 264) & (xx <= 304) & (yy >= 332) & (yy <= 382)
    kp_norm = affine_place(crop_mask(body, keep_cc(kp_m, 80)), (286.0, 356.0), (140.0, 90.0), 0.0, out_size=(280, 280))

    return {
        "a": a,
        "cyan_shield": cyan_shield,
        "core_torso": torso,
        "belt": belt,
        "near_thigh": th_norm, "near_thigh_len": th_len,
        "near_shin": sh_norm, "near_shin_len": sh_len,
        "near_boot": bt_norm, "near_kp": kp_norm,
        "far_thigh": shade_leg(th_norm, 0.70), "far_thigh_len": th_len,
        "far_shin": shade_leg(sh_norm, 0.70), "far_shin_len": sh_len,
        "far_boot": shade_leg(bt_norm, 0.70), "far_kp": shade_leg(kp_norm, 0.70),
    }


def render_e02_frame(rig: dict, k: int) -> Image.Image:
    c = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    lean = 1.5 * math.sin(4.0 * math.pi * k / 16.0)
    t_piv = (242.0, 290.0)
    far_hip, near_hip = (248.0, 296.0), (232.0, 296.0)
    np_, fp_ = E02_GAIT[k], E02_GAIT[(k + 8) % 16]

    render_leg(c, far_hip, rig["far_thigh"], rig["far_thigh_len"], rig["far_shin"], rig["far_shin_len"], rig["far_boot"], rig["far_kp"], fp_[0], fp_[1], fp_[2])
    c.alpha_composite(affine_place(rig["core_torso"], t_piv, t_piv, lean))
    render_leg(c, near_hip, rig["near_thigh"], rig["near_thigh_len"], rig["near_shin"], rig["near_shin_len"], rig["near_boot"], rig["near_kp"], np_[0], np_[1], np_[2])
    c.alpha_composite(affine_place(rig["belt"], t_piv, t_piv, lean))
    # Foreground cyan shield floats gently in sync with hydraulic stride (never sliced!)
    sdx = 2.0 * math.sin(4.0 * math.pi * k / 16.0)
    sdy = 5.0 * abs(math.sin(2.0 * math.pi * k / 16.0))
    c.alpha_composite(affine_place(rig["cyan_shield"], (360.0, 250.0), (360.0 + sdx, 250.0 + sdy), lean * 0.4))
    return pin_ground(c, E02_AIR.get(k, 0))


# ==============================================================================
# 1C. E03 Cyber Ninja Rig (reverse-held katana locked throughout run!)
# ==============================================================================
def build_e03_rig() -> dict:
    a = uea.clean_green_spill(uea.load_rgba("E03_cyber_ninja_a.png"))
    yy, xx = np.mgrid[:H, :W]
    al = a[:, :, 3] > 60
    r, g, b = a[:, :, 0].astype(int), a[:, :, 1].astype(int), a[:, :, 2].astype(int)
    lum = 0.299 * r + 0.587 * g + 0.114 * b

    # 1. Scarf tails (twin magenta ribbons x=16..272, y=86..196, excluding white hood x>258)
    is_mag_sc = (r > g + 42) & (b > 95) & (r > 120)
    sc_box = al & (xx >= 16) & (xx <= 272) & (yy >= 86) & (yy <= 198)
    # Exclude white hood top/right
    is_hood = (lum > 180) & (xx > 250) & (r - g < 40)
    sc_core = sc_box & is_mag_sc & (~is_hood)
    sc_core = ndimage.binary_dilation(sc_core, iterations=1) & sc_box & (is_mag_sc | (lum < 58)) & (~is_hood)
    scarf_raw = crop_mask(a, keep_cc(sc_core, 500))
    # Bridge neatly into neck wrap (282, 172)
    sd = ImageDraw.Draw(scarf_raw)
    sd.polygon([(242, 152), (288, 162), (288, 178), (242, 174)], fill=(214, 52, 152, 255))
    sd.line([(242, 152), (288, 162)], fill=(24, 12, 34, 255), width=2)
    sd.line([(242, 174), (288, 178)], fill=(24, 12, 34, 255), width=2)

    # 2. Offhand arm + forward pink kunai (x=326..496, y=224..326)
    off_m = al & (xx >= 326) & (xx <= 496) & (yy >= 224) & (yy <= 326) & (~((xx < 350) & (yy > 304)))
    offhand = crop_mask(a, keep_cc(off_m, 80))

    # 3. Pauldron cap (white right shoulder guard x=228..278, y=160..206)
    p_ell = ((xx - 256.0) / 26.0) ** 2 + ((yy - 182.0) / 24.0) ** 2
    pauldron = crop_mask(a, keep_cc(al & (p_ell <= 1.0) & (~((r > g + 70) & (yy < 172))), 60))

    # 4. Right arm + reverse-held katana (x=14..268, y=156..318), keeping blade/hilt/white arm, excluding scarf & rear leg
    kat_zone = al & (xx >= 14) & (xx <= 264) & (yy >= 160) & (yy <= 322)
    is_scarf_top = (yy < 184) & (xx > 120) & (r > g + 60)
    is_rear_leg = (xx < 126) & (yy > 286)
    is_thigh_cut = (xx > 192) & (yy > 286) & (lum > 70) & (r - g < 55)
    # Also exclude upper chest/hood right of x=240 above y=195
    is_chest_r = (xx > 246) & (yy < 205)
    # Keep blade pixels sweeping across rear/upper thigh using diagonal ribbon line!
    kat_m = kat_zone & (~is_scarf_top) & (~is_rear_leg) & (~is_thigh_cut) & (~is_chest_r)
    # Remove any small separated lower dark trouser fragment
    # Note: white arm + katana are connected at hand (178, 266) -> pivot (248, 184)
    right_arm_kat = crop_mask(a, keep_cc(kat_m, 120))

    # 5. Belt cap (x=212..298, y=268..312)
    belt = add_outline(crop_mask(a, keep_cc(al & (xx >= 212) & (xx <= 298) & (yy >= 268) & (yy <= 312), 80)), iters=1)

    # 6. Core torso: FULL hood, mask, glowing pink eyes (extends to x=394!), neck wrap, chest
    torso_m = al & (xx >= 204) & (xx <= 398) & (yy >= 88) & (yy <= 304)
    torso_m &= ~((xx < 248) & (yy < 176) & (r > g + 50))  # trim twin scarf tails
    torso_m &= ~((xx < 236) & (yy >= 176))  # trim rear arm & katana
    torso_m &= ~((xx > 342) & (yy > 228))  # trim offhand arm (below hood/face!)
    torso = add_outline(crop_mask(a, keep_cc(torso_m, 200)), iters=1)

    # 7. Front right leg (white-magenta thigh, shin, tabi boot, angular kneepad)
    th_m = al & (xx >= 220) & (xx <= 378) & (yy >= 282) & (yy <= 372) & (~((xx < 242) & (yy > 346)))
    th_norm, th_len = norm_seg(crop_mask(a, keep_cc(th_m, 600)), (250.0, 298.0), (354.0, 348.0))
    th_norm = put_under_cap(th_norm, (140.0, 90.0), 23.0, (42, 34, 68, 255))
    th_norm = put_under_cap(th_norm, (140.0, 90.0 + th_len), 20.0, (42, 34, 68, 255))

    sh_m = al & (xx >= 326) & (xx <= 440) & (yy >= 340) & (yy <= 468)
    sh_norm, sh_len = norm_seg(crop_mask(a, keep_cc(sh_m, 150)), (354.0, 348.0), (414.0, 460.0))
    sh_norm = put_under_cap(sh_norm, (140.0, 90.0), 20.0, (42, 34, 68, 255))
    sh_norm = put_under_cap(sh_norm, (140.0, 90.0 + sh_len), 16.0, (42, 34, 68, 255))

    bt_m = al & (xx >= 370) & (xx <= 482) & (yy >= 442) & (yy <= 496)
    bt_norm = affine_place(crop_mask(a, keep_cc(bt_m, 120)), (414.0, 460.0), (140.0, 90.0), 0.0, out_size=(280, 280))
    bt_norm = put_under_cap(bt_norm, (140.0, 90.0), 15.0, (42, 34, 68, 255))

    kp_m = al & (xx >= 328) & (xx <= 376) & (yy >= 328) & (yy <= 386)
    kp_norm = affine_place(crop_mask(a, keep_cc(kp_m, 80)), (354.0, 348.0), (140.0, 90.0), 0.0, out_size=(280, 280))

    return {
        "a": a,
        "scarf_raw": scarf_raw, "scarf_pivot": (280.0, 170.0),
        "offhand": offhand,
        "core_torso": torso,
        "pauldron": pauldron,
        "right_arm_kat": right_arm_kat,
        "belt": belt,
        "near_thigh": th_norm, "near_thigh_len": th_len,
        "near_shin": sh_norm, "near_shin_len": sh_len,
        "near_boot": bt_norm, "near_kp": kp_norm,
        "far_thigh": shade_leg(th_norm, 0.66, (0.86, 0.84, 1.12)), "far_thigh_len": th_len,
        "far_shin": shade_leg(sh_norm, 0.66, (0.86, 0.84, 1.12)), "far_shin_len": sh_len,
        "far_boot": shade_leg(bt_norm, 0.66, (0.86, 0.84, 1.12)), "far_kp": shade_leg(kp_norm, 0.66, (0.86, 0.84, 1.12)),
    }


def animate_ninja_scarf(scarf_im: Image.Image, pivot: tuple[float, float], k: int, n_frames: int = 16) -> Image.Image:
    arr = np.array(scarf_im.convert("RGBA"))
    h, w, _ = arr.shape
    out = np.zeros_like(arr)
    phase = 4.0 * math.pi * k / float(n_frames)
    px, _ = pivot
    ys, xs = np.where(arr[:, :, 3] > 0)
    if len(xs) == 0:
        return scarf_im.copy()
    span = max(1.0, px - float(xs.min()))
    for x in range(int(xs.min()), int(xs.max()) + 1):
        t = np.clip((px - float(x)) / span, 0.0, 1.0)
        dy = int(round(math.sin(phase - t * 4.2) * (15.5 * (t ** 1.15)) - 3.0 * t))
        col_m = arr[:, x, 3] > 0
        if not np.any(col_m):
            continue
        sys_y = np.where(col_m)[0]
        dys = sys_y + dy
        valid = (dys >= 0) & (dys < h)
        out[dys[valid], x] = arr[sys_y[valid], x]
    return Image.fromarray(out, "RGBA")


def render_e03_frame(rig: dict, k: int) -> Image.Image:
    c = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    lean = 1.8 * math.sin(4.0 * math.pi * k / 16.0)
    t_piv = (256.0, 294.0)
    far_hip, near_hip = (260.0, 300.0), (242.0, 300.0)
    np_, fp_ = E03_GAIT[k], E03_GAIT[(k + 8) % 16]
    sdx, sdy = rot_vec(252.0 - t_piv[0], 184.0 - t_piv[1], lean)
    sh_dst = (t_piv[0] + sdx, t_piv[1] + sdy)

    # 1. Twin magenta whipping scarf (back)
    sc_w = animate_ninja_scarf(rig["scarf_raw"], rig["scarf_pivot"], k, 16)
    c.alpha_composite(affine_place(sc_w, rig["scarf_pivot"], (sh_dst[0] + 24.0, sh_dst[1] - 12.0), lean * 0.5))
    # 2. Forward kunai offhand arm (back-right)
    off_deg = 5.0 * math.sin(2.0 * math.pi * (k + 2) / 16.0)
    c.alpha_composite(affine_place(rig["offhand"], (332.0, 236.0), (332.0, 236.0), off_deg))
    # 3. Far leg (0.66x indigo-shadow)
    render_leg(c, far_hip, rig["far_thigh"], rig["far_thigh_len"], rig["far_shin"], rig["far_shin_len"], rig["far_boot"], rig["far_kp"], fp_[0], fp_[1], fp_[2])
    # 4. Core torso (hood, eyes, chest)
    c.alpha_composite(affine_place(rig["core_torso"], t_piv, t_piv, lean))
    # 5. Near leg (1.0x bright white-magenta)
    render_leg(c, near_hip, rig["near_thigh"], rig["near_thigh_len"], rig["near_shin"], rig["near_shin_len"], rig["near_boot"], rig["near_kp"], np_[0], np_[1], np_[2])
    # 6. Belt cap
    c.alpha_composite(affine_place(rig["belt"], t_piv, t_piv, lean))
    # 7. Reverse-held katana & right arm (stays reverse-held entire run!)
    kat_deg = -4.0 + 6.0 * math.sin(2.0 * math.pi * k / 16.0)
    c.alpha_composite(affine_place(rig["right_arm_kat"], (248.0, 184.0), sh_dst, kat_deg))
    # 8. Shoulder pauldron cap
    c.alpha_composite(affine_place(rig["pauldron"], (256.0, 182.0), sh_dst, lean))
    return pin_ground(c, E03_AIR.get(k, 0))


# ==============================================================================
# Pack, Preview & Export Helper
# ==============================================================================
def build_mob_21f(code: str, stem: str, fw: int, fh: int, rig: dict, render_fn, src_b: str, src_c: str, waist_y: int, move_anim: str, move_fps: float, idle_fps: float, attack_cfg: dict) -> tuple[dict, list[Image.Image]]:
    a = rig["a"]
    b = uea.clean_green_spill(uea.load_rgba(src_b))
    c = uea.clean_green_spill(uea.load_rgba(src_c))

    raw_16 = [np.array(render_fn(rig, k)) for k in range(16)]

    # Compute uniform src_scale & anchor_x across ALL 21 frames so 0px jump between idle/move/attack!
    bb_a = Image.fromarray(a, "RGBA").getchannel("A").getbbox()
    bb_c = Image.fromarray(c, "RGBA").getchannel("A").getbbox()
    max_w = max(bb_c[2] - bb_c[0], max(Image.fromarray(f, "RGBA").getchannel("A").getbbox()[2] - Image.fromarray(f, "RGBA").getchannel("A").getbbox()[0] for f in raw_16))
    max_h = max(bb_a[3] - bb_a[1], bb_c[3] - bb_c[1])
    src_scale = min((fh - 8) / max(1, bb_a[3] - bb_a[1]), (fw - 6) / max(1, max_w), (fh - 6) / max(1, max_h))
    anchor_x = (bb_a[0] + bb_a[2]) * 0.5
    dst_anchor = (fw * 0.5, float(fh))

    def pack(arr_512: np.ndarray) -> Image.Image:
        return uea.fit_to_frame(arr_512, fw, fh, src_scale, (anchor_x, 496.0), dst_anchor)

    raw_all = list(raw_16)
    # 16..19: existing 4-stage attack sequence!
    if code == "E02":
        raw_all.extend([
            uea.build_crouch_pose(a, waist_y, 12, -10),
            uea.add_glow_orb(uea.build_crouch_pose(a, waist_y, 20, -16), (370, 250), 34, (40, 228, 255)),
            uea.add_glow_orb(uea.build_crouch_pose(b, waist_y, 22, 18), (390, 240), 46, (85, 242, 255)),
            c,
        ])
    elif code == "E03":
        raw_all.extend([
            uea.build_crouch_pose(a, waist_y, 24, -18),
            uea.add_glow_orb(uea.build_crouch_pose(b, waist_y, 32, -26), (178, 285), 24, (255, 65, 175)),
            uea.add_glow_orb(uea.build_crouch_pose(a, waist_y, 28, 28), (345, 275), 32, (255, 95, 195)),
            c,
        ])
    elif code == "E05":
        raw_all.extend([
            uea.build_crouch_pose(a, waist_y, 10, -4),
            uea.add_glow_orb(uea.build_crouch_pose(a, waist_y, 16, -8), (290, 92), 24, (58, 176, 255)),
            uea.add_glow_orb(uea.build_crouch_pose(b, waist_y, 18, -10), (312, 72), 36, (105, 224, 255)),
            c,
        ])
    # 20: subtle breathing idle
    raw_all.append(uea.build_breathing_idle(a, waist_y, dy=5))

    frames = [pack(f) for f in raw_all]
    anims = {"idle": ([0, 20], True, idle_fps), move_anim: (list(range(16)), True, move_fps)}
    anims.update(attack_cfg)
    meta = None
    if "--preview-only" not in sys.argv:
        meta = uea.save_sheet_and_tres(code, stem, frames, fw, fh, airborne=False, animations=anims)
    return meta, frames[:16]


def save_rig_parts(rigs: dict, out_path: str) -> None:
    rows = []
    for code, parts in [
        ("E05", [("torso", rigs["E05"]["core_torso"]), ("paul", rigs["E05"]["pauldron"]), ("rarm", rigs["E05"]["right_arm"]), ("belt", rigs["E05"]["belt"]), ("th", rigs["E05"]["near_thigh"]), ("sh", rigs["E05"]["near_shin"]), ("bt", rigs["E05"]["near_boot"]), ("kp", rigs["E05"]["near_kp"])]),
        ("E02", [("torso", rigs["E02"]["core_torso"]), ("shld", rigs["E02"]["cyan_shield"]), ("belt", rigs["E02"]["belt"]), ("th", rigs["E02"]["near_thigh"]), ("fth", rigs["E02"]["far_thigh"]), ("sh", rigs["E02"]["near_shin"]), ("bt", rigs["E02"]["near_boot"]), ("kp", rigs["E02"]["near_kp"])]),
        ("E03", [("torso", rigs["E03"]["core_torso"]), ("scrf", rigs["E03"]["scarf_raw"]), ("offh", rigs["E03"]["offhand"]), ("rkat", rigs["E03"]["right_arm_kat"]), ("belt", rigs["E03"]["belt"]), ("th", rigs["E03"]["near_thigh"]), ("sh", rigs["E03"]["near_shin"]), ("bt", rigs["E03"]["near_boot"])]),
    ]:
        rows.append((code, parts))
    cw, ch = 160, 160
    sheet = Image.new("RGBA", (cw * 8, ch * 3), (26, 30, 44, 255))
    d = ImageDraw.Draw(sheet)
    for r_i, (code, parts) in enumerate(rows):
        for c_i, (nm, im) in enumerate(parts):
            bb = im.getchannel("A").getbbox()
            if bb:
                crop = im.crop(bb)
                sc = min((cw - 16) / crop.width, (ch - 26) / crop.height)
                cr = crop.resize((max(1, int(crop.width * sc)), max(1, int(crop.height * sc))), Image.Resampling.NEAREST)
                ox, oy = c_i * cw, r_i * ch
                sheet.alpha_composite(cr, (ox + (cw - cr.width) // 2, oy + 20 + (ch - 26 - cr.height) // 2))
            d.text((c_i * cw + 6, r_i * ch + 4), f"{code} {nm}", fill=(255, 240, 150, 255))
    sheet.convert("RGB").save(out_path)


def save_run_16f_preview(strips: list[tuple[str, list[Image.Image], int, int]], out_path: str) -> None:
    # 3 monsters x 16 frames (8 cols x 2 rows per monster = 6 rows total), 1.5x NEAREST on dark canvas
    cw, ch = 224, 206
    cols = 8
    sheet = Image.new("RGBA", (cw * cols, ch * 6), (22, 26, 38, 255))
    d = ImageDraw.Draw(sheet)
    for m_i, (label, frames, fw, fh) in enumerate(strips):
        scale = min(1.45, (cw - 12) / fw, (ch - 32) / fh)
        nw, nh = int(round(fw * scale)), int(round(fh * scale))
        for k, fim in enumerate(frames):
            ox = (k % cols) * cw
            oy = (m_i * 2 + k // cols) * ch
            gy = oy + ch - 14
            d.line([(ox, gy), (ox + cw, gy)], fill=(70, 245, 120, 200), width=2)
            fr_s = fim.resize((nw, nh), Image.Resampling.NEAREST)
            sheet.alpha_composite(fr_s, (ox + (cw - nw) // 2, gy - nh))
            d.text((ox + 6, oy + 4), f"{label} f{k:02d}", fill=(255, 245, 180, 255))
    sheet.convert("RGB").save(out_path)


def main() -> None:
    rigs = {
        "E05": build_e05_rig(),
        "E02": build_e02_rig(),
        "E03": build_e03_rig(),
    }
    save_rig_parts(rigs, os.path.join(STAGE_DIR, "mobs3_rig_parts.png"))

    m5, f5 = build_mob_21f(
        "E05", "e05_mortar", 120, 112, rigs["E05"], render_e05_frame,
        "E05_mortar_b.png", "E05_mortar_c.png", waist_y=316,
        move_anim="walk", move_fps=21.0, idle_fps=4.0,
        attack_cfg={"fire_mortar": ([16, 17, 18, 19], False, 5.2)},
    )
    m2, f2 = build_mob_21f(
        "E02", "e02_heavy_shield", 132, 132, rigs["E02"], render_e02_frame,
        "E02_heavy_shield_b.png", "E02_heavy_shield_c.png", waist_y=292,
        move_anim="walk", move_fps=21.0, idle_fps=4.0,
        attack_cfg={"bash_windup": ([16, 17, 18], False, 5.2), "bash_charge": ([18, 19, 18], True, 14.0)},
    )
    m3, f3 = build_mob_21f(
        "E03", "e03_cyber_ninja", 140, 120, rigs["E03"], render_e03_frame,
        "E03_cyber_ninja_b.png", "E03_cyber_ninja_c.png", waist_y=295,
        move_anim="run", move_fps=24.0, idle_fps=4.5,
        attack_cfg={"telegraph": ([16, 17, 18], False, 6.5), "iaido_dash": ([18, 19, 19], True, 16.0)},
    )

    save_run_16f_preview([("E05", f5, 120, 112), ("E02", f2, 132, 132), ("E03", f3, 140, 120)], os.path.join(STAGE_DIR, "mobs3_run_16f_preview.png"))
    print("Saved mobs3_rig_parts.png and mobs3_run_16f_preview.png")

    if "--preview-only" not in sys.argv:
        atlas = json.load(open(ATLAS_JSON, encoding="utf-8"))
        atlas["E05"] = m5
        atlas["E02"] = m2
        atlas["E03"] = m3
        with open(ATLAS_JSON, "w", encoding="utf-8", newline="\n") as f:
            json.dump(atlas, f, ensure_ascii=False, indent=2)
        print("Updated enemy_atlas.json for E05, E02, E03")


if __name__ == "__main__":
    main()
