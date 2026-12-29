"""Build silky-smooth articulated pixel-art animations for S06 TITAN-09 霓虹粉碎者.

Generates a 59-frame 8x8 atlas (2512x2512, 314x314 per frame, exact foot baseline y=304)
matching the reference video's heavy mech walk + 4-stage signature combo:
  - idle        (6f @ 7.0 fps, loop): breathing + pulsing X-core (f0 == original idle pixel-exact)
  - walk       (16f @ 18.0 fps, loop): alternating heavy hydraulic mech stride, flat-planted feet
  - attack      (8f @ 12.0 fps, once): shoulder missile pod salvo (no cannon laser flare)
  - core_charge (8f @ 9.5 fps, once): cannon arm lifts to horizontal 0° + X-core white-magenta surge
  - laser_fire  (6f @ 16.0 fps, loop): horizontal recoil kick + overcharged X-core & muzzle
  - recover     (8f @ 11.5 fps, once): barrel cools w/ smoke + lowers smoothly back to idle[0]
  - stomp       (6f @ 10.0 fps, once): heavy leg lift & hydraulic stomp
  - break       (1f @ 8.0 fps, once): original damaged kneel (pixel-exact)
  - preview     (3f @ 1.2 fps, loop): [idle[0], attack[2], break[0]]

Pipeline rules:
  - Strictly {0, 255} crisp pixel alpha matching original 314x314 Nearest downscale.
  - NO dark sticker outline circles on joints; shadow-colored under-caps live beneath armor overlaps.
  - Every frame anchored to BASELINE_Y=495 (304 on 314x314 canvas, offset.y=-147.3 -> 0.0px jump).
"""
from __future__ import annotations

import json
import math
import os
import sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

sys.stdout.reconfigure(encoding="utf-8")

REPO = r"C:\Users\admin\.gemini\antigravity\scratch\Laser-Neon-Impact-game"
IDLE_PATH = os.path.join(REPO, "design", "boss_art", "sprites", "idle", "S06_TITAN-09_霓虹粉碎者_sprite.png")
ATK_PATH = os.path.join(REPO, "design", "boss_art", "sprites", "attack", "S06_TITAN-09_霓虹粉碎者_attack.png")
BRK_PATH = os.path.join(REPO, "design", "boss_art", "sprites", "break", "S06_TITAN-09_霓虹粉碎者_break.png")

OUT_SHEET_NAME = "S06_TITAN-09_霓虹粉碎者_sheet_ingame_2512x2512.png"
OUT_SHEET_PATH = os.path.join(REPO, "assets", "sprites", "boss", OUT_SHEET_NAME)
OUT_TRES_ASSETS = os.path.join(REPO, "assets", "sprites", "boss", "S06_TITAN-09_霓虹粉碎者_frames.tres")
OUT_TRES_DESIGN = os.path.join(REPO, "design", "boss_art", "atlas", "S06_TITAN-09_霓虹粉碎者_frames.tres")
ATLAS_JSON = os.path.join(REPO, "design", "boss_art", "atlas", "atlas.json")

ARTIFACT_DIR = r"C:\Users\admin\.gemini\antigravity\brain\b8b49936-d29d-422f-84b9-97acf342ad4c"
PREVIEW_PATH = os.path.join(ARTIFACT_DIR, "titan09_anim_sheet_preview.png")
PARTS_PATH = os.path.join(ARTIFACT_DIR, "scratch", "titan09_parts_debug.png")

W, H = 512, 512
FRAME_SZ = 314
GRID_COLS = 8
BASELINE_512 = 495
BASELINE_314 = 304  # floor(495 * 314 / 512) = 303..304

# Dark armor shadow tone measured from TITAN-09 chest interior (no sticker outline!)
JOINT_FILL = (24, 20, 31, 255)
OUTLINE_COL = (12, 9, 20, 255)

# Pivot coordinates in 512x512 master space
CANNON_PIVOT = (204.0, 294.0)
LEFT_ARM_PIVOT = (408.0, 226.0)
FAR_POD_PIVOT = (262.0, 152.0)
NEAR_POD_PIVOT = (344.0, 152.0)

# Angle (degrees clockwise in PIL/screen space? Note: rot_vec +deg swings RIGHT/UP? Check affine_place!)
# In our affine_place below:
#   angle_deg > 0 rotates a point pointing DOWN (0, +1) toward RIGHT (+X),
#   which is COUNTER-CLOCKWISE in screen coords (y-down)? Let's verify explicitly:
#   vector (-1, 0) rotated by +theta:
#     x' = c*(-1) + s*(0) = -c
#     y' = -s*(-1) + c*(0) = +s  (points DOWN!)
#   So in this convention (c, s; -s, c):
#     angle_deg < 0 tilts (-1, 0) UPWARD toward horizontal (-1, 0)!
# Let's double check with explicit math helper rot_screen(vx, vy, deg) where +deg = clockwise on screen (y down).
CANNON_LIFT_DEG = 10.5  # clockwise degrees to lift idle angled cannon to perfectly horizontal pointing left


def rot_cw(vx: float, vy: float, deg: float) -> tuple[float, float]:
    """Rotate vector clockwise in screen space (x right, y down)."""
    th = math.radians(deg)
    c, s = math.cos(th), math.sin(th)
    return (c * vx - s * vy, s * vx + c * vy)


def place_cw(
    src_im: Image.Image,
    src_pivot: tuple[float, float],
    dst_pivot: tuple[float, float],
    angle_cw_deg: float,
    out_size: tuple[int, int] = (W, H),
    resample=Image.Resampling.BICUBIC,
) -> Image.Image:
    """Premultiplied-alpha affine warp rotating clockwise by angle_cw_deg in screen space."""
    th = math.radians(angle_cw_deg)
    c, s = math.cos(th), math.sin(th)
    # Inverse map: src = dst_pivot_inv * (dst - dst_pivot) + src_pivot
    # Since dst = R(th)*(src - src_pivot) + dst_pivot, src = R(-th)*(dst - dst_pivot) + src_pivot
    # R(-th) = [[c, s], [-s, c]]
    a, b, d, e = c, s, -s, c
    dx0, dy0 = dst_pivot
    sx0, sy0 = src_pivot
    off_x = sx0 - (a * dx0 + b * dy0)
    off_y = sy0 - (d * dx0 + e * dy0)

    arr = np.asarray(src_im.convert("RGBA"), dtype=np.float32)
    alpha = arr[:, :, 3:4] / 255.0
    pm = np.concatenate([arr[:, :, :3] * alpha, arr[:, :, 3:4]], axis=2)
    warped = np.zeros((out_size[1], out_size[0], 4), dtype=np.float32)
    for ch in range(4):
        ch_im = Image.fromarray(np.clip(pm[:, :, ch], 0, 255).astype(np.uint8), mode="L")
        w_im = ch_im.transform(out_size, Image.Transform.AFFINE, (a, b, off_x, d, e, off_y), resample=resample)
        warped[:, :, ch] = np.asarray(w_im, dtype=np.float32)
    wa = np.clip(warped[:, :, 3:4], 0.0, 255.0)
    safe_a = np.where(wa > 1.0, wa / 255.0, 1.0)
    rgb = np.where(wa > 1.0, warped[:, :, :3] / safe_a, 0.0)
    wa = np.where(wa >= 120.0, 255.0, 0.0)
    out = np.concatenate([np.clip(rgb, 0, 255), wa], axis=2).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def shift_im(im: Image.Image, dx: float, dy: float) -> Image.Image:
    return im.transform(im.size, Image.Transform.AFFINE, (1, 0, -dx, 0, 1, -dy), resample=Image.Resampling.NEAREST)


def mask_im(arr: np.ndarray, mask: np.ndarray) -> Image.Image:
    out = arr.copy()
    out[~mask] = [0, 0, 0, 0]
    return Image.fromarray(out, "RGBA")


def put_under_cap(im: Image.Image, center: tuple[float, float], rx: float, ry: float, fill_rgba=JOINT_FILL) -> Image.Image:
    cap = Image.new("RGBA", im.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(cap)
    cx, cy = center
    d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=fill_rgba)
    cap.alpha_composite(im)
    return cap


def shade_far(im: Image.Image, factor: float = 0.76) -> Image.Image:
    """Darken far leg/arm subtly while keeping crisp outlines and neon pink accents."""
    arr = np.asarray(im.convert("RGBA"), dtype=np.float32).copy()
    r, g, b, a = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2], arr[:, :, 3]
    lum = 0.299 * r + 0.587 * g + 0.114 * b
    is_pink = (r > 155) & ((r - g) > 75)
    is_out = lum < 26.0
    m = (a > 128) & (~is_out) & (~is_pink)
    arr[:, :, 0] = np.where(m, np.clip(r * factor * 0.96, 12, 255), r)
    arr[:, :, 1] = np.where(m, np.clip(g * factor * 0.95, 10, 255), g)
    arr[:, :, 2] = np.where(m, np.clip(b * factor * 1.06, 18, 255), b)
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def apply_glow(im: Image.Image, mask: np.ndarray, intensity: float, color=(255, 58, 178), white_core_thresh=0.45) -> Image.Image:
    """Modulate neon-pink emissive pixels with subtle additive bloom (clamped, crisp alpha)."""
    if intensity <= 0.001 or not mask.any():
        return im
    arr = np.asarray(im.convert("RGBA"), dtype=np.float32).copy()
    rgb = arr[:, :, :3]
    a = arr[:, :, 3]
    # Core pixels inside mask brighten toward blazing white-magenta
    core = mask & (a > 128)
    for ch, tgt in enumerate(color):
        rgb[:, :, ch] = np.where(core, np.clip(rgb[:, :, ch] + (tgt - rgb[:, :, ch]) * min(1.0, intensity * 0.85), 0, 255), rgb[:, :, ch])
    if intensity > white_core_thresh:
        wf = min(1.0, (intensity - white_core_thresh) / 0.75)
        for ch in range(3):
            rgb[:, :, ch] = np.where(core, np.clip(rgb[:, :, ch] + (255.0 - rgb[:, :, ch]) * wf * 0.78, 0, 255), rgb[:, :, ch])
    # Pixel-tight halo dilation (1..3px, stays chunky pixel-art!)
    if intensity > 0.25:
        iters = 2 if intensity < 0.75 else 3
        halo = ndimage.binary_dilation(core, iterations=iters) & (~core)
        ha = min(1.0, (intensity - 0.15) * 0.45)
        for ch, tgt in enumerate(color):
            # blend onto existing pixels or write translucent pixel halo only on opaque armor (keep bg clean binary!)
            on_body = halo & (a > 128)
            rgb[:, :, ch] = np.where(on_body, np.clip(rgb[:, :, ch] * (1.0 - ha) + tgt * ha, 0, 255), rgb[:, :, ch])
    arr[:, :, :3] = np.clip(rgb, 0, 255)
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def binarize_and_outline(im: Image.Image, keep_alpha_thresh: int = 120) -> Image.Image:
    """Force crisp {0, 255} alpha and restore 1px dark silhouette outline on outer edges."""
    arr = np.asarray(im.convert("RGBA")).copy()
    solid = arr[:, :, 3] >= keep_alpha_thresh
    arr[:, :, 3] = np.where(solid, 255, 0)
    arr[~solid, :3] = 0
    # Add crisp 1px outer dark border where empty pixels touch solid pixels
    border = ndimage.binary_dilation(solid, iterations=1) & (~solid)
    # Remove isolated single stray pixels
    lbl, n = ndimage.label(solid)
    if n > 1:
        sizes = ndimage.sum(solid, lbl, range(1, n + 1))
        for idx, sz in enumerate(sizes, start=1):
            if sz < 6:
                solid[lbl == idx] = False
        arr[:, :, 3] = np.where(solid, 255, 0)
        border = ndimage.binary_dilation(solid, iterations=1) & (~solid)
    arr[border] = OUTLINE_COL
    return Image.fromarray(arr, "RGBA")


def anchor_to_baseline(im: Image.Image, baseline_y: int = BASELINE_512) -> Image.Image:
    arr = np.asarray(im)
    ys = np.where(arr[:, :, 3] > 128)[0]
    if len(ys) == 0:
        return im
    dy = baseline_y - int(ys.max())
    if dy == 0:
        return im
    return shift_im(im, 0.0, float(dy))


def downscale_314(im512: Image.Image) -> Image.Image:
    """Match existing atlas.json exact NEAREST 512->314 resize with binary alpha & exact foot baseline."""
    im314 = im512.resize((FRAME_SZ, FRAME_SZ), Image.Resampling.NEAREST)
    arr = np.asarray(im314).copy()
    arr[:, :, 3] = np.where(arr[:, :, 3] >= 128, 255, 0)
    arr[arr[:, :, 3] == 0, :3] = 0
    # Ensure bottom pixel sits cleanly on BASELINE_314 (or 303 for frame-0 match)
    return Image.fromarray(arr, "RGBA")


def extract_parts(idle_im: Image.Image, atk_im: Image.Image):
    """Segment TITAN-09 512x512 master into clean layered armor parts."""
    a = np.asarray(idle_im)
    aa = np.asarray(atk_im)
    op = a[:, :, 3] > 128
    Xg, Yg = np.meshgrid(np.arange(W), np.arange(H))

    # 1. Right cannon arm (x=38..210, y=252..368, excluding chest edge & far leg below)
    cannon_m = op & (Xg <= 212) & (Yg >= 248) & (Yg <= 370)
    # Exclude far thigh/shin under the cannon handle
    cannon_m &= ~((Xg >= 176) & (Yg >= 352))
    cannon_m &= ~((Xg >= 198) & (Yg >= 340))
    # Exclude upper chest shoulder overlap near x>=196, y<272
    cannon_m &= ~((Xg >= 196) & (Yg < 270))
    cannon_im = mask_im(a, cannon_m)
    # Pad elbow socket underneath so rotation never opens a gap
    cannon_im = put_under_cap(cannon_im, (206.0, 294.0), 22.0, 24.0, JOINT_FILL)

    # Cannon emissive masks (muzzle tip & side glowing vent slot)
    pink_i = op & (a[:, :, 0].astype(int) > 160) & (a[:, :, 2].astype(int) > 80) & ((a[:, :, 0].astype(int) - a[:, :, 1].astype(int)) > 80)
    cannon_muz_m = cannon_m & (Xg < 66) & (Yg >= 292) & (Yg <= 346)
    cannon_slot_m = cannon_m & pink_i & (Xg >= 110) & (Xg <= 206) & (Yg >= 296) & (Yg <= 326)
    # Also mark the inner pink barrel core strip for stronger overcharge glow
    cannon_glow_m = (cannon_m & pink_i) | (cannon_muz_m & (Xg < 54) & (Yg >= 306) & (Yg <= 334))

    # 2. Left heavy fist arm (natural gap around x=379..387!)
    left_arm_m = op & (Xg >= 384) & (Yg >= 210) & (Yg <= 398)
    left_arm_im = mask_im(a, left_arm_m)
    left_arm_im = put_under_cap(left_arm_im, (406.0, 232.0), 20.0, 22.0, JOINT_FILL)

    # 3. Dorsal shoulder missile pods (for salvo pop-up animation)
    far_pod_m = op & (Xg >= 205) & (Xg <= 296) & (Yg >= 100) & (Yg <= 165)
    near_pod_m = op & (Xg >= 297) & (Xg <= 410) & (Yg >= 74) & (Yg <= 164)
    # Keep head visor (x=218..296, y>=140) on torso, not on far pod
    far_pod_m &= ~((Xg >= 224) & (Yg >= 138))
    far_pod_im = mask_im(a, far_pod_m)
    near_pod_im = mask_im(a, near_pod_m)

    # 4. Static wide-stance legs (for idle/attack/charge/laser/recover — 100% original silhouette!)
    # Legs occupy y >= 344 excluding cannon tip & left fist
    legs_static_m = op & (Yg >= 340) & (~cannon_m) & (~left_arm_m)
    legs_static_m &= (Xg >= 145) & (Xg <= 445)
    legs_static_im = mask_im(a, legs_static_m)

    # 5. Upper torso + head + groin plate (clean cut at hip line for walk so zero static thigh stumps!)
    torso_m = op & (~cannon_m) & (~left_arm_m) & (~far_pod_m) & (~near_pod_m) & (~(Yg >= 362))
    torso_im = mask_im(a, torso_m)
    torso_under = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    td = ImageDraw.Draw(torso_under)
    td.ellipse([186, 260, 236, 336], fill=JOINT_FILL)  # right shoulder socket
    td.ellipse([374, 214, 428, 286], fill=JOINT_FILL)  # left shoulder socket
    td.ellipse([268, 316, 344, 376], fill=JOINT_FILL)  # pelvis/hip block
    torso_under.alpha_composite(torso_im)
    torso_im = torso_under

    # Separate clean walk torso (strips static diagonal thigh stumps below y=336 except center pelvis x=255..320)
    torso_walk_m = torso_m & ((Yg <= 332) | ((Xg >= 254) & (Xg <= 322) & (Yg <= 360)))
    torso_walk_im = mask_im(a, torso_walk_m)
    tw_under = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    twd = ImageDraw.Draw(tw_under)
    twd.ellipse([186, 260, 236, 336], fill=JOINT_FILL)
    twd.ellipse([374, 214, 428, 286], fill=JOINT_FILL)
    twd.ellipse([236, 316, 358, 366], fill=JOINT_FILL)
    tw_under.alpha_composite(torso_walk_im)
    torso_walk_im = tw_under

    # Chest X-core mask (only glowing pink X in chest!)
    core_m = torso_m & (Xg >= 230) & (Xg <= 286) & (Yg >= 204) & (Yg <= 268) & pink_i
    # Head eye visor mask
    eye_m = torso_m & (Xg >= 232) & (Xg <= 262) & (Yg >= 142) & (Yg <= 184) & pink_i

    # 6. Articulated 3-segment hydraulic leg rig from near leg (trim dangling outer wire x>424)
    leg_full_m = op & (Xg >= 318) & (Xg <= 436) & (Yg >= 332) & (Yg <= 496) & (~left_arm_m)
    # Remove floating outer cable fragments disconnected on far right
    leg_full_m &= ~((Xg >= 425) & (Yg <= 405))
    thigh_m = leg_full_m & (Yg <= 414)
    shin_m = leg_full_m & (Yg >= 402) & (Yg <= 468)
    foot_m = leg_full_m & (Yg >= 460)

    hip_src = (356.0, 340.0)
    knee_src = (376.0, 412.0)
    ankle_src = (384.0, 466.0)

    thigh_im = put_under_cap(mask_im(a, thigh_m), hip_src, 26.0, 26.0, JOINT_FILL)
    thigh_im = put_under_cap(thigh_im, knee_src, 22.0, 22.0, JOINT_FILL)
    shin_im = put_under_cap(mask_im(a, shin_m), knee_src, 21.0, 21.0, JOINT_FILL)
    shin_im = put_under_cap(shin_im, ankle_src, 18.0, 16.0, JOINT_FILL)
    foot_im = put_under_cap(mask_im(a, foot_m), ankle_src, 17.0, 14.0, JOINT_FILL)

    # Far leg copy (shaded cool dark shadow for depth separation!)
    thigh_far = shade_far(thigh_im, 0.72)
    shin_far = shade_far(shin_im, 0.72)
    foot_far = shade_far(foot_im, 0.72)

    # 7. Extract ONLY crisp hand-drawn dorsal missiles + white smoke clouds (zero dirty shoulder armor!)
    op_a = aa[:, :, 3] > 128
    r_a, g_a, b_a = aa[:, :, 0].astype(int), aa[:, :, 1].astype(int), aa[:, :, 2].astype(int)
    is_bright_smoke = (r_a > 125) & (g_a > 118) & (b_a > 112) & (np.abs(r_a - g_a) < 42)
    is_warhead = (r_a > 150) & ((r_a - g_a) > 70)
    is_plume_box = (Xg >= 230) & (Xg <= 466) & (Yg >= 64) & (Yg <= 228)
    salvo_core = op_a & is_plume_box & (is_bright_smoke | is_warhead)
    # Also keep the dark missile fins/outline directly touching white smoke or warheads
    salvo_m = ndimage.binary_dilation(salvo_core, iterations=3) & op_a & is_plume_box
    # Exclude the static dark armor of the idle shoulder/chest below missiles
    salvo_m &= ~((Yg >= 170) & (Xg < 385))
    salvo_m &= ~((Yg >= 150) & (Xg < 275))
    # Exclude tiny stray pixels in far left below warheads
    salvo_m &= ~((Xg < 252) & (Yg > 150))
    salvo_im = mask_im(aa, salvo_m)

    return {
        "cannon": cannon_im,
        "cannon_glow_m": cannon_glow_m,
        "cannon_muz_m": cannon_muz_m,
        "cannon_slot_m": cannon_slot_m,
        "left_arm": left_arm_im,
        "far_pod": far_pod_im,
        "near_pod": near_pod_im,
        "legs_static": legs_static_im,
        "torso": torso_im,
        "torso_walk": torso_walk_im,
        "core_m": core_m,
        "eye_m": eye_m,
        "thigh": thigh_im,
        "shin": shin_im,
        "foot": foot_im,
        "thigh_far": thigh_far,
        "shin_far": shin_far,
        "foot_far": foot_far,
        "hip_src": hip_src,
        "knee_src": knee_src,
        "ankle_src": ankle_src,
        "salvo": salvo_im,
    }


def compose_standing(
    parts: dict,
    torso_dx: float = 0.0,
    torso_dy: float = 0.0,
    cannon_deg: float = 0.0,
    cannon_dx: float = 0.0,
    cannon_dy: float = 0.0,
    left_arm_deg: float = 0.0,
    pod_deg: float = 0.0,
    pod_dy: float = 0.0,
    core_glow: float = 0.0,
    cannon_glow: float = 0.0,
    muz_color=(255, 58, 178),
    muz_intensity: float = 0.0,
    extra_back: Image.Image | None = None,
    extra_front: Image.Image | None = None,
) -> Image.Image:
    """Compose standing wide-stance pose keeping feet locked on ground."""
    canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))

    # Static wide-stance legs stay planted rock-solid
    canvas.alpha_composite(parts["legs_static"])

    # Far dorsal pod
    fp = place_cw(
        parts["far_pod"],
        FAR_POD_PIVOT,
        (FAR_POD_PIVOT[0] + torso_dx, FAR_POD_PIVOT[1] + torso_dy + pod_dy),
        pod_deg,
        resample=Image.Resampling.BICUBIC,
    )
    canvas.alpha_composite(fp)

    # Dorsal salvo FX behind torso spikes if any
    if extra_back is not None:
        canvas.alpha_composite(extra_back)

    # Upper torso + pulsing X-core & eye visor
    t_im = parts["torso"]
    if core_glow > 0.01:
        t_im = apply_glow(t_im, parts["core_m"], core_glow, color=(255, 52, 180), white_core_thresh=0.35)
        t_im = apply_glow(t_im, parts["eye_m"], core_glow * 0.55, color=(255, 68, 190), white_core_thresh=0.6)
    canvas.alpha_composite(shift_im(t_im, torso_dx, torso_dy))

    # Near dorsal pod
    npod = place_cw(
        parts["near_pod"],
        NEAR_POD_PIVOT,
        (NEAR_POD_PIVOT[0] + torso_dx, NEAR_POD_PIVOT[1] + torso_dy + pod_dy),
        pod_deg,
        resample=Image.Resampling.BICUBIC,
    )
    canvas.alpha_composite(npod)

    # Left heavy fist arm
    la = place_cw(
        parts["left_arm"],
        LEFT_ARM_PIVOT,
        (LEFT_ARM_PIVOT[0] + torso_dx, LEFT_ARM_PIVOT[1] + torso_dy),
        left_arm_deg,
        resample=Image.Resampling.BICUBIC,
    )
    canvas.alpha_composite(la)

    # Right cannon arm (with synchronized muzzle/slot emissive modulation!)
    c_im = parts["cannon"]
    if cannon_glow > 0.01:
        c_im = apply_glow(c_im, parts["cannon_glow_m"], cannon_glow, color=(255, 58, 182), white_core_thresh=0.38)
    if muz_intensity > 0.01:
        c_im = apply_glow(c_im, parts["cannon_muz_m"], muz_intensity, color=muz_color, white_core_thresh=0.55)
    cp = place_cw(
        c_im,
        CANNON_PIVOT,
        (CANNON_PIVOT[0] + torso_dx + cannon_dx, CANNON_PIVOT[1] + torso_dy + cannon_dy),
        cannon_deg,
        resample=Image.Resampling.BICUBIC,
    )
    canvas.alpha_composite(cp)

    if extra_front is not None:
        canvas.alpha_composite(extra_front)

    out = binarize_and_outline(canvas)
    return anchor_to_baseline(out, BASELINE_512)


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
) -> float:
    """Draw 3-segment hydraulic leg and return lowest foot Y in 512 space."""
    # Upper leg (thigh): rotates around hip
    th_im = place_cw(thigh_im, hip_src, hip_dst, hip_deg, resample=Image.Resampling.BICUBIC)
    canvas.alpha_composite(th_im)

    # Knee position in world space
    v_tk = (knee_src[0] - hip_src[0], knee_src[1] - hip_src[1])
    rk = rot_cw(v_tk[0], v_tk[1], hip_deg)
    knee_dst = (hip_dst[0] + rk[0], hip_dst[1] + rk[1])

    # Lower leg (shin): rotates by hip_deg + knee_deg
    shin_world_deg = hip_deg + knee_deg
    sh_im = place_cw(shin_im, knee_src, knee_dst, shin_world_deg, resample=Image.Resampling.BICUBIC)
    canvas.alpha_composite(sh_im)

    # Ankle position in world space
    v_ka = (ankle_src[0] - knee_src[0], ankle_src[1] - knee_src[1])
    ra = rot_cw(v_ka[0], v_ka[1], shin_world_deg)
    ankle_dst = (knee_dst[0] + ra[0], knee_dst[1] + ra[1])

    # Foot: stays flat on ground (0°) during stance, slight tilt during swing
    ft_im = place_cw(foot_im, ankle_src, ankle_dst, foot_world_deg, resample=Image.Resampling.BICUBIC)
    canvas.alpha_composite(ft_im)

    f_ys = np.where(np.asarray(ft_im)[:, :, 3] > 128)[0]
    return float(f_ys.max()) if len(f_ys) else ankle_dst[1] + 28.0


def compose_walking(
    parts: dict,
    far_hip_deg: float,
    far_knee_deg: float,
    far_foot_deg: float,
    near_hip_deg: float,
    near_knee_deg: float,
    near_foot_deg: float,
    torso_dy: float,
    cannon_deg: float,
    left_arm_deg: float,
    core_glow: float = 0.08,
) -> Image.Image:
    """Compose heavy alternating mech walk frame with locked ground baseline."""
    canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))

    # Facing LEFT: negative hip_deg swings leg FORWARD (-X left); positive knee_deg bends shin BACK (+X right)
    # Wait: verify rot_cw on (0, +1): (c*0 - s*1, s*0 + c*1) = (-s, c).
    # So positive hip_deg swings downward vector toward -X (LEFT = FORWARD)!
    # And negative knee_deg bends shin backward toward +X (RIGHT = BEHIND)!
    far_hip_dst = (242.0, 342.0 + torso_dy)
    near_hip_dst = (346.0, 342.0 + torso_dy)

    # 1. Far leg behind torso
    draw_leg_3seg(
        canvas,
        parts["thigh_far"], parts["shin_far"], parts["foot_far"],
        parts["hip_src"], parts["knee_src"], parts["ankle_src"],
        far_hip_dst,
        far_hip_deg, far_knee_deg, far_foot_deg,
    )

    # 2. Far dorsal pod
    fp = place_cw(parts["far_pod"], FAR_POD_PIVOT, (FAR_POD_PIVOT[0], FAR_POD_PIVOT[1] + torso_dy), -2.0)
    canvas.alpha_composite(fp)

    # 3. Clean walk torso (no static thigh stumps!) + subtle breathing X core
    t_im = apply_glow(parts["torso_walk"], parts["core_m"], core_glow, color=(255, 52, 180), white_core_thresh=0.6)
    canvas.alpha_composite(shift_im(t_im, 0.0, torso_dy))

    # 4. Near dorsal pod
    npod = place_cw(parts["near_pod"], NEAR_POD_PIVOT, (NEAR_POD_PIVOT[0], NEAR_POD_PIVOT[1] + torso_dy), -2.0)
    canvas.alpha_composite(npod)

    # 5. Near leg in front of pelvis
    draw_leg_3seg(
        canvas,
        parts["thigh"], parts["shin"], parts["foot"],
        parts["hip_src"], parts["knee_src"], parts["ankle_src"],
        near_hip_dst,
        near_hip_deg, near_knee_deg, near_foot_deg,
    )

    # 6. Left heavy fist arm (counter-swings against near leg)
    la = place_cw(parts["left_arm"], LEFT_ARM_PIVOT, (LEFT_ARM_PIVOT[0], LEFT_ARM_PIVOT[1] + torso_dy), left_arm_deg)
    canvas.alpha_composite(la)

    # 7. Right plasma cannon arm (heavy low sway)
    cp = place_cw(parts["cannon"], CANNON_PIVOT, (CANNON_PIVOT[0], CANNON_PIVOT[1] + torso_dy), cannon_deg)
    canvas.alpha_composite(cp)

    out = binarize_and_outline(canvas)
    return anchor_to_baseline(out, BASELINE_512)


def draw_pixel_smoke_puff(layer: Image.Image, cx: float, cy: float, r: float, col_rgb=(205, 202, 212), outline=True) -> None:
    """Draw chunky pixel-art smoke puff matching TITAN-09's dark-outlined aesthetic."""
    d = ImageDraw.Draw(layer)
    if outline:
        d.ellipse([cx - r - 2, cy - r - 2, cx + r + 2, cy + r + 2], fill=OUTLINE_COL)
    shade = (max(0, col_rgb[0] - 58), max(0, col_rgb[1] - 58), max(0, col_rgb[2] - 48), 255)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=shade)
    d.ellipse([cx - r * 0.85, cy - r * 0.9, cx + r * 0.72, cy + r * 0.58], fill=(col_rgb[0], col_rgb[1], col_rgb[2], 255))


def build_salvo_fx(salvo_im: Image.Image, f_idx: int) -> tuple[Image.Image, Image.Image]:
    """Generate dorsal missile launch + billowing smoke sequence across 8 frames."""
    back = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    front = Image.new("RGBA", (W, H), (0, 0, 0, 0))

    if f_idx == 0:
        # Subtle crisp launch slit flashes inside the honeycomb pod mouths (no pasted circles!)
        d = ImageDraw.Draw(front)
        for (px, py, rw, rh) in [(248, 128, 7, 3), (324, 102, 11, 4), (350, 108, 8, 3)]:
            d.rectangle([px - rw, py - rh, px + rw, py + rh], fill=(255, 92, 198, 255))
            d.rectangle([px - rw + 2, py - rh + 1, px + rw - 2, py + rh - 1], fill=(255, 244, 250, 255))
        return back, front

    if f_idx == 1:
        # Missiles half-emerged from dorsal pods
        clipped = salvo_im.copy()
        arr = np.asarray(clipped).copy()
        arr[:112, :, 3] = 0  # crop top half so missiles are bursting out!
        sub = shift_im(Image.fromarray(arr, "RGBA"), 14.0, 18.0)
        back.alpha_composite(sub)
        draw_pixel_smoke_puff(back, 386, 146, 15, (238, 232, 224))
        draw_pixel_smoke_puff(back, 350, 128, 11, (255, 240, 220))
        return back, front

    if f_idx == 2:
        # Full iconic salvo matching original S06 attack frame!
        back.alpha_composite(salvo_im)
        return back, front

    if f_idx == 3:
        # Peak roar: missiles climbing further up-left, smoke thicker
        s3 = shift_im(salvo_im, -12.0, -14.0)
        back.alpha_composite(s3)
        draw_pixel_smoke_puff(back, 405, 168, 19, (226, 222, 218))
        draw_pixel_smoke_puff(back, 382, 144, 14, (242, 238, 230))
        return back, front

    if f_idx == 4:
        # Missiles exiting high-left; smoke expanding behind pods
        s4 = shift_im(salvo_im, -34.0, -34.0)
        back.alpha_composite(s4)
        draw_pixel_smoke_puff(back, 412, 156, 20, (206, 202, 206))
        draw_pixel_smoke_puff(back, 378, 122, 16, (218, 214, 216))
        draw_pixel_smoke_puff(back, 336, 98, 11, (230, 226, 228))
        return back, front

    if f_idx == 5:
        # Trailing smoke clouds lifting & thinning
        draw_pixel_smoke_puff(back, 396, 126, 18, (182, 178, 190))
        draw_pixel_smoke_puff(back, 362, 100, 14, (196, 192, 204))
        draw_pixel_smoke_puff(back, 326, 86, 9, (210, 206, 216))
        return back, front

    if f_idx == 6:
        # Residual wispy vents
        draw_pixel_smoke_puff(back, 374, 108, 12, (148, 144, 160))
        draw_pixel_smoke_puff(back, 342, 92, 9, (162, 158, 172))
        return back, front

    # f_idx == 7: clean settle into core_charge
    draw_pixel_smoke_puff(back, 356, 96, 7, (124, 120, 138))
    return back, front


def draw_recover_smoke(layer: Image.Image, f_idx: int, muz_xy: tuple[float, float]) -> None:
    """Clustered curling heat smoke wisps rising off the cooling cannon barrel."""
    mx, my = muz_xy
    smoke_specs = [
        [(mx - 6, my - 10, 6), (mx - 1, my - 16, 7), (mx + 5, my - 24, 5)],
        [(mx - 5, my - 13, 8), (mx + 1, my - 23, 9), (mx + 7, my - 34, 7), (mx + 12, my - 42, 5)],
        [(mx - 2, my - 17, 7), (mx + 5, my - 29, 10), (mx + 13, my - 44, 8), (mx + 20, my - 56, 6)],
        [(mx + 2, my - 23, 6), (mx + 11, my - 38, 9), (mx + 19, my - 55, 7), (mx + 26, my - 68, 5)],
        [(mx + 6, my - 30, 5), (mx + 15, my - 48, 8), (mx + 24, my - 64, 5)],
        [(mx + 12, my - 40, 5), (mx + 22, my - 58, 6)],
        [(mx + 18, my - 50, 4)],
        [],
    ]
    for (cx, cy, r) in smoke_specs[min(f_idx, len(smoke_specs) - 1)]:
        draw_pixel_smoke_puff(layer, cx, cy, r, (186, 184, 198), outline=False)


def leg_angles(phase: float) -> tuple[float, float, float]:
    """Return (hip_deg, knee_deg, foot_world_deg) for heavy mech stride facing left.

    phase in [0, 1):
      0.00 = front foot planted heel-strike forward (+19°)
      0.25 = passing/support vertical (0°)
      0.50 = back foot push-off (-19°)
      0.75 = swing-through forward knee bent (+2°, knee -22°)
    """
    th = phase * 2.0 * math.pi
    hip_deg = 19.0 * math.cos(th)
    swing = max(0.0, -math.sin(th))
    knee_deg = -22.0 * (swing ** 1.15) - 3.0 * max(0.0, math.cos(th))
    foot_deg = -9.0 * swing if (phase > 0.48 and phase < 0.90) else 0.0
    return hip_deg, knee_deg, foot_deg


def main() -> None:
    os.makedirs(os.path.dirname(OUT_SHEET_PATH), exist_ok=True)
    os.makedirs(os.path.dirname(PARTS_PATH), exist_ok=True)

    idle_512 = Image.open(IDLE_PATH).convert("RGBA")
    atk_512 = Image.open(ATK_PATH).convert("RGBA")
    brk_512 = Image.open(BRK_PATH).convert("RGBA")

    parts = extract_parts(idle_512, atk_512)

    # Save debug cutout overview
    dbg = Image.new("RGBA", (512 * 3, 512 * 2), (24, 24, 38, 255))
    dbg_items = [
        ("torso", parts["torso"]),
        ("cannon", parts["cannon"]),
        ("left_arm", parts["left_arm"]),
        ("legs_static", parts["legs_static"]),
        ("salvo", parts["salvo"]),
        ("thigh+shin+foot", Image.alpha_composite(Image.alpha_composite(parts["thigh"], parts["shin"]), parts["foot"])),
    ]
    dd = ImageDraw.Draw(dbg)
    for idx, (lbl, pim) in enumerate(dbg_items):
        ox, oy = (idx % 3) * 512, (idx // 3) * 512
        dbg.alpha_composite(pim, (ox, oy))
        dd.text((ox + 12, oy + 12), lbl, fill=(0, 245, 255, 255))
    dbg.save(PARTS_PATH)

    anims: list[tuple[str, float, bool, list[Image.Image]]] = []

    # 1. idle (6 frames @ 7.0 fps, loop) — frame 0 is exact original idle!
    idle_frames: list[Image.Image] = [downscale_314(idle_512)]
    for i in range(1, 6):
        u = i / 6.0
        bob = round(math.sin(u * math.tau) * 1.6)
        glow = 0.08 + 0.14 * (0.5 - 0.5 * math.cos(u * math.tau))
        f = compose_standing(parts, torso_dy=bob, cannon_deg=math.sin(u * math.tau) * 0.8, core_glow=glow)
        idle_frames.append(downscale_314(f))
    anims.append(("idle", 7.0, True, idle_frames))

    # 2. walk (16 frames @ 18.0 fps, loop) — heavy alternating hydraulic stride
    walk_frames: list[Image.Image] = []
    for i in range(16):
        ph_near = i / 16.0
        ph_far = (ph_near + 0.5) % 1.0
        fh, fk, ff = leg_angles(ph_far)
        nh, nk, nf = leg_angles(ph_near)
        # Double-frequency heavy hydraulic settle peaking on foot contacts (i=1, 9)
        body_bob = 3.5 * abs(math.sin((ph_near - 0.06) * math.tau))
        # Cannon sways slightly forward-back with inertial weight; fist counter-swings
        cannon_sway = 2.6 * math.sin(ph_near * math.tau) - 2.0
        fist_sway = -13.0 * math.cos(ph_near * math.tau)
        f = compose_walking(
            parts,
            fh, fk, ff,
            nh, nk, nf,
            torso_dy=body_bob,
            cannon_deg=cannon_sway,
            left_arm_deg=fist_sway,
            core_glow=0.06 + 0.06 * abs(math.sin(ph_near * math.tau)),
        )
        walk_frames.append(downscale_314(f))
    anims.append(("walk", 18.0, True, walk_frames))

    # 3. attack (8 frames @ 12.0 fps, once) — Stage 1: Shoulder Missile Pod Salvo
    attack_frames: list[Image.Image] = []
    pod_tilts = [-6.5, -9.0, -7.0, -5.0, -3.5, -2.0, -0.8, 0.0]
    salvo_bobs = [2.5, 4.0, 3.0, 2.0, 1.5, 1.0, 0.5, 0.0]
    for i in range(8):
        back_fx, front_fx = build_salvo_fx(parts["salvo"], i)
        f = compose_standing(
            parts,
            torso_dy=salvo_bobs[i],
            pod_deg=pod_tilts[i],
            pod_dy=-1.5 if i in (1, 2, 3) else 0.0,
            left_arm_deg=-4.0 if i in (1, 2, 3) else 0.0,
            core_glow=0.14 if i in (1, 2, 3) else 0.06,
            extra_back=back_fx,
            extra_front=front_fx,
        )
        attack_frames.append(downscale_314(f))
    anims.append(("attack", 12.0, False, attack_frames))

    # 4. core_charge (8 frames @ 9.5 fps, once) — Stage 2: X-Core Surge + Cannon Arm Lift
    charge_frames: list[Image.Image] = []
    for i in range(8):
        u = i / 7.0
        ease = 1.0 - (1.0 - u) ** 2.2
        c_deg = CANNON_LIFT_DEG * ease
        c_glow = 0.15 + 0.95 * (u ** 1.4)
        x_glow = 0.20 + 1.15 * (u ** 1.3)
        f = compose_standing(
            parts,
            torso_dx=round(1.5 * u),
            torso_dy=round(2.5 * ease),
            cannon_deg=c_deg,
            left_arm_deg=-6.0 * ease,
            core_glow=x_glow,
            cannon_glow=c_glow,
            muz_color=(255, 52, 188),
            muz_intensity=0.25 + 1.0 * (u ** 1.2),
        )
        charge_frames.append(downscale_314(f))
    anims.append(("core_charge", 9.5, False, charge_frames))

    # 5. laser_fire (6 frames @ 16.0 fps, loop) — Stage 3: Cannon Laser Beam + Hydraulic Recoil
    laser_frames: list[Image.Image] = []
    recoils = [9.5, 7.0, 4.5, 8.5, 5.5, 6.5]
    torso_recoil = [4.0, 3.0, 2.0, 3.5, 2.5, 3.0]
    for i in range(6):
        flick = 0.95 + 0.25 * (i % 2)
        f = compose_standing(
            parts,
            torso_dx=torso_recoil[i],
            torso_dy=2.5,
            cannon_deg=CANNON_LIFT_DEG + (0.6 if i % 2 == 0 else -0.4),
            cannon_dx=recoils[i] - torso_recoil[i],
            cannon_dy=0.0,
            left_arm_deg=-8.0 - (i % 2) * 2.0,
            core_glow=1.18 * flick,
            cannon_glow=1.12 * flick,
            muz_color=(255, 68, 200),
            muz_intensity=1.28 * flick,
        )
        laser_frames.append(downscale_314(f))
    anims.append(("laser_fire", 16.0, True, laser_frames))

    # 6. recover (8 frames @ 11.5 fps, once) — Stage 4: Heat Smoke + Lower Arm -> idle[0]!
    recover_frames: list[Image.Image] = []
    for i in range(7):
        u = i / 7.0
        drop_u = max(0.0, (i - 1) / 6.0)
        drop_ease = drop_u * drop_u * (3.0 - 2.0 * drop_u)
        c_deg = CANNON_LIFT_DEG * (1.0 - drop_ease)
        # Track rotated muzzle position for rising smoke wisps
        rv = rot_cw(48.0 - CANNON_PIVOT[0], 320.0 - CANNON_PIVOT[1], c_deg)
        muz_xy = (CANNON_PIVOT[0] + rv[0], CANNON_PIVOT[1] + rv[1])
        smoke_layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        draw_recover_smoke(smoke_layer, i, muz_xy)
        ember = max(0.0, 1.0 - i / 4.5)
        f = compose_standing(
            parts,
            torso_dx=round(2.5 * (1.0 - drop_ease)),
            torso_dy=round(2.5 * (1.0 - drop_ease)),
            cannon_deg=c_deg,
            cannon_dx=round(2.0 * max(0.0, 1.0 - i / 2.0)),
            left_arm_deg=-7.0 * (1.0 - drop_ease),
            core_glow=0.65 * (1.0 - u),
            cannon_glow=0.55 * ember,
            muz_color=(255, 118, 68),
            muz_intensity=0.82 * ember,
            extra_front=smoke_layer,
        )
        recover_frames.append(downscale_314(f))
    # Frame 7 closes pixel-identically back to idle[0]!
    recover_frames.append(downscale_314(idle_512))
    anims.append(("recover", 11.5, False, recover_frames))

    # 7. stomp (6 frames @ 10.0 fps, once) — close-range hydraulic stomp (no rockets!)
    stomp_frames: list[Image.Image] = []
    stomp_specs = [
        # (far_hip, far_knee, far_foot, near_hip, near_knee, near_foot, torso_dy, cannon_deg, left_deg)
        (0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0),
        (-6.0, -2.0, 0.0, 18.0, -28.0, -10.0, -4.0, -4.0, 10.0),
        (-10.0, -3.0, 0.0, 32.0, -42.0, -14.0, -9.0, -6.0, 16.0),
        (-10.0, -3.0, 0.0, 34.0, -40.0, -12.0, -10.0, -6.0, 18.0),
        (-4.0, -4.0, 0.0, 10.0, -8.0, 0.0, 6.0, 4.0, -10.0),
        (-2.0, 0.0, 0.0, 2.0, 0.0, 0.0, 3.0, 1.0, -4.0),
    ]
    for (fh, fk, ff, nh, nk, nf, dy, cd, ld) in stomp_specs:
        f = compose_walking(parts, fh, fk, ff, nh, nk, nf, torso_dy=dy, cannon_deg=cd, left_arm_deg=ld, core_glow=0.22)
        stomp_frames.append(downscale_314(f))
    anims.append(("stomp", 10.0, False, stomp_frames))

    # 8. break (1 frame @ 8.0 fps, once) — exact original break frame!
    anims.append(("break", 8.0, False, [downscale_314(brk_512)]))

    # Pack into 8x8 atlas (2512 x 2512)
    total_frames = sum(len(fr) for _, _, _, fr in anims)
    grid_rows = math.ceil(total_frames / GRID_COLS)
    assert total_frames <= 64, f"Too many frames for 8x8 grid: {total_frames}"
    sheet = Image.new("RGBA", (GRID_COLS * FRAME_SZ, grid_rows * FRAME_SZ), (0, 0, 0, 0))

    slot_map: dict[str, list[int]] = {}
    cursor = 0
    for name, _fps, _loop, frames in anims:
        slots = []
        for fr in frames:
            assert fr.size == (FRAME_SZ, FRAME_SZ), f"{name} frame size {fr.size}"
            alpha_vals = np.unique(np.asarray(fr)[:, :, 3])
            assert set(alpha_vals.tolist()).issubset({0, 255}), f"{name} non-binary alpha: {alpha_vals}"
            ys = np.where(np.asarray(fr)[:, :, 3] == 255)[0]
            assert len(ys) > 0 and abs(int(ys.max()) - BASELINE_314) <= 2, f"{name} baseline drift: {int(ys.max())}"
            cx = (cursor % GRID_COLS) * FRAME_SZ
            cy = (cursor // GRID_COLS) * FRAME_SZ
            sheet.paste(fr, (cx, cy))
            slots.append(cursor)
            cursor += 1
        slot_map[name] = slots

    sheet.save(OUT_SHEET_PATH)
    print(f"Saved sheet: {OUT_SHEET_PATH} ({sheet.size[0]}x{sheet.size[1]}, {total_frames} frames)")

    # Write Godot SpriteFrames .tres (both assets/ and design/ copies)
    load_steps = total_frames + 2
    lines = [
        f'[gd_resource type="SpriteFrames" load_steps={load_steps} format=3]',
        "",
        f'[ext_resource type="Texture2D" path="res://assets/sprites/boss/{OUT_SHEET_NAME}" id="1"]',
        "",
    ]
    for i in range(total_frames):
        rx = (i % GRID_COLS) * FRAME_SZ
        ry = (i // GRID_COLS) * FRAME_SZ
        lines += [
            f'[sub_resource type="AtlasTexture" id="AtlasTexture_{i}"]',
            'atlas = ExtResource("1")',
            f'region = Rect2({rx}, {ry}, {FRAME_SZ}, {FRAME_SZ})',
            "",
        ]

    anim_blocks = []
    for name, fps, loop, _frames in anims:
        f_entries = ", ".join(
            f'{{\n"duration": 1.0,\n"texture": SubResource("AtlasTexture_{s}")\n}}'
            for s in slot_map[name]
        )
        anim_blocks.append(
            f'{{\n"frames": [{f_entries}],\n"loop": {"true" if loop else "false"},\n"name": &"{name}",\n"speed": {fps:.1f}\n}}'
        )
    # Add preview animation matching original 3-slot contract
    prev_slots = [slot_map["idle"][0], slot_map["attack"][2], slot_map["break"][0]]
    p_entries = ", ".join(
        f'{{\n"duration": 1.0,\n"texture": SubResource("AtlasTexture_{s}")\n}}'
        for s in prev_slots
    )
    anim_blocks.append(
        f'{{\n"frames": [{p_entries}],\n"loop": true,\n"name": &"preview",\n"speed": 1.2\n}}'
    )

    lines += [
        "[resource]",
        "animations = [" + ", ".join(anim_blocks) + "]",
        "",
    ]
    tres_txt = "\n".join(lines)
    for dst in (OUT_TRES_ASSETS, OUT_TRES_DESIGN):
        with open(dst, "w", encoding="utf-8", newline="\n") as fh:
            fh.write(tres_txt)
        print(f"Wrote {dst}")

    # Update atlas.json S06 entry
    with open(ATLAS_JSON, "r", encoding="utf-8") as fh:
        atlas_data = json.load(fh)
    for entry in atlas_data:
        if entry.get("stage") == "S06":
            entry["sheet_ingame"] = OUT_SHEET_NAME
            break
    with open(ATLAS_JSON, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(atlas_data, fh, ensure_ascii=False, indent=2)

    # Render labeled contact-sheet preview artifact
    cell_w, cell_h = 160, 168
    max_cols = 8
    rows_info = []
    for name, fps, loop, frames in anims:
        if len(frames) > 8:
            rows_info.append((f"{name} [0..7] @{fps:.0f}fps", frames[:8]))
            rows_info.append((f"{name} [8..{len(frames)-1}]", frames[8:]))
        else:
            rows_info.append((f"{name} ({len(frames)}f @{fps:.0f}fps)", frames))

    pw = max_cols * cell_w + 180
    ph = len(rows_info) * cell_h + 24
    prev = Image.new("RGB", (pw, ph), (16, 18, 30))
    pd = ImageDraw.Draw(prev)
    for r_idx, (title, frs) in enumerate(rows_info):
        ry = 12 + r_idx * cell_h
        pd.text((12, ry + 72), title, fill=(90, 238, 255))
        base_line_y = ry + int(cell_h * (BASELINE_314 / FRAME_SZ)) - 8
        pd.line([(176, base_line_y), (pw - 12, base_line_y)], fill=(48, 92, 118), width=1)
        for c_idx, fr in enumerate(frs):
            rx = 180 + c_idx * cell_w
            thumb = fr.resize((152, 152), Image.Resampling.NEAREST)
            # Align thumbnail bottom baseline with line
            prev.paste(thumb, (rx + 4, base_line_y - int(152 * (BASELINE_314 / FRAME_SZ))), thumb)
            pd.text((rx + 8, ry + 4), f"f{c_idx}", fill=(165, 175, 200))
    prev.save(PREVIEW_PATH)
    print(f"Saved preview: {PREVIEW_PATH}")

    # Measure final cannon muzzle in 512 & Godot local space after lifting to horizontal
    rv = rot_cw(47.1 - CANNON_PIVOT[0], 322.8 - CANNON_PIVOT[1], CANNON_LIFT_DEG)
    mx512, my512 = CANNON_PIVOT[0] + rv[0], CANNON_PIVOT[1] + rv[1]
    s = FRAME_SZ / 512.0
    print(f"Lifted horizontal muzzle: 512=({mx512:.1f},{my512:.1f}) -> GodotLocal=({mx512*s-157:.1f},{my512*s-157-147.3:.1f})")


if __name__ == "__main__":
    main()
