"""Generate redesigned Ryan Soul Slash (发魂斩 / proj_sword_beam) and Flying Blade (fx_flying_blade)
pixel VFX sprite sheets — ZERO rockets, pure vivid cyber-neon crescent soul-blade waves.

Updates:
- assets/vfx/pixelfx/proj_sword_beam.png  (3x8 = 24 frames, 128x128 each = 384x1024)
- assets/vfx/pixelfx/fx_flying_blade.png  (3x8 = 24 frames, 96x48 each  = 288x384)
- assets/vfx/pixelfx/manifest.json        (matching frame_size, pivot, content_scale, fps)
"""
import json
import math
import os
import sys
import numpy as np
from PIL import Image, ImageDraw

sys.stdout.reconfigure(encoding="utf-8")

REPO = r"C:\Users\admin\.gemini\antigravity\scratch\Laser-Neon-Impact-game"
OUT_DIR = os.path.join(REPO, "assets", "vfx", "pixelfx")
MANIFEST_PATH = os.path.join(OUT_DIR, "manifest.json")


def render_soul_slash_frame(idx: int, total: int, w: int = 128, h: int = 128) -> Image.Image:
    """Render one vivid pixel-art frame of Ryan's horizontal Crescent Soul-Blade Wave (+X).
    Zero muddy gray pixels — pure saturated white-gold, neon rose-pink, crimson-magenta, deep violet & cyan echo.
    """
    phase = (idx / total) * math.tau
    cy = h * 0.5
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)

    dy = (yy - cy) / 54.0  # -1..1 across full crescent height
    abs_dy = np.clip(np.abs(dy), 0.0, 1.1)
    in_y = np.abs(dy) <= 1.00

    # Sweeping vertical-forward ")" crescent blade arc facing +X
    lead_x = 100.0 - 54.0 * (abs_dy ** 1.72) + 2.0 * np.sin(phase + abs_dy * 3.5)
    thickness = (25.0 * (1.0 - abs_dy ** 1.62) + 2.8) * (0.95 + 0.07 * math.sin(phase * 2.0))
    # Lively spectral soul-flame tongues trailing behind the crescent
    flame_wave = (
        6.5 * np.sin(dy * 11.0 - phase * 2.0) * (1.0 - abs_dy * 0.65)
        + 4.5 * np.cos(dy * 19.0 + phase * 3.0) * (1.0 - abs_dy * 0.50)
        + 4.5 * np.sin(abs_dy * 7.5 - phase)
    )
    span = np.maximum(2.0, thickness + np.maximum(0.0, flame_wave) * (0.8 + 0.45 * (1.0 - abs_dy)))

    dist_back = lead_x - xx
    u = dist_back / span  # 0 = leading razor edge, 1 = trailing flame edge

    main_mask = in_y & (dist_back >= 0.0) & (dist_back <= span)

    # Secondary thin cyber-violet/cyan trailing echo arc
    echo_lead = lead_x - (24.0 + 4.0 * math.sin(phase)) - 6.0 * abs_dy
    echo_dx = echo_lead - xx
    echo_span = 9.5 * (1.0 - abs_dy ** 1.55) + 1.5
    echo_mask = in_y & (np.abs(dy) <= 0.84) & (echo_dx >= 0.0) & (echo_dx <= echo_span)

    # Soft saturated magenta energy wake (NO gray/black!)
    wake_dx = (lead_x - 8.0) - xx
    wake_len = (54.0 * (1.0 - abs_dy ** 1.38)) + 5.0 * np.sin(dy * 13.0 - phase * 3.0)
    wake_mask = in_y & (np.abs(dy) <= 0.90) & (wake_dx >= 0.0) & (wake_dx <= wake_len)
    wake_u = np.clip(wake_dx / np.maximum(1.0, wake_len), 0.0, 1.0)

    r_out = np.zeros((h, w), dtype=np.float32)
    g_out = np.zeros((h, w), dtype=np.float32)
    b_out = np.zeros((h, w), dtype=np.float32)
    a_out = np.zeros((h, w), dtype=np.float32)

    # Layer 1: Pure saturated magenta-violet wake (blends cleanly in normal or additive mode)
    wake_a = np.where(wake_mask, ((1.0 - wake_u) ** 1.6) * 0.50, 0.0)
    r_out = np.where(wake_a > 0.02, 210.0, r_out)
    g_out = np.where(wake_a > 0.02, 32.0, g_out)
    b_out = np.where(wake_a > 0.02, 168.0, b_out)
    a_out = np.maximum(a_out, wake_a * 255.0)

    # Layer 2: Crisp cyan-violet echo slash arc
    echo_u = np.clip(echo_dx / np.maximum(1.0, echo_span), 0.0, 1.0)
    er = np.where(echo_u < 0.35, 195.0, 118.0)
    eg = np.where(echo_u < 0.35, 250.0, 205.0)
    eb = 255.0
    ea = np.where(echo_mask, np.where(echo_u < 0.65, 230.0, 130.0), 0.0)
    r_out = np.where(ea > 0.0, er, r_out)
    g_out = np.where(ea > 0.0, eg, g_out)
    b_out = np.where(ea > 0.0, eb, b_out)
    a_out = np.maximum(a_out, ea)

    # Layer 3: Main Soul Slash Crescent (5 crisp stepped neon bands — zero gray!)
    band = np.clip(u, 0.0, 1.0)
    mr = np.where(band < 0.16, 255.0,
         np.where(band < 0.36, 255.0,
         np.where(band < 0.60, 255.0,
         np.where(band < 0.82, 202.0, 128.0))))
    mg = np.where(band < 0.16, 252.0,
         np.where(band < 0.36, 178.0,
         np.where(band < 0.60, 48.0,
         np.where(band < 0.82, 22.0, 18.0))))
    mb = np.where(band < 0.16, 244.0,
         np.where(band < 0.36, 226.0,
         np.where(band < 0.60, 148.0,
         np.where(band < 0.82, 165.0, 168.0))))
    ma = np.where(main_mask, np.where(band < 0.78, 255.0, 210.0), 0.0)

    # Razor horn tips glow bright white-pink
    horn = main_mask & (abs_dy > 0.78) & (band < 0.55)
    mr = np.where(horn, 255.0, mr)
    mg = np.where(horn, 232.0, mg)
    mb = np.where(horn, 250.0, mb)

    r_out = np.where(ma > 0.0, mr, r_out)
    g_out = np.where(ma > 0.0, mg, g_out)
    b_out = np.where(ma > 0.0, mb, b_out)
    a_out = np.maximum(a_out, ma)

    rgba = np.dstack([r_out, g_out, b_out, a_out]).clip(0, 255).astype(np.uint8)
    img = Image.fromarray(rgba, "RGBA")
    draw = ImageDraw.Draw(img)

    # Layer 4: Animated trailing pixel soul sparks (cyan, hot pink, incandescent white)
    for s_i in range(14):
        prog = ((s_i * 0.17 + idx / total) % 1.0)
        dy_s = math.sin(s_i * 2.31 + 17.0) * 0.80
        base_x = 96.0 - 50.0 * (abs(dy_s) ** 1.72)
        sx = int(round(base_x - 14.0 - prog * 54.0))
        sy = int(round(cy + dy_s * 50.0 + math.sin(prog * 6.0 + s_i) * 3.0))
        if 4 <= sx < w - 4 and 4 <= sy < h - 4:
            al = int(255 * (1.0 - prog) * 0.92)
            col = (140, 244, 255, al) if s_i % 4 == 0 else ((255, 246, 224, al) if s_i % 3 == 0 else (255, 58, 168, al))
            slen = 2 + int((1.0 - prog) * 7)
            draw.rectangle([sx - slen, sy, sx, sy + (1 if prog < 0.45 else 0)], fill=col)

    # Sharp diamond star glint on blade prow
    gl_x = int(round(100.0 + 1.5 * math.sin(phase * 2.0)))
    gl_y = int(round(cy))
    draw.line([(gl_x - 7, gl_y), (gl_x + 7, gl_y)], fill=(255, 255, 255, 255), width=1)
    draw.line([(gl_x, gl_y - 8), (gl_x, gl_y + 8)], fill=(255, 236, 250, 255), width=1)
    return img


def render_flying_blade_frame(idx: int, total: int, w: int = 96, h: int = 48) -> Image.Image:
    """Render one crisp frame of Ryan's homing phantom katana-qi blade (ZERO rocket, ZERO gray fringe!)."""
    phase = (idx / total) * math.tau
    cy = h * 0.5
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)

    dy = (yy - cy) / 18.0
    abs_dy = np.clip(np.abs(dy), 0.0, 1.2)
    lead_x = 80.0 - 30.0 * (abs_dy ** 1.35) + 1.4 * math.sin(phase * 2.0)
    thick = 20.0 * (1.0 - abs_dy ** 1.28) + 2.0 * np.sin(phase + abs_dy * 3.0)
    spine_mask = (np.abs(yy - cy) <= (3.0 * np.clip(1.0 - np.abs(xx - 48.0) / 38.0, 0.0, 1.0))) & (xx >= 14.0) & (xx <= 88.0)
    cres_mask = (np.abs(dy) <= 0.92) & (xx <= lead_x) & (xx >= lead_x - thick)

    u = np.clip((lead_x - xx) / np.maximum(1.0, thick), 0.0, 1.0)
    r_out = np.zeros((h, w), dtype=np.float32)
    g_out = np.zeros((h, w), dtype=np.float32)
    b_out = np.zeros((h, w), dtype=np.float32)
    a_out = np.zeros((h, w), dtype=np.float32)

    # Pure saturated pink-violet wake
    wake_mask = (np.abs(dy) <= 0.55) & (xx <= 72.0) & (xx >= 10.0)
    wake_u = np.clip((72.0 - xx) / 62.0, 0.0, 1.0)
    wa = np.where(wake_mask, ((1.0 - wake_u) ** 1.7) * (1.0 - abs_dy / 0.55) * 140.0, 0.0)
    r_out = np.where(wa > 8.0, 238.0, r_out)
    g_out = np.where(wa > 8.0, 44.0, g_out)
    b_out = np.where(wa > 8.0, 178.0, b_out)
    a_out = np.maximum(a_out, wa)

    # Crescent blade wings
    cr_r = np.where(u < 0.25, 255.0, np.where(u < 0.62, 255.0, 168.0))
    cr_g = np.where(u < 0.25, 246.0, np.where(u < 0.62, 62.0, 28.0))
    cr_b = np.where(u < 0.25, 252.0, np.where(u < 0.62, 172.0, 210.0))
    r_out = np.where(cres_mask, cr_r, r_out)
    g_out = np.where(cres_mask, cr_g, g_out)
    b_out = np.where(cres_mask, cr_b, b_out)
    a_out = np.where(cres_mask, 255.0, a_out)

    # White-rose blade spine
    sp_u = np.clip((88.0 - xx) / 74.0, 0.0, 1.0)
    r_out = np.where(spine_mask, 255.0, r_out)
    g_out = np.where(spine_mask, 244.0 - sp_u * 90.0, g_out)
    b_out = np.where(spine_mask, 255.0, b_out)
    a_out = np.where(spine_mask, 255.0, a_out)

    rgba = np.dstack([r_out, g_out, b_out, a_out]).clip(0, 255).astype(np.uint8)
    img = Image.fromarray(rgba, "RGBA")
    draw = ImageDraw.Draw(img)
    for k in range(5):
        prog = ((k * 0.23 + idx / total) % 1.0)
        sx = int(round(56.0 - prog * 44.0))
        sy = int(round(cy + math.sin(k * 1.9 + phase) * 10.0))
        al = int(235 * (1.0 - prog))
        col = (145, 244, 255, al) if k % 2 == 0 else (255, 68, 178, al)
        draw.rectangle([max(2, sx - 3), sy, sx, sy], fill=col)
    return img


def build_sheet(render_fn, cols: int, rows: int, fw: int, fh: int, out_path: str) -> None:
    total = cols * rows
    sheet = Image.new("RGBA", (cols * fw, rows * fh), (0, 0, 0, 0))
    for i in range(total):
        fr = render_fn(i, total, fw, fh)
        sheet.paste(fr, ((i % cols) * fw, (i // cols) * fh))
    sheet.save(out_path)
    print(f"Saved {out_path} ({sheet.size[0]}x{sheet.size[1]}, {total} frames)")


def main() -> None:
    cols, rows = 3, 8
    build_sheet(render_soul_slash_frame, cols, rows, 128, 128, os.path.join(OUT_DIR, "proj_sword_beam.png"))
    build_sheet(render_flying_blade_frame, cols, rows, 96, 48, os.path.join(OUT_DIR, "fx_flying_blade.png"))

    with open(MANIFEST_PATH, "r", encoding="utf-8") as f:
        manifest = json.load(f)

    manifest["proj_sword_beam"] = {
        "fps": 36,
        "frames": 24,
        "cols": 3,
        "rows": 8,
        "pivot": [86, 64],
        "loop": True,
        "content_scale": 0.92,
        "frame_size": [128, 128],
    }
    manifest["fx_flying_blade"] = {
        "fps": 36,
        "frames": 24,
        "cols": 3,
        "rows": 8,
        "pivot": [72, 24],
        "loop": True,
        "content_scale": 0.68,
        "frame_size": [96, 48],
    }

    with open(MANIFEST_PATH, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2, ensure_ascii=False)
        f.write("\n")
    print("Updated manifest.json cleanly")


if __name__ == "__main__":
    main()
