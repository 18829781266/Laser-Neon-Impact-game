import os
import sys
import wave
from PIL import Image
import numpy as np

sys.stdout.reconfigure(encoding="utf-8")

BUNDLE = r"C:\Users\admin\.gemini\antigravity\brain\b8b49936-d29d-422f-84b9-97acf342ad4c\scratch\bundle_20261225\NeonBreaker_全部图片合集"
SPR_DIR = os.path.join(BUNDLE, "03_子弹精灵原图")
WM_DIR = os.path.join(BUNDLE, "02_僚机")

PROJ = r"C:\Users\admin\.gemini\antigravity\scratch\Laser-Neon-Impact-game"
OUT_BULLETS = os.path.join(PROJ, "assets", "sprites", "vfx", "bullets")
OUT_VFX = os.path.join(PROJ, "assets", "sprites", "vfx")
OUT_HOSHINO = os.path.join(PROJ, "assets", "sprites", "hoshino")
OUT_AUDIO = os.path.join(PROJ, "assets", "audio")
PIRANHA_PACK = r"C:\Users\admin\.gemini\antigravity\brain\b8b49936-d29d-422f-84b9-97acf342ad4c\scratch\piranha_pack_20261228"
PIRANHA_WAV_SRC = r"C:\Users\admin\.gemini\antigravity\brain\b8b49936-d29d-422f-84b9-97acf342ad4c\.user_uploaded\uploaded_media_1798512693443.wav"
os.makedirs(OUT_BULLETS, exist_ok=True)
os.makedirs(OUT_VFX, exist_ok=True)
os.makedirs(OUT_HOSHINO, exist_ok=True)
os.makedirs(OUT_AUDIO, exist_ok=True)


def hue_shift_rgba(im: Image.Image, shift: float) -> Image.Image:
    """Vectorized HSV hue shift preserving white-hot core saturation and alpha."""
    arr = np.array(im.convert("RGBA"), dtype=np.float32)
    rgb = arr[:, :, :3] / 255.0
    a = arr[:, :, 3:4]
    mx = rgb.max(axis=-1)
    mn = rgb.min(axis=-1)
    diff = mx - mn
    h = np.zeros_like(mx)
    mask = diff > 1e-6
    r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]
    rm = mask & (mx == r)
    gm = mask & (mx == g)
    bm = mask & (mx == b)
    h[rm] = ((g[rm] - b[rm]) / diff[rm]) % 6.0
    h[gm] = ((b[gm] - r[gm]) / diff[gm]) + 2.0
    h[bm] = ((r[bm] - g[bm]) / diff[bm]) + 4.0
    h = ((h / 6.0) + shift) % 1.0
    s = np.where(mx > 1e-6, diff / np.maximum(mx, 1e-6), 0.0)
    v = mx

    h6 = h * 6.0
    i = np.floor(h6).astype(np.int32) % 6
    f = h6 - np.floor(h6)
    p = v * (1.0 - s)
    q = v * (1.0 - f * s)
    t = v * (1.0 - (1.0 - f) * s)
    out_r = np.choose(i, [v, q, p, p, t, v])
    out_g = np.choose(i, [t, v, v, q, p, p])
    out_b = np.choose(i, [p, p, t, v, v, q])
    out_rgb = np.clip(np.round(np.dstack([out_r, out_g, out_b]) * 255.0), 0, 255)
    out = np.concatenate([out_rgb, a], axis=-1).astype(np.uint8)
    return Image.fromarray(out, mode="RGBA")


def center_and_resize_orb(im: Image.Image, target: int = 256) -> Image.Image:
    rgba = np.array(im.convert("RGBA"), dtype=np.float32)
    a = rgba[:, :, 3]
    r, g, b = rgba[:, :, 0], rgba[:, :, 1], rgba[:, :, 2]
    white_mask = (a > 200) & (r > 246) & (g > 246) & (b > 235)
    if white_mask.sum() < 12:
        lum = (0.3 * r + 0.5 * g + 0.2 * b) * (a / 255.0)
        thr = np.percentile(lum[a > 20], 99.5)
        white_mask = lum >= thr
    ys, xs = np.where(white_mask)
    cx, cy = float(xs.mean()), float(ys.mean())
    h, w = rgba.shape[:2]
    half = int(np.ceil(max(cx, w - cx, cy, h - cy))) + 8
    side = half * 2
    canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    px = int(round(half - cx))
    py = int(round(half - cy))
    canvas.paste(im.convert("RGBA"), (px, py))
    return canvas.resize((target, target), Image.Resampling.LANCZOS)


def main() -> None:
    # 1) 7 centered orbs (256x256)
    orb_sources = {
        "gold_orb": Image.open(os.path.join(SPR_DIR, "gold_orb_透明.png")),
        "cyan_orb": Image.open(os.path.join(SPR_DIR, "cyan_orb_透明.png")),
        "red_orb": Image.open(os.path.join(SPR_DIR, "red_orb_透明.png")),
        "purple_orb": Image.open(os.path.join(SPR_DIR, "purple_orb_透明.png")),
        "green_orb": Image.open(os.path.join(SPR_DIR, "green_orb_透明.png")),
    }
    orb_sources["blue_orb"] = hue_shift_rgba(orb_sources["cyan_orb"], +0.095)
    orb_sources["pink_orb"] = hue_shift_rgba(orb_sources["red_orb"], -0.075)
    for name, src_im in orb_sources.items():
        out = center_and_resize_orb(src_im, 256)
        path = os.path.join(OUT_BULLETS, f"{name}.png")
        out.save(path)
        print(f"SAVED {name}.png {out.size}")

    # 2) 6 right-facing (+X) plasma shuttles (320x106)
    plasma_sources = {
        "blue_plasma": Image.open(os.path.join(SPR_DIR, "blue_plasma_透明.png")),
        "red_plasma": Image.open(os.path.join(SPR_DIR, "red_plasma_透明.png")),
        "purple_plasma": Image.open(os.path.join(SPR_DIR, "purple_plasma_透明.png")),
        "green_plasma": Image.open(os.path.join(SPR_DIR, "green_plasma_透明.png")),
        "pink_plasma": Image.open(os.path.join(SPR_DIR, "pink_plasma_透明.png")),
    }
    plasma_sources["gold_plasma"] = hue_shift_rgba(plasma_sources["red_plasma"], +0.105)
    for name, src_im in plasma_sources.items():
        out = src_im.convert("RGBA").resize((320, 106), Image.Resampling.LANCZOS)
        path = os.path.join(OUT_BULLETS, f"{name}.png")
        out.save(path)
        print(f"SAVED {name}.png {out.size}")

    # 3) 1 right-facing (+X) missile (360x88)
    mis = Image.open(os.path.join(SPR_DIR, "missile_透明.png")).convert("RGBA")
    mis_out = mis.resize((360, 88), Image.Resampling.LANCZOS)
    mis_out.save(os.path.join(OUT_BULLETS, "enemy_missile.png"))
    print(f"SAVED enemy_missile.png {mis_out.size}")

    # 4) 1 left-rolling obsidian magma sphere with horizontal rightward flame+smoke tail
    mag = Image.open(os.path.join(SPR_DIR, "magma_透明.png")).convert("RGBA")
    # Rotate -145 deg so bottom-left flame tail points RIGHT (+X) and boulder leads LEFT (-X)
    mag_rot = mag.rotate(-145.0, resample=Image.Resampling.BICUBIC, expand=True)
    ma = np.array(mag_rot)
    ys, xs = np.where(ma[:, :, 3] > 2)
    x0 = max(0, int(xs.min()) - 2)
    y0 = max(0, int(ys.min()) - 2)
    x1 = min(ma.shape[1], int(xs.max()) + 3)
    y1 = min(ma.shape[0], int(ys.max()) + 3)
    mag_crop = mag_rot.crop((x0, y0, x1, y1))
    cw, ch = mag_crop.size
    new_h = 160
    new_w = max(160, int(round(cw * (new_h / float(ch)))))
    mag_out = mag_crop.resize((new_w, new_h), Image.Resampling.LANCZOS)
    mag_out.save(os.path.join(OUT_BULLETS, "magma_roller.png"))
    print(f"SAVED magma_roller.png {mag_out.size}")

    # 5) Upgrade lossless wingman masters in assets/sprites/hoshino/
    base_wm = Image.open(os.path.join(WM_DIR, "基础僚机_透明原图.png")).convert("RGBA")
    wm_out = base_wm.resize((530, 373), Image.Resampling.LANCZOS)
    wm_out.save(os.path.join(OUT_HOSHINO, "mothership_wingman.png"))
    print(f"SAVED mothership_wingman.png {wm_out.size}")

    salvo_wm = Image.open(os.path.join(WM_DIR, "僚机导弹帧_腹下发射v4_透明512.png")).convert("RGBA")
    sa = np.array(salvo_wm)
    sy, sx = np.where(sa[:, :, 3] > 2)
    sx0 = max(0, int(sx.min()) - 2)
    sy0 = max(0, int(sy.min()) - 2)
    sx1 = min(sa.shape[1], int(sx.max()) + 3)
    sy1 = min(sa.shape[0], int(sy.max()) + 3)
    salvo_out = salvo_wm.crop((sx0, sy0, sx1, sy1))
    salvo_out.save(os.path.join(OUT_HOSHINO, "wingman_drone_salvo.png"))
    print(f"SAVED wingman_drone_salvo.png {salvo_out.size}")

    # 6) Despill & export Hoshino dark obsidian-magenta homing missile (256x60 RGBA, compact 1959:456 aspect ratio)
    pm_src = r"C:\Users\admin\.gemini\antigravity\brain\b8b49936-d29d-422f-84b9-97acf342ad4c\.user_uploaded\media_1798439161256_e9013abe.png"
    if os.path.exists(pm_src):
        pm_out = build_despilled_homing_missile(pm_src)
        pm_out.save(os.path.join(OUT_HOSHINO, "hoshino_homing_missile.png"))
        print(f"SAVED hoshino_homing_missile.png {pm_out.size}")

    # 7) Despill & export Ryan magma piranha swarm assets
    build_ryan_piranha_assets()
    # 8) Export Ryan ultimate volcanic crater chasm & high-contrast clear piranha sprites
    build_ryan_ult_geyser_assets()


def despill_magma_rgba(im: Image.Image) -> Image.Image:
    """Remove #00FF00 chroma spill from dark rock/flame edges while keeping white-yellow cores and warm flames."""
    arr = np.array(im.convert("RGBA"), dtype=np.int32)
    r, g, b, a = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2], arr[:, :, 3]
    is_core = (r >= 238) & (g >= 220) & (b >= 120)
    is_warm = r >= (g + 12)
    spill_mask = (a > 0) & (~is_core) & (~is_warm) & (
        (g > r - 6) | ((r < 180) & (b < 95) & (g > 0.70 * r + 10.0))
    )
    g_orig = g.copy()
    g_cap = np.round(0.86 * r + 0.12 * b).astype(np.int32)
    g[spill_mask] = np.minimum(g[spill_mask], g_cap[spill_mask])
    excess = g_orig - g
    fade_mask = spill_mask & (excess > 16) & ((a < 235) | (r < 185))
    alpha_keep = np.clip(1.0 - excess[fade_mask].astype(np.float32) / 85.0, 0.0, 1.0)
    a[fade_mask] = np.round(a[fade_mask].astype(np.float32) * alpha_keep).astype(np.int32)
    arr[:, :, 1] = g
    arr[:, :, 3] = a
    # Zero RGB on fully transparent pixels so LANCZOS never bleeds hidden chroma green inward.
    arr[a == 0, :3] = 0
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGBA")


def build_ryan_piranha_assets() -> None:
    fissure_src = os.path.join(PIRANHA_PACK, "80_地面熔岩裂缝_透明.png")
    piranha_src = os.path.join(PIRANHA_PACK, "83_熔岩食人鱼v2_透明.png")
    if os.path.exists(fissure_src):
        im_f = despill_magma_rgba(
            despill_magma_rgba(Image.open(fissure_src)).resize((780, 416), Image.Resampling.LANCZOS)
        )
        out_f = os.path.join(OUT_VFX, "ryan_magma_fissure_decal.png")
        im_f.save(out_f)
        print(f"SAVED ryan_magma_fissure_decal.png {im_f.size}")
    if os.path.exists(piranha_src):
        im_p = despill_magma_rgba(
            despill_magma_rgba(Image.open(piranha_src)).resize((256, 224), Image.Resampling.LANCZOS)
        )
        out_p = os.path.join(OUT_VFX, "ryan_lava_piranha.png")
        im_p.save(out_p)
        print(f"SAVED ryan_lava_piranha.png {im_p.size}")
    build_ryan_piranha_audio()


def _xfade_concat(seg_a: np.ndarray, seg_b: np.ndarray, xf: int) -> np.ndarray:
    w = (0.5 - 0.5 * np.cos(np.linspace(0.0, np.pi, xf, dtype=np.float32)))[:, None]
    blend = seg_a[-xf:] * (1.0 - w) + seg_b[:xf] * w
    return np.concatenate([seg_a[:-xf], blend, seg_b[xf:]], axis=0)


def build_ryan_piranha_audio() -> None:
    if not os.path.exists(PIRANHA_WAV_SRC):
        print(f"SKIP missing audio source: {PIRANHA_WAV_SRC}")
        return
    with wave.open(PIRANHA_WAV_SRC, "rb") as w:
        ch = w.getnchannels()
        sw = w.getsampwidth()
        sr = w.getframerate()
        raw = w.readframes(w.getnframes())
    if sw != 2:
        raise ValueError(f"Expected 16-bit PCM WAV, got sampwidth={sw}")
    arr = np.frombuffer(raw, dtype=np.int16).astype(np.float32).reshape(-1, ch)
    xf = int(0.16 * sr)
    seg1 = arr[0 : int(1.34 * sr)]
    seg2 = arr[int(0.26 * sr) : int(1.44 * sr)]
    seg3 = arr[int(1.12 * sr) : int(2.10 * sr)]
    merged = _xfade_concat(_xfade_concat(seg1, seg2, xf), seg3, xf)
    pcm = np.clip(np.round(merged), -32768, 32767).astype(np.int16)
    out_wav = os.path.join(OUT_AUDIO, "lava_piranha_swarm_user.wav")
    with wave.open(out_wav, "wb") as wo:
        wo.setnchannels(ch)
        wo.setsampwidth(2)
        wo.setframerate(sr)
        wo.writeframes(pcm.tobytes())
    dur = pcm.shape[0] / float(sr)
    print(f"SAVED lava_piranha_swarm_user.wav frames={pcm.shape[0]} dur={dur:.3f}s ch={ch} sr={sr}")


def build_ryan_ult_geyser_assets() -> None:
    ref_jpg = r"C:\Users\admin\.gemini\antigravity\brain\b8b49936-d29d-422f-84b9-97acf342ad4c\.user_uploaded\media_1798518209357_9c3fdff5.jpg"
    if os.path.exists(ref_jpg):
        im = Image.open(ref_jpg).convert("RGB")
        # Crop centered on crater (cx=466, floor_y=328): x in [186..746], y in [294..411] -> (560, 117)
        crop = np.array(im.crop((186, 294, 746, 411)), dtype=np.float32)
        h, w = crop.shape[:2]
        r, g, b = crop[:, :, 0], crop[:, :, 1], crop[:, :, 2]
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        dx = np.abs(xx - 280.0)
        dy = yy - 34.0
        bowl_hw = np.clip(156.0 - 0.48 * np.maximum(0.0, dy), 110.0, 156.0)
        a_bowl = np.where(dy >= -4.0, np.clip((bowl_hw - dx) / 16.0, 0.0, 1.0), 0.0)
        a_bowl = np.where((dy >= -4.0) & (dx <= bowl_hw - 16.0), 1.0, a_bowl)
        # Soft feather along top edge of molten throat so it melts into the flame geyser above
        a_bowl *= np.clip((dy + 4.0) / 8.0, 0.0, 1.0)
        lip_top = np.where(dx < 68.0, -8.0, -24.0 * np.clip(1.0 - np.abs(dx - 145.0) / 135.0, 0.0, 1.0))
        warm_rock = ((r > b + 12.0) & (r > 38.0)) | ((dy >= -4.0) & (dy <= 14.0) & (dx < 232.0) & (r + g + b < 165.0) & (b < r + 28.0))
        a_rim = np.where(
            (dy >= lip_top) & warm_rock,
            np.clip((272.0 - dx) / 24.0, 0.0, 1.0)
            * np.clip((dy - lip_top) / 6.0, 0.0, 1.0)
            * np.clip((24.0 - dy) / 8.0, 0.0, 1.0),
            0.0,
        )
        alpha = np.clip(np.maximum(a_bowl, a_rim), 0.0, 1.0)
        rgb = crop.copy()
        rgb[alpha <= 0.01] = 0.0
        rgba = np.dstack([rgb, alpha * 255.0]).clip(0, 255).astype(np.uint8)
        crater_im = Image.fromarray(rgba, mode="RGBA").resize((812, 170), Image.Resampling.LANCZOS)
        out_c = os.path.join(OUT_VFX, "ryan_ult_magma_crater.png")
        crater_im.save(out_c)
        print(f"SAVED ryan_ult_magma_crater.png {crater_im.size}")

    src_p = os.path.join(OUT_VFX, "ryan_lava_piranha.png")
    if os.path.exists(src_p):
        pa = np.array(Image.open(src_p).convert("RGBA"), dtype=np.float32)
        pr, pg, pb, pa_a = pa[:, :, 0], pa[:, :, 1], pa[:, :, 2], pa[:, :, 3]
        dark_mask = (pa_a > 0) & (pr < 205.0) & (pg < 115.0)
        pa[dark_mask, 0:3] *= 0.56
        core_mask = (pa_a > 0) & (pr >= 220.0) & (pg >= 170.0)
        pa[core_mask, 0:3] = np.clip(pa[core_mask, 0:3] * 1.08, 0.0, 255.0)
        clear_im = Image.fromarray(np.clip(pa, 0, 255).astype(np.uint8), mode="RGBA")
        out_p = os.path.join(OUT_VFX, "ryan_ult_clear_piranha.png")
        clear_im.save(out_p)
        print(f"SAVED ryan_ult_clear_piranha.png {clear_im.size}")

        # Vivid molten orange-red armored piranha with crisp dark crimson-obsidian outline & creases
        ma = np.array(Image.open(src_p).convert("RGBA"), dtype=np.float32)
        mr, mg, mb, ma_a = ma[:, :, 0], ma[:, :, 1], ma[:, :, 2], ma[:, :, 3]
        solid = ma_a > 72.0
        padded = np.pad(solid, 1, mode="constant", constant_values=False)
        eroded = (
            padded[:-2, :-2] & padded[:-2, 1:-1] & padded[:-2, 2:]
            & padded[1:-1, :-2] & padded[1:-1, 1:-1] & padded[1:-1, 2:]
            & padded[2:, :-2] & padded[2:, 1:-1] & padded[2:, 2:]
        )
        padded2 = np.pad(eroded, 1, mode="constant", constant_values=False)
        eroded2 = (
            padded2[:-2, :-2] & padded2[:-2, 1:-1] & padded2[:-2, 2:]
            & padded2[1:-1, :-2] & padded2[1:-1, 1:-1] & padded2[1:-1, 2:]
            & padded2[2:, :-2] & padded2[2:, 1:-1] & padded2[2:, 2:]
        )
        outline = (ma_a > 28.0) & (~eroded2)
        lum = 0.35 * mr + 0.45 * mg + 0.20 * mb
        is_hot_flame_or_core = (mr >= 216.0) | ((mr > 168.0) & (mr > mb * 2.25))
        is_crease = (ma_a > 28.0) & (~is_hot_flame_or_core) & (lum < 40.0)
        is_rock_scale = (ma_a > 28.0) & (~is_hot_flame_or_core) & (~outline) & (~is_crease)

        dark_mask = outline | is_crease
        ma[dark_mask, 0] = 30.0 + 0.20 * lum[dark_mask]
        ma[dark_mask, 1] = 8.0 + 0.06 * lum[dark_mask]
        ma[dark_mask, 2] = 6.0 + 0.04 * lum[dark_mask]

        t = np.clip((lum[is_rock_scale] - 32.0) / 102.0, 0.0, 1.0)
        ma[is_rock_scale, 0] = 148.0 + 96.0 * (t ** 0.78)
        ma[is_rock_scale, 1] = 26.0 + 88.0 * (t ** 1.25)
        ma[is_rock_scale, 2] = 6.0 + 18.0 * (t ** 1.45)

        eye_mouth = (ma_a > 0) & (mr >= 225.0) & (mg >= 175.0)
        ma[eye_mouth, 0:3] = np.clip(ma[eye_mouth, 0:3] * 1.10, 0.0, 255.0)
        ma[ma_a == 0, 0:3] = 0.0
        molten_im = Image.fromarray(np.clip(ma, 0, 255).astype(np.uint8), mode="RGBA")
        out_m = os.path.join(OUT_VFX, "ryan_molten_orange_piranha.png")
        molten_im.save(out_m)
        print(f"SAVED ryan_molten_orange_piranha.png {molten_im.size}")

    pillar_src = os.path.join(PIRANHA_PACK, "81_熔岩火柱_透明.png")
    if os.path.exists(pillar_src):
        pil = despill_magma_rgba(Image.open(pillar_src))

        # 1) Organic billowing curly flame crown bouquet (192x224 RGBA)
        c1 = pil.crop((180, 0, 1098, 1060))
        pad1 = 24
        canv1 = Image.new("RGBA", (c1.width + pad1 * 2, c1.height + pad1 * 2), (0, 0, 0, 0))
        canv1.paste(c1, (pad1, pad1))
        a1 = np.array(canv1, dtype=np.float32)
        h1, w1 = a1.shape[:2]
        yy1, xx1 = np.mgrid[0:h1, 0:w1].astype(np.float32)
        v1 = yy1 / float(h1)
        bot_f = np.clip((1.0 - v1) / 0.28, 0.0, 1.0) ** 0.85
        top_f = np.clip(v1 / 0.05, 0.0, 1.0)
        side_d = np.abs(xx1 / float(w1) - 0.5) * 2.0
        side_f = np.clip((1.0 - side_d) / 0.14, 0.0, 1.0)
        a1[:, :, 3] = np.clip(a1[:, :, 3] * bot_f * top_f * side_f, 0.0, 255.0)
        a1[a1[:, :, 3] == 0, 0:3] = 0.0
        bq_im = despill_magma_rgba(
            Image.fromarray(a1.astype(np.uint8), mode="RGBA").resize((192, 224), Image.Resampling.LANCZOS)
        )
        bq_arr = np.array(bq_im)
        bq_arr[bq_arr[:, :, 3] == 0, 0:3] = 0
        bq_im = Image.fromarray(bq_arr, mode="RGBA")
        bq_im.save(os.path.join(OUT_VFX, "ryan_flame_bouquet.png"))
        print(f"SAVED ryan_flame_bouquet.png {bq_im.size}")

        # 2) Detached curling fire lobe clump (112x128 RGBA)
        c2 = pil.crop((540, 20, 1060, 660))
        pad2 = 28
        canv2 = Image.new("RGBA", (c2.width + pad2 * 2, c2.height + pad2 * 2), (0, 0, 0, 0))
        canv2.paste(c2, (pad2, pad2))
        a2 = np.array(canv2, dtype=np.float32)
        h2, w2 = a2.shape[:2]
        yy2, xx2 = np.mgrid[0:h2, 0:w2].astype(np.float32)
        dx2 = (xx2 - 0.52 * w2) / (0.48 * w2)
        dy2 = (yy2 - 0.48 * h2) / (0.48 * h2)
        d2 = np.sqrt(dx2 * dx2 + dy2 * dy2)
        env2 = np.clip((1.05 - d2) / 0.35, 0.0, 1.0) ** 0.85
        a2[:, :, 3] = np.clip(a2[:, :, 3] * env2, 0.0, 255.0)
        a2[a2[:, :, 3] == 0, 0:3] = 0.0
        cl_im = despill_magma_rgba(
            Image.fromarray(a2.astype(np.uint8), mode="RGBA").resize((112, 128), Image.Resampling.LANCZOS)
        )
        cl_arr = np.array(cl_im)
        cl_arr[cl_arr[:, :, 3] == 0, 0:3] = 0
        cl_im = Image.fromarray(cl_arr, mode="RGBA")
        cl_im.save(os.path.join(OUT_VFX, "ryan_flame_clump.png"))
        print(f"SAVED ryan_flame_clump.png {cl_im.size}")


def build_despilled_homing_missile(src_path: str) -> Image.Image:
    im = Image.open(src_path).convert("RGBA")
    arr = np.array(im, dtype=np.int32)
    r, g, b, a = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2], arr[:, :, 3]
    # Preserve neutral cool-blue/silver metallic speculars on the obsidian hull
    is_steel = (np.abs(r - g) <= 18) & (b >= g - 6)
    g_orig = g.copy()
    g_cap = np.round(0.40 * r + 0.52 * b).astype(np.int32)
    target_g = np.maximum(b + 8, g_cap)
    spill_mask = (a > 0) & (~is_steel) & (g > target_g)
    g[spill_mask] = np.minimum(g[spill_mask], target_g[spill_mask])
    excess = g_orig - g
    fade_mask = spill_mask & (excess > 18) & ((a < 235) | (np.maximum(r, b) < 175))
    alpha_keep = np.clip(1.0 - excess[fade_mask].astype(np.float32) / 95.0, 0.0, 1.0)
    a[fade_mask] = np.round(a[fade_mask].astype(np.float32) * alpha_keep).astype(np.int32)
    arr[:, :, 1] = g
    arr[:, :, 3] = a
    clean = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGBA")
    return clean.resize((256, 60), Image.Resampling.LANCZOS)


if __name__ == "__main__":
    main()
