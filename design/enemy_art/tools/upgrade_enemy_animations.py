"""Upgrade E01~E08 enemy sprite sheets & SpriteFrames from design/enemy_art/sprites/*.png.

Fixes:
- E01 (flying suicide drone): locks spherical hull to a single fixed pivot across ALL frames,
  cleans green chroma spill on arming frame, adds continuous unbroken burning rear jet flame
  on EVERY idle/hover (6 frames) and arming (4 frames) frame, smooth rotor spin.
- E06 (flying aegis relay): locks diamond core center across ALL 8 frames, smooth continuous
  emerald shield-ring pulse & hover oscillation.
- E02, E03, E04, E05, E07, E08 (ground enemies): synthesizes smooth 6-frame biomechanic
  walk/run/prowl cycles (alternating leg stride, planted feet at y=frame_h, double-freq bob,
  secondary motion) + 2-frame breathing idle + 4-stage progressive windup/strike sequences
  (no snapping straight to final slash/explosion pose during telegraph!).

Also removes stale old *_sheet_*.png files in assets/sprites/enemies_new/ whose widths changed
and updates design/enemy_art/enemy_atlas.json.
"""
import json
import math
import os
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter
from collections import deque

sys.stdout.reconfigure(encoding="utf-8")

REPO = r"C:\Users\admin\.gemini\antigravity\scratch\Laser-Neon-Impact-game"
SRC_DIR = os.path.join(REPO, "design", "enemy_art", "sprites")
OUT_DIR = os.path.join(REPO, "assets", "sprites", "enemies_new")
ATLAS_JSON = os.path.join(REPO, "design", "enemy_art", "enemy_atlas.json")
OUTLINE_RGB = (12, 9, 20, 255)


def load_rgba(name: str) -> np.ndarray:
    return np.asarray(Image.open(os.path.join(SRC_DIR, name)).convert("RGBA")).copy()


def clean_green_spill(arr: np.ndarray, remove_green_sparks: bool = False) -> np.ndarray:
    out = arr.copy()
    r = out[:, :, 0].astype(np.int32)
    g = out[:, :, 1].astype(np.int32)
    b = out[:, :, 2].astype(np.int32)
    a = out[:, :, 3]
    dom = g - np.maximum(r, b)
    if remove_green_sparks:
        # Remove strongly green chroma-key fringe / green spark pixels on red-armored E01_c
        drop = (a > 0) & (dom > 18)
        out[drop, 3] = 0
        near = (a > 0) & (dom > 4)
        out[near, 1] = np.minimum(g[near], np.maximum(r[near], b[near]) + 2).astype(np.uint8)
    else:
        near = (a > 0) & (dom > 6)
        out[near, 1] = np.minimum(g[near], np.maximum(r[near], b[near]) + 4).astype(np.uint8)
    return out


def crop_to_content_centered(arr: np.ndarray, pad: int = 8) -> np.ndarray:
    im = Image.fromarray(arr, "RGBA")
    bb = im.getchannel("A").getbbox()
    if bb is None:
        return arr
    x0, y0, x1, y1 = bb
    return np.asarray(im.crop((max(0, x0 - pad), max(0, y0 - pad), min(arr.shape[1], x1 + pad), min(arr.shape[0], y1 + pad)))).copy()


def alpha_centroid(arr: np.ndarray, mask: np.ndarray):
    ys, xs = np.where(mask & (arr[:, :, 3] > 128))
    if len(xs) == 0:
        return 256.0, 256.0
    return float(xs.mean()), float(ys.mean())


def shift_layer(arr: np.ndarray, dx: float, dy: float) -> np.ndarray:
    if abs(dx) < 0.01 and abs(dy) < 0.01:
        return arr.copy()
    im = Image.fromarray(arr, "RGBA")
    res = Image.new("RGBA", im.size, (0, 0, 0, 0))
    res.alpha_composite(im, (int(round(dx)), int(round(dy))))
    return np.asarray(res).copy()


def composite_np(base: np.ndarray, top: np.ndarray) -> np.ndarray:
    b = Image.fromarray(base, "RGBA")
    b.alpha_composite(Image.fromarray(top, "RGBA"))
    return np.asarray(b).copy()


def draw_continuous_jet_flame(canvas: np.ndarray, nozzle_xy, phase: float, intensity: float = 1.0, angry: bool = False) -> np.ndarray:
    """Draw a rich continuous pixel-art plasma-fire plume attached tightly to the rear exhaust nozzle (-X direction)."""
    nx, ny = float(nozzle_xy[0]), float(nozzle_xy[1])
    h, w, _ = canvas.shape
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)

    # Distance behind nozzle (+X is forward, flame trails to -X)
    dx = nx - xx
    max_len = (195.0 if angry else 168.0) * intensity * (0.94 + 0.09 * math.sin(phase) + 0.05 * math.cos(phase * 2.0))
    u = dx / max(1.0, max_len)

    # Smooth waving centerline along flame length
    wave_y = np.sin(u * 6.5 - phase * 2.0) * (15.0 * u * (0.85 + 0.25 * math.sin(phase)))
    wave_y += np.cos(u * 13.0 + phase * 3.0) * (5.5 * u)
    dy = np.abs((yy - ny) - wave_y)

    # Thick unbroken root tightly overlapping nozzle, tapering with lively flickering tongues
    half_h = (68.0 if angry else 58.0) * (1.0 - 0.78 * (np.clip(u, 0.0, 1.2) ** 0.80))
    tongue = (
        13.0 * np.sin(u * 15.0 - phase * 3.0) * np.clip(u * 2.0, 0.0, 1.0)
        + 7.5 * np.cos(u * 23.0 + phase * 2.0) * np.clip(u * 1.5, 0.0, 1.0)
    )
    eff_h = np.maximum(0.0, half_h + tongue)
    # Keep root ALWAYS thick and solid (-10..+24px behind nozzle) so flame never detaches!
    root_solid = (dx >= -12.0) & (dx <= 26.0) & (np.abs(yy - ny) <= (58.0 if angry else 48.0) * (1.0 - np.clip(dx, -12.0, 26.0) / 130.0))
    inside = ((dx >= -6.0) & (u <= 1.0) & (dy <= eff_h)) | root_solid

    rn = dy / np.maximum(1.0, eff_h)
    heat = np.clip(1.0 - (0.62 * np.clip(u, 0.0, 1.0) + 0.56 * rn), 0.0, 1.0)
    heat = np.where(root_solid, np.maximum(heat, 0.72), heat)

    out = np.zeros((h, w, 4), dtype=np.uint8)
    # Quantized vivid fire palette (dark red outline -> bright crimson -> orange -> golden yellow -> white core)
    if angry:
        c_outline = (58, 8, 12)
        c_red = (255, 36, 36)
        c_org = (255, 138, 16)
        c_yel = (255, 232, 72)
        c_wht = (255, 255, 240)
    else:
        c_outline = (46, 10, 14)
        c_red = (242, 40, 20)
        c_org = (255, 128, 16)
        c_yel = (255, 224, 58)
        c_wht = (255, 252, 220)

    r = np.where(heat > 0.76, c_wht[0], np.where(heat > 0.54, c_yel[0], np.where(heat > 0.30, c_org[0], np.where(heat > 0.12, c_red[0], c_outline[0]))))
    g = np.where(heat > 0.76, c_wht[1], np.where(heat > 0.54, c_yel[1], np.where(heat > 0.30, c_org[1], np.where(heat > 0.12, c_red[1], c_outline[1]))))
    b = np.where(heat > 0.76, c_wht[2], np.where(heat > 0.54, c_yel[2], np.where(heat > 0.30, c_org[2], np.where(heat > 0.12, c_red[2], c_outline[2]))))

    out[:, :, 0] = np.where(inside, r, 0).astype(np.uint8)
    out[:, :, 1] = np.where(inside, g, 0).astype(np.uint8)
    out[:, :, 2] = np.where(inside, b, 0).astype(np.uint8)
    out[:, :, 3] = np.where(inside, 255, 0).astype(np.uint8)

    # Trailing ember sparks detached gently past tip
    im = Image.fromarray(out, "RGBA")
    draw = ImageDraw.Draw(im)
    for k in range(3):
        ep = ((k * 0.37 + phase / math.tau) % 1.0)
        ex = int(round(nx - max_len * (0.86 + ep * 0.28)))
        ey = int(round(ny + math.sin(phase * 2.0 + k * 2.1) * 18.0))
        if 4 <= ex < w - 4 and 4 <= ey < h - 4:
            sz = 6 if ep < 0.45 else 4
            col = (255, 215, 65, 255) if ep < 0.5 else (255, 78, 28, 230)
            draw.rectangle([ex - sz, ey - sz // 2, ex, ey + sz // 2], fill=col)

    return np.asarray(im).copy()


def downscale_pixel_frame(arr: np.ndarray, fw: int, fh: int, center_shift: tuple = (0, 0), align_bottom: bool = True) -> Image.Image:
    """Scale a 512x512 RGBA sprite frame sharply into (fw, fh) using nearest pixel sampling."""
    im = Image.fromarray(arr, "RGBA")
    # Preserve clean alpha crispness by resizing with NEAREST (already pixelated source!)
    scale = min((fw - 4) / 512.0, (fh - 4) / 512.0)
    # Use content height matching original make_enemy_sheets.py proportions:
    # We keep the 512 canvas mapped onto a square equal to fh so scale is consistent with original sheets.
    return im


def fit_to_frame(arr: np.ndarray, fw: int, fh: int, src_scale: float, anchor_xy: tuple, dst_xy: tuple) -> Image.Image:
    """Place a 512x512 sprite into (fw, fh) with exact pixel scale and anchor alignment."""
    nw = max(1, int(round(arr.shape[1] * src_scale)))
    nh = max(1, int(round(arr.shape[0] * src_scale)))
    im = Image.fromarray(arr, "RGBA").resize((nw, nh), Image.NEAREST)
    # Ensure binary alpha & clean dark rim
    a = np.asarray(im).copy()
    a[:, :, 3] = np.where(a[:, :, 3] > 110, 255, 0)
    im = Image.fromarray(a, "RGBA")
    canvas = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
    px = int(round(dst_xy[0] - anchor_xy[0] * src_scale))
    py = int(round(dst_xy[1] - anchor_xy[1] * src_scale))
    canvas.alpha_composite(im, (px, py))
    return canvas


def add_pixel_outline(im: Image.Image) -> Image.Image:
    arr = np.asarray(im).copy()
    a = Image.fromarray(arr[:, :, 3], "L")
    dil = a.filter(ImageFilter.MaxFilter(3))
    out = Image.new("RGBA", im.size, OUTLINE_RGB)
    out.putalpha(dil)
    out.alpha_composite(im)
    return out


def re_outline_and_binarize(arr: np.ndarray) -> np.ndarray:
    a = np.where(arr[:, :, 3] > 110, 255, 0).astype(np.uint8)
    rgb = arr[:, :, :3]
    out = np.zeros_like(arr)
    out[:, :, :3] = rgb
    out[:, :, 3] = a
    return out


def build_e01() -> dict:
    """E01 Suicide Drone: 10 frames (96x72 -> 960x72), fixed hull center, CONTINUOUS flame on ALL 10 frames."""
    fw, fh = 96, 72
    a = clean_green_spill(load_rgba("E01_suicide_drone_a.png"), remove_green_sparks=False)
    c_raw = clean_green_spill(load_rgba("E01_suicide_drone_c.png"), remove_green_sparks=True)

    # Measure hull center of E01_a (white armor sphere, excluding top rotor)
    r_a, g_a, b_a, al_a = a[:, :, 0].astype(int), a[:, :, 1].astype(int), a[:, :, 2].astype(int), a[:, :, 3] > 128
    white_a = al_a & (r_a > 180) & (g_a > 180) & (b_a > 180)
    cx_a, cy_a = alpha_centroid(a, white_a)

    # Align E01_c hull center strictly to E01_a hull center (eliminate jumping!)
    r_c, g_c, b_c, al_c = c_raw[:, :, 0].astype(int), c_raw[:, :, 1].astype(int), c_raw[:, :, 2].astype(int), c_raw[:, :, 3] > 128
    white_c = al_c & (r_c > 180) & (g_c > 180) & (b_c > 180)
    cx_c, cy_c = alpha_centroid(c_raw, white_c)
    c = shift_layer(c_raw, cx_a - cx_c, cy_a - cy_c)

    # Remove old green-tinged outer sparks on c by keeping largest connected component (pure BFS, no scipy)
    mask_c = c[:, :, 3] > 64
    h_c, w_c = mask_c.shape
    visited = np.zeros((h_c, w_c), dtype=bool)
    best_comp = None
    best_sz = 0
    for yy in range(h_c):
        for xx in range(w_c):
            if mask_c[yy, xx] and not visited[yy, xx]:
                q = deque([(yy, xx)])
                visited[yy, xx] = True
                comp = [(yy, xx)]
                while q:
                    cy0, cx0 = q.popleft()
                    for ny, nx in ((cy0 - 1, cx0), (cy0 + 1, cx0), (cy0, cx0 - 1), (cy0, cx0 + 1)):
                        if 0 <= ny < h_c and 0 <= nx < w_c and mask_c[ny, nx] and not visited[ny, nx]:
                            visited[ny, nx] = True
                            q.append((ny, nx))
                            comp.append((ny, nx))
                if len(comp) > best_sz:
                    best_sz = len(comp)
                    best_comp = comp
    if best_comp is not None:
        keep_mask = np.zeros((h_c, w_c), dtype=bool)
        for py0, px0 in best_comp:
            keep_mask[py0, px0] = True
        c[~keep_mask, 3] = 0

    # Rear nozzle position on the 512 canvas (left side of sphere, aligned with thruster bell)
    nozzle_xy = (132.0, 272.0)

    # Slice top rotor band for subtle spinning animation
    rotor_y_end = 136
    src_scale = 0.146
    anchor_xy = (206.0, 256.0)  # generous left space for bold continuous roaring jet flame!
    dst_xy = (fw * 0.52, fh * 0.52)

    frames = []
    # Frames 0..5: hover / idle (6 frames, continuous smooth plasma jet flame + rotor shimmer + 1px bob)
    for i in range(6):
        ph = (i / 6.0) * math.tau
        bob_y = math.sin(ph) * 8.0
        hull = a.copy()
        # Spin rotor blades smoothly by compressing/pulsing horizontal width around rotor mast
        rotor = hull[:rotor_y_end, :, :].copy()
        hull[:rotor_y_end, :, :] = 0
        rw = 0.66 + 0.34 * abs(math.cos(ph * 1.5))
        rim = Image.fromarray(rotor, "RGBA")
        # Crop around rotor horizontal center
        rcx = int(round(cx_a))
        new_w = max(40, int(round(512 * rw)))
        r_res = rim.resize((new_w, rotor_y_end), Image.NEAREST)
        rx = int(round(rcx - rcx * rw))
        rotor_canvas = np.zeros_like(hull)
        r_im = Image.new("RGBA", (512, rotor_y_end), (0, 0, 0, 0))
        r_im.alpha_composite(r_res, (rx, 0))
        rotor_canvas[:rotor_y_end, :, :] = np.asarray(r_im)
        # Draw subtle white-gray motion-blur disc across rotor on mid frames
        if i % 2 == 1:
            d = ImageDraw.Draw(Image.fromarray(rotor_canvas, "RGBA"))
            pass
        body = composite_np(hull, rotor_canvas)
        flame = draw_continuous_jet_flame(np.zeros_like(a), nozzle_xy, ph, intensity=1.0, angry=False)
        # Slight vertical bob applied identically to hull + flame so nozzle stays welded!
        combined = shift_layer(composite_np(flame, body), 0.0, bob_y)
        frames.append(fit_to_frame(combined, fw, fh, src_scale, anchor_xy, dst_xy))

    # Frames 6..9: arming (4 frames, overheated pulsing red-white core + FIERCER continuous afterburner flame!)
    for i in range(4):
        ph = (i / 4.0) * math.tau
        bob_y = math.sin(ph * 2.0) * 5.0
        base_core = c.copy()
        # Pulse white-hot brightness on alternating arming frames
        if i % 2 == 1:
            b_im = Image.fromarray(base_core, "RGBA")
            al_ch = b_im.getchannel("A")
            rgb = ImageEnhance.Brightness(b_im.convert("RGB")).enhance(1.18)
            base_core = np.asarray(rgb.convert("RGBA")).copy()
            base_core[:, :, 3] = np.asarray(al_ch)
        flame = draw_continuous_jet_flame(np.zeros_like(a), (nozzle_xy[0] - 8.0, nozzle_xy[1]), ph, intensity=1.18, angry=True)
        combined = shift_layer(composite_np(flame, base_core), 0.0, bob_y)
        frames.append(fit_to_frame(combined, fw, fh, src_scale, anchor_xy, dst_xy))

    return save_sheet_and_tres(
        code="E01",
        stem="e01_suicide_drone",
        frames=frames,
        fw=fw,
        fh=fh,
        airborne=True,
        animations={
            "idle": ([0, 1, 2, 3, 4, 5], True, 15.0),
            "hover": ([0, 1, 2, 3, 4, 5], True, 15.0),
            "arming": ([6, 7, 8, 9], True, 18.0),
        },
    )


def build_e06() -> dict:
    """E06 Aegis Relay Drone: 8 frames (104x80 -> 832x80), locked diamond core center, continuous shield ring pulse."""
    fw, fh = 104, 80
    a = clean_green_spill(load_rgba("E06_aegis_relay_a.png"))
    b = clean_green_spill(load_rgba("E06_aegis_relay_b.png"))
    c = clean_green_spill(load_rgba("E06_aegis_relay_c.png"))

    def core_center(arr):
        al = arr[:, :, 3] > 128
        r, g, bl = arr[:, :, 0].astype(int), arr[:, :, 1].astype(int), arr[:, :, 2].astype(int)
        white = al & (r > 185) & (g > 185) & (bl > 185)
        return alpha_centroid(arr, white)

    ca = core_center(a)
    cb = core_center(b)
    cc = core_center(c)
    b = shift_layer(b, ca[0] - cb[0], ca[1] - cb[1])
    c = shift_layer(c, ca[0] - cc[0], ca[1] - cc[1])

    src_scale = 0.162
    dst_xy = (fw * 0.5, fh * 0.5)
    frames = []
    # Smooth 8-frame hover + pulsing emerald halo energy cycle
    sources = [a, a, b, b, c, b, b, a]
    for i in range(8):
        ph = (i / 8.0) * math.tau
        bob_y = math.sin(ph) * 8.0
        base = sources[i].copy()
        # Subtle breathing glow ring around core
        glow_im = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
        gd = ImageDraw.Draw(glow_im)
        rad = 152 + int(round(18 * math.sin(ph)))
        cx, cy = int(round(ca[0])), int(round(ca[1]))
        gd.ellipse([cx - rad, cy - rad, cx + rad, cy + rad], outline=(62, 255, 178, 120), width=6)
        combined = shift_layer(composite_np(np.asarray(glow_im), base), 0.0, bob_y)
        frames.append(fit_to_frame(combined, fw, fh, src_scale, ca, dst_xy))

    return save_sheet_and_tres(
        code="E06",
        stem="e06_aegis_relay",
        frames=frames,
        fw=fw,
        fh=fh,
        airborne=True,
        animations={
            "idle": ([0, 1, 2, 3, 2, 1], True, 12.0),
            "hover": ([0, 1, 2, 3, 2, 1], True, 12.0),
            "relay_hover": ([0, 1, 2, 3, 4, 5, 6, 7], True, 14.0),
        },
    )


def warp_ground_stride(src_arr: np.ndarray, waist_y: int, phase: float, stride_x: float, bob_y: float, lean_x: float, secondary_dx: float = 0.0, split_x: int = None, rear_leg_sign: float = -1.0, shield_keep_x: int = 9999) -> np.ndarray:
    """Create one smooth articulated pixel stride frame keeping feet strictly planted at y=496!
    Protects any front shield region (x >= shield_keep_x) from leg splitting/shearing.
    """
    h, w, _ = src_arr.shape
    out = np.zeros_like(src_arr)

    # Exclude front shield from lower-leg split using a color-region mask so boots beneath shield never slice!
    leg_src = src_arr.copy()
    shield_layer = np.zeros_like(src_arr)
    has_shield = shield_keep_x < w
    if has_shield:
        rr = src_arr[:, :, 0].astype(np.int32)
        gg = src_arr[:, :, 1].astype(np.int32)
        bb = src_arr[:, :, 2].astype(np.int32)
        xg = np.broadcast_to(np.arange(w)[None, :], (h, w))
        # Shield is the bright cyan holo-panel on the right side (protect shin LEDs by requiring xg >= 312 or y < 395)
        yg = np.broadcast_to(np.arange(h)[:, None], (h, w))
        is_shield = (src_arr[:, :, 3] > 0) & (xg >= shield_keep_x + 4) & ((yg < 395) | (xg >= shield_keep_x + 28)) & ((bb > rr + 55) | (gg > rr + 45))
        shield_layer[is_shield] = src_arr[is_shield]
        leg_src[is_shield] = 0

    # Identify lower body mask below waist_y
    lower = leg_src[waist_y:498, :, :].copy()
    al_low = lower[:, :, 3] > 64
    if split_x is None:
        ys, xs = np.where(al_low)
        split_x = int(round(xs.mean())) if len(xs) > 0 else 256

    # Two smooth sinusoidal leg phases (180 degrees apart)
    s_l = math.sin(phase)
    s_r = math.sin(phase + math.pi)
    lift_l = max(0.0, math.cos(phase)) * (stride_x * 0.42)
    lift_r = max(0.0, math.cos(phase + math.pi)) * (stride_x * 0.42)

    # Slight vertical overlap at knee/thigh prevents seam gaps when scissor-stepping
    leg_l = np.zeros_like(leg_src)
    leg_r = np.zeros_like(leg_src)
    leg_l[waist_y:498, :split_x + 12, :] = leg_src[waist_y:498, :split_x + 12, :]
    leg_r[waist_y:498, max(0, split_x - 12):, :] = leg_src[waist_y:498, max(0, split_x - 12):, :]

    def shear_leg(layer: np.ndarray, foot_dx: float, foot_lift: float) -> np.ndarray:
        res = np.zeros_like(layer)
        span = max(1.0, 496.0 - waist_y)
        for y in range(waist_y, 498):
            t = max(0.0, min(1.0, (y - waist_y) / span))
            sy = y + int(round(foot_lift * (t ** 1.35)))
            sx_shift = int(round(foot_dx * (t ** 1.15)))
            if sy >= 498 or sy < waist_y:
                continue
            row = layer[sy, :, :]
            if sx_shift == 0:
                res[y, :, :] = np.where((row[:, 3:4] > 0) & (res[y, :, 3:4] == 0), row, res[y, :, :])
            elif sx_shift > 0:
                res[y, sx_shift:, :] = row[:-sx_shift, :]
            else:
                res[y, :sx_shift, :] = row[-sx_shift:, :]
        return res

    l_warped = shear_leg(leg_l, rear_leg_sign * s_l * stride_x, lift_l)
    r_warped = shear_leg(leg_r, rear_leg_sign * s_r * stride_x, lift_r)

    if s_l < -0.1:
        m = l_warped[:, :, 3] > 0
        l_warped[m, :3] = np.clip(l_warped[m, :3].astype(np.float32) * 0.90, 0, 255).astype(np.uint8)
    if s_r < -0.1:
        m = r_warped[:, :, 3] > 0
        r_warped[m, :3] = np.clip(r_warped[m, :3].astype(np.float32) * 0.90, 0, 255).astype(np.uint8)

    out = composite_np(out, l_warped)
    out = composite_np(out, r_warped)

    # Upper torso shear + vertical stride bob
    upper = np.zeros_like(leg_src)
    upper[:waist_y + 16, :, :] = leg_src[:waist_y + 16, :, :]
    torso = np.zeros_like(leg_src)
    torso_h = max(1.0, float(waist_y))
    for y in range(0, waist_y + 16):
        t_up = max(0.0, (waist_y - y) / torso_h)
        src_y = int(round(y - bob_y))
        if src_y < 0 or src_y >= waist_y + 16:
            continue
        dx_row = int(round(lean_x * t_up + secondary_dx * (t_up ** 1.4)))
        row = upper[src_y, :, :]
        if dx_row == 0:
            torso[y, :, :] = row
        elif dx_row > 0:
            torso[y, dx_row:, :] = row[:-dx_row, :]
        else:
            torso[y, :dx_row, :] = row[-dx_row:, :]

    out = composite_np(out, torso)
    if shield_keep_x < w:
        out = composite_np(out, shift_layer(shield_layer, lean_x * 0.55 + secondary_dx * 0.4, bob_y * 0.65))

    bb = Image.fromarray(out, "RGBA").getchannel("A").getbbox()
    if bb is not None and bb[3] != 496:
        dy_fix = 496 - bb[3]
        if abs(dy_fix) <= 18:
            out = shift_layer(out, 0, dy_fix)
    return out


def warp_quadruped_stride(src_arr: np.ndarray, belly_y: int, phase: float, stride_x: float, bob_y: float) -> np.ndarray:
    """Articulated 4-leg gallop/prowl cycle for E07 MagChainHound (feet grounded at y=496)."""
    out = np.zeros_like(src_arr)
    ys, xs = np.where(src_arr[belly_y:498, :, 3] > 64)
    mid_x = int(round(xs.mean())) if len(xs) > 0 else 256

    hind = np.zeros_like(src_arr)
    front = np.zeros_like(src_arr)
    hind[belly_y:498, :mid_x, :] = src_arr[belly_y:498, :mid_x, :]
    front[belly_y:498, mid_x:, :] = src_arr[belly_y:498, mid_x:, :]

    def shear_pair(layer: np.ndarray, ph: float) -> np.ndarray:
        res = np.zeros_like(layer)
        dx_f = math.sin(ph) * stride_x
        lift_f = max(0.0, math.cos(ph)) * stride_x * 0.48
        span = max(1.0, 496.0 - belly_y)
        for y in range(belly_y, 498):
            t = max(0.0, min(1.0, (y - belly_y) / span))
            sy = y + int(round(lift_f * (t ** 1.3)))
            sx = int(round(dx_f * t))
            if belly_y <= sy < 498:
                row = layer[sy, :, :]
                if sx == 0:
                    res[y, :, :] = row
                elif sx > 0:
                    res[y, sx:, :] = row[:-sx, :]
                else:
                    res[y, :sx, :] = row[-sx:, :]
        return res

    out = composite_np(out, shear_pair(hind, phase))
    out = composite_np(out, shear_pair(front, phase + math.pi * 0.85))

    upper = np.zeros_like(src_arr)
    upper[:belly_y + 12, :, :] = src_arr[:belly_y + 12, :, :]
    out = composite_np(out, shift_layer(upper, math.sin(phase) * 4.0, bob_y))

    bb = Image.fromarray(out, "RGBA").getchannel("A").getbbox()
    if bb is not None and abs(496 - bb[3]) <= 18:
        out = shift_layer(out, 0, 496 - bb[3])
    return out


def build_breathing_idle(src_arr: np.ndarray, waist_y: int, dy: int = 5) -> np.ndarray:
    """Subtle breathing frame: lower body planted firmly at y=496, upper torso rises/settles slightly."""
    out = np.zeros_like(src_arr)
    out[waist_y:, :, :] = src_arr[waist_y:, :, :]
    upper = np.zeros_like(src_arr)
    upper[:waist_y + 8, :, :] = src_arr[:waist_y + 8, :, :]
    return composite_np(out, shift_layer(upper, 0, dy))


def build_crouch_pose(src_arr: np.ndarray, waist_y: int, crouch_px: int, lean_x: float) -> np.ndarray:
    """Seamless grounded crouch/anticipation pose keeping feet planted at y=496 with NO horizontal cut seam."""
    h, w, _ = src_arr.shape
    bb = Image.fromarray(src_arr, "RGBA").getchannel("A").getbbox()
    if bb is None:
        return src_arr.copy()
    bot = 496.0
    top = float(bb[1])
    orig_h = max(20.0, bot - top)
    new_h = max(orig_h * 0.62, orig_h - float(crouch_px) * 1.15)
    scale_y = new_h / orig_h
    im = Image.fromarray(src_arr, "RGBA")
    crop = im.crop((0, int(top), w, int(bot)))
    resized = crop.resize((w, max(1, int(round(new_h)))), Image.NEAREST)
    res_arr = np.asarray(resized).copy()
    canvas = np.zeros_like(src_arr)
    y0 = int(round(bot - res_arr.shape[0]))
    for r_i in range(res_arr.shape[0]):
        dst_y = y0 + r_i
        if not (0 <= dst_y < h):
            continue
        t_up = 1.0 - (r_i / max(1.0, float(res_arr.shape[0])))
        dx_row = int(round(lean_x * (t_up ** 1.15)))
        row = res_arr[r_i]
        if dx_row == 0:
            canvas[dst_y] = row
        elif dx_row > 0:
            canvas[dst_y, dx_row:] = row[:-dx_row]
        else:
            canvas[dst_y, :dx_row] = row[-dx_row:]
    return canvas


def add_glow_orb(arr: np.ndarray, center_xy, radius: float, color_rgb, core_white: bool = False) -> np.ndarray:
    """Subtle soft radial energy bloom (no harsh solid white circle dot!)."""
    h, w, _ = arr.shape
    cx, cy = float(center_xy[0]), float(center_xy[1])
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    dist = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
    falloff = np.clip(1.0 - dist / max(1.0, radius * 1.45), 0.0, 1.0) ** 2.2
    alpha = (falloff * 145.0).astype(np.uint8)
    ov = np.zeros((h, w, 4), dtype=np.uint8)
    ov[:, :, 0] = color_rgb[0]
    ov[:, :, 1] = color_rgb[1]
    ov[:, :, 2] = color_rgb[2]
    ov[:, :, 3] = alpha
    im = Image.fromarray(arr, "RGBA")
    im.alpha_composite(Image.fromarray(ov, "RGBA"))
    return np.asarray(im).copy()


def build_ground_enemy(
    code: str,
    stem: str,
    fw: int,
    fh: int,
    src_a_name: str,
    src_b_name: str,
    src_c_name: str,
    waist_y: int,
    stride_x: float,
    bob_amp: float,
    lean_amp: float,
    move_anim: str,
    move_fps: float,
    idle_fps: float,
    attack_cfg: dict,
    quadruped: bool = False,
) -> dict:
    a = clean_green_spill(load_rgba(src_a_name))
    b = clean_green_spill(load_rgba(src_b_name))
    c = clean_green_spill(load_rgba(src_c_name))

    # Measure original ingame scale from frame_h - 8 / content height of frame a (identical to make_enemy_sheets.py)
    bb_a = Image.fromarray(a, "RGBA").getchannel("A").getbbox()
    ch_a = max(1, bb_a[3] - bb_a[1])
    cw_a = max(1, bb_a[2] - bb_a[0])
    # Fit conservatively inside (fw-6, fh-8) so extended legs & attack arcs never clip!
    bb_c = Image.fromarray(c, "RGBA").getchannel("A").getbbox()
    cw_c = max(1, bb_c[2] - bb_c[0])
    ch_c = max(1, bb_c[3] - bb_c[1])
    src_scale = min((fh - 8) / ch_a, (fw - 8) / max(cw_a + stride_x * 1.4, cw_c), (fh - 6) / ch_c)

    # Center X from frame a bbox, bottom strictly at y=496 -> y=fh!
    anchor_x = (bb_a[0] + bb_a[2]) * 0.5
    dst_anchor = (fw * 0.5, float(fh))

    def pack(arr_512: np.ndarray) -> Image.Image:
        return fit_to_frame(arr_512, fw, fh, src_scale, (anchor_x, 496.0), dst_anchor)

    raw_frames = []
    # 0..5: 6-frame smooth biomechanic stride cycle!
    for i in range(6):
        ph = (i / 6.0) * math.tau
        bob = -abs(math.sin(ph)) * bob_amp  # lift gently mid-step, dip on contact
        lean = math.sin(ph * 2.0) * (lean_amp * 0.45) + lean_amp * 0.55
        if quadruped:
            fr = warp_quadruped_stride(a, waist_y, ph, stride_x, bob)
        else:
            # Blend subtle secondary weapon/scarf sway across frames
            base_pose = a if i in (0, 1, 5) else b
            keep_x = 304 if code == "E02" else 9999
            fr = warp_ground_stride(base_pose, waist_y, ph, stride_x, bob, lean, secondary_dx=math.cos(ph) * 4.5, shield_keep_x=keep_x)
        raw_frames.append(fr)

    # 6..9: 4 progressive windup -> anticipation -> peak strike -> recoil frames!
    if code == "E02":
        # Heavy Shield Mech: brace crouch -> pull shield back & glow -> pre-ram lean -> full bash shockburst (c)
        f6 = build_crouch_pose(a, waist_y, 12, -10)
        f7 = add_glow_orb(build_crouch_pose(a, waist_y, 20, -16), (370, 250), 34, (40, 228, 255))
        f8 = add_glow_orb(build_crouch_pose(b, waist_y, 22, 18), (390, 240), 46, (85, 242, 255))
        f9 = c
        raw_frames.extend([f6, f7, f8, f9])
    elif code == "E03":
        # Cyber Ninja: crouch draw -> blade glint coiled -> lunge entry -> FULL pink crescent arc (c)!
        f6 = build_crouch_pose(a, waist_y, 24, -18)
        f7 = add_glow_orb(build_crouch_pose(b, waist_y, 32, -26), (178, 285), 24, (255, 65, 175))
        # Build clean pre-slash lunge from a without c's huge crescent arc
        f8 = add_glow_orb(build_crouch_pose(a, waist_y, 28, 28), (345, 275), 32, (255, 95, 195))
        f9 = c
        raw_frames.extend([f6, f7, f8, f9])
    elif code == "E04":
        # Railgun Trooper: brace -> rear coil charge -> barrel glow rising -> full amber discharge (c)
        f6 = build_crouch_pose(a, waist_y, 8, -8)
        f7 = add_glow_orb(build_crouch_pose(a, waist_y, 12, -10), (315, 252), 20, (255, 178, 36))
        f8 = add_glow_orb(build_crouch_pose(b, waist_y, 14, -12), (432, 258), 32, (255, 212, 58))
        f9 = c
        raw_frames.extend([f6, f7, f8, f9])
    elif code == "E05":
        # Mortar Tech: brace crouch -> dorsal tube glow -> pre-ignition -> full blue blast (c)
        f6 = build_crouch_pose(a, waist_y, 10, -4)
        f7 = add_glow_orb(build_crouch_pose(a, waist_y, 16, -8), (290, 92), 24, (58, 176, 255))
        f8 = add_glow_orb(build_crouch_pose(b, waist_y, 18, -10), (312, 72), 36, (105, 224, 255))
        f9 = c
        raw_frames.extend([f6, f7, f8, f9])
    elif code == "E07":
        # MagChainHound: low coiled crouch (6,7) -> snapping airborne pounce c (8,9)
        f6 = build_crouch_pose(a, waist_y, 16, -16)
        f7 = build_crouch_pose(a, waist_y, 26, -24)
        f8 = shift_layer(c, 0, -14)
        f9 = c
        raw_frames.extend([f6, f7, f8, f9])
    elif code == "E08":
        # Refract Sniper: cloak settle -> half-kneel -> red prism flare -> locked crouch aim (c)
        f6 = build_crouch_pose(a, waist_y, 20, -6)
        f7 = add_glow_orb(build_crouch_pose(a, waist_y, 44, 6), (345, 286), 22, (255, 62, 100))
        f8 = add_glow_orb(build_crouch_pose(b, waist_y, 72, 10), (368, 304), 30, (255, 86, 122))
        f9 = c
        raw_frames.extend([f6, f7, f8, f9])

    # Frame 10: subtle breathing idle frame (from a)
    raw_frames.append(build_breathing_idle(a, waist_y, dy=5))

    frames = [pack(f) for f in raw_frames]
    animations = {
        "idle": ([0, 10], True, idle_fps),
        move_anim: ([0, 1, 2, 3, 4, 5], True, move_fps),
    }
    animations.update(attack_cfg)
    return save_sheet_and_tres(code, stem, frames, fw, fh, airborne=False, animations=animations)


def save_sheet_and_tres(code: str, stem: str, frames: list, fw: int, fh: int, airborne: bool, animations: dict) -> dict:
    # Remove any old sheets matching this stem with different dimensions
    for old_f in os.listdir(OUT_DIR):
        if old_f.startswith(stem + "_sheet_") and (old_f.endswith(".png") or old_f.endswith(".png.import")):
            os.remove(os.path.join(OUT_DIR, old_f))

    n = len(frames)
    sw, sh = fw * n, fh
    sheet = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    for i, fr in enumerate(frames):
        sheet.paste(fr, (i * fw, 0))

    sheet_name = f"{stem}_sheet_{sw}x{sh}.png"
    tres_name = f"{stem}_frames.tres"
    sheet.save(os.path.join(OUT_DIR, sheet_name))

    lines = [
        f'[gd_resource type="SpriteFrames" load_steps={n + 2} format=3]',
        "",
        f'[ext_resource type="Texture2D" path="res://assets/sprites/enemies_new/{sheet_name}" id="1"]',
        "",
    ]
    for i in range(n):
        lines.extend([
            f'[sub_resource type="AtlasTexture" id="AtlasTexture_{i}"]',
            'atlas = ExtResource("1")',
            f"region = Rect2({i * fw}, 0, {fw}, {fh})",
            "",
        ])

    lines.append("[resource]")
    anim_blocks = []
    for aname, (idx_list, loop_flag, fps) in animations.items():
        frame_items = []
        for idx in idx_list:
            frame_items.append(
                '{\n"duration": 1.0,\n"texture": SubResource("AtlasTexture_%d")\n}' % idx
            )
        block = (
            '{\n'
            f'"frames": [{", ".join(frame_items)}],\n'
            f'"loop": {"true" if loop_flag else "false"},\n'
            f'"name": &"{aname}",\n'
            f'"speed": {fps:.1f}\n'
            '}'
        )
        anim_blocks.append(block)
    lines.append(f'animations = [{", ".join(anim_blocks)}]')
    lines.append("")

    with open(os.path.join(OUT_DIR, tres_name), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines))

    print(f"Built {code}: {sheet_name} ({n} frames of {fw}x{fh})")
    return {
        "sheet": sheet_name,
        "tres": tres_name,
        "frame": [fw, fh],
        "frame_count": n,
        "airborne": airborne,
        "animations": {k: v[0] for k, v in animations.items()},
    }


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    atlas = {}
    atlas["E01"] = build_e01()
    atlas["E02"] = build_ground_enemy(
        "E02", "e02_heavy_shield", 132, 132,
        "E02_heavy_shield_a.png", "E02_heavy_shield_b.png", "E02_heavy_shield_c.png",
        waist_y=292, stride_x=34.0, bob_amp=10.0, lean_amp=8.0,
        move_anim="walk", move_fps=11.0, idle_fps=4.0,
        attack_cfg={
            "bash_windup": ([6, 7, 8], False, 5.2),
            "bash_charge": ([8, 9, 8], True, 14.0),
        },
    )
    atlas["E03"] = build_ground_enemy(
        "E03", "e03_cyber_ninja", 140, 120,
        "E03_cyber_ninja_a.png", "E03_cyber_ninja_b.png", "E03_cyber_ninja_c.png",
        waist_y=295, stride_x=42.0, bob_amp=14.0, lean_amp=14.0,
        move_anim="run", move_fps=14.0, idle_fps=4.5,
        attack_cfg={
            "telegraph": ([6, 7, 8], False, 6.5),
            "iaido_dash": ([8, 9, 9], True, 16.0),
        },
    )
    atlas["E04"] = build_ground_enemy(
        "E04", "e04_railgun", 148, 112,
        "E04_railgun_a.png", "E04_railgun_b.png", "E04_railgun_c.png",
        waist_y=320, stride_x=28.0, bob_amp=8.0, lean_amp=6.0,
        move_anim="walk", move_fps=11.0, idle_fps=4.0,
        attack_cfg={
            "aim_rail": ([6, 7, 8, 9], False, 5.6),
        },
    )
    atlas["E05"] = build_ground_enemy(
        "E05", "e05_mortar", 120, 112,
        "E05_mortar_a.png", "E05_mortar_b.png", "E05_mortar_c.png",
        waist_y=316, stride_x=24.0, bob_amp=8.0, lean_amp=5.0,
        move_anim="walk", move_fps=10.5, idle_fps=4.0,
        attack_cfg={
            "fire_mortar": ([6, 7, 8, 9], False, 5.2),
        },
    )
    atlas["E06"] = build_e06()
    atlas["E07"] = build_ground_enemy(
        "E07", "e07_mag_hound", 132, 72,
        "E07_mag_hound_a.png", "E07_mag_hound_b.png", "E07_mag_hound_c.png",
        waist_y=375, stride_x=36.0, bob_amp=12.0, lean_amp=10.0,
        move_anim="prowl", move_fps=13.0, idle_fps=4.5,
        attack_cfg={
            "lunge": ([6, 7, 8, 9], False, 8.0),
        },
        quadruped=True,
    )
    atlas["E08"] = build_ground_enemy(
        "E08", "e08_refract_sniper", 148, 122,
        "E08_refract_sniper_a.png", "E08_refract_sniper_b.png", "E08_refract_sniper_c.png",
        waist_y=315, stride_x=30.0, bob_amp=9.0, lean_amp=8.0,
        move_anim="walk", move_fps=11.0, idle_fps=4.0,
        attack_cfg={
            "aim": ([6, 7, 8, 9], False, 6.0),
        },
    )

    with open(ATLAS_JSON, "w", encoding="utf-8") as f:
        json.dump(atlas, f, indent=2, ensure_ascii=False)
        f.write("\n")
    print("Updated enemy_atlas.json cleanly.")


if __name__ == "__main__":
    main()
