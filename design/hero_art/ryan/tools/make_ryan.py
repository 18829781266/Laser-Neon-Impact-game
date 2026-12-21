"""Ryan new silver-armor design: pose grids + portrait + cutin -> transparent PNGs.

Pipeline adapted from design/enemy_art/tools/make_E02_E03.py chroma()/pixelate().
Grids are segmented by connected components (poses cross the nominal 512 cell
boundaries), small components (slash arcs, speed streaks, energy particles) are
assigned to the nearest main pose. One uniform scale per grid; grid B scale
aligns a1_f height to idle. Scale is capped so the widest/tallest pose fits the
512 canvas, which puts idle slightly under the ~430px target (a1_s slash arc
is 524px wide in the raw grid).
"""
from PIL import Image, ImageFilter, ImageEnhance, ImageDraw
import numpy as np, os
from scipy import ndimage

BASE = os.path.expanduser(
    '~/workspace/games/Laser-Neon-Impact-game-sprite-integration/design/hero_art/ryan')
RAW = os.path.join(BASE, 'raw')
POSES = os.path.join(BASE, 'poses')
os.makedirs(POSES, exist_ok=True)

NAMES_A = ['idle', 'run_a', 'run_b', 'jump_up', 'jump_fall', 'dash', 'a1_w', 'a1_s']
NAMES_B = ['a1_f', 'a2_w', 'a2_s', 'a3_w', 'a3_s', 'a3_f', 'skill_w', 'skill_rise']


def chroma(im):
    a = np.asarray(im).astype(np.float32)
    key = np.median(np.concatenate([
        a[:20, :20].reshape(-1, 3), a[:20, -20:].reshape(-1, 3),
        a[-20:, :20].reshape(-1, 3), a[-20:, -20:].reshape(-1, 3)]), axis=0)
    dist = np.sqrt(((a - key) ** 2).sum(axis=2))
    alpha = np.clip((dist - 45) / 70, 0, 1)
    r, g, b = a[:, :, 0], a[:, :, 1], a[:, :, 2]
    if key[1] > key[0] + 40 and key[1] > key[2] + 40:  # green key
        dom = g - np.maximum(r, b)
        alpha *= np.clip((70 - dom) / 50, 0, 1)
        # despill hard: palette has no true green/yellow-green, cap g at max(r,b)
        a[:, :, 1] = np.minimum(g, np.maximum(r, b))
        # baked-in yellow fringe where pink glow blended with the green screen
        # (g~r, b very low; skin/gold do not match): shift toward red-orange
        fringe = (g > 120) & (g > 0.78 * r) & (b < 0.5 * g)
        a[fringe, 1] = 0.55 * r[fringe]
    out = np.dstack([np.clip(a, 0, 255), alpha * 255]).astype(np.uint8)
    return Image.fromarray(out, 'RGBA')


def segment_grid(cut, names):
    """Split a 4x2 pose grid into 8 masked crops via connected components."""
    alpha = np.asarray(cut.getchannel('A'))
    lab, n = ndimage.label(alpha > 40)
    objs = ndimage.find_objects(lab)
    comps = []
    for i, sl in enumerate(objs, 1):
        m = lab[sl] == i
        area = int(m.sum())
        ys, xs = np.where(m)
        comps.append(dict(id=i, area=area,
                          bbox=(sl[1].start, sl[0].start, sl[1].stop, sl[0].stop),
                          cx=sl[1].start + xs.mean(), cy=sl[0].start + ys.mean()))
    mains = [c for c in comps if c['area'] > 20000]
    assert len(mains) == 8, f'expected 8 main poses, got {len(mains)}'
    mains.sort(key=lambda c: (0 if c['cy'] < 512 else 1, c['cx']))
    assign = {c['id']: i for i, c in enumerate(mains)}

    def rect_dist(c, bb):
        dx = max(bb[0] - c['cx'], 0, c['cx'] - bb[2])
        dy = max(bb[1] - c['cy'], 0, c['cy'] - bb[3])
        return (dx * dx + dy * dy) ** 0.5

    dropped = 0
    for c in comps:
        if c['id'] in assign:
            continue
        d = [rect_dist(c, m['bbox']) for m in mains]
        if min(d) > 130:  # stray noise far from every pose
            dropped += 1
            continue
        assign[c['id']] = int(np.argmin(d))
    if dropped:
        print(f'  dropped {dropped} stray components')
    arr = np.asarray(cut).copy()
    poses = {}
    for i, name in enumerate(names):
        ids = [cid for cid, pi in assign.items() if pi == i]
        mask = np.isin(lab, ids)
        ys, xs = np.where(mask)
        bb = (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)
        sub = arr[bb[1]:bb[3], bb[0]:bb[2]].copy()
        sub[~mask[bb[1]:bb[3], bb[0]:bb[2]], 3] = 0
        poses[name] = Image.fromarray(sub, 'RGBA')
    return poses


def pixelate_pose(cut, scale):
    """Resize by uniform scale, pixelate on a /3 grid (~160 cells), 64-color
    quantize, dark outline, nearest x3 back up. Returns RGBA sprite content."""
    arr = np.asarray(cut).copy()
    arr[arr[:, :, 3] < 40, :3] = (12, 9, 20)  # no green bleed into edges
    cut = Image.fromarray(arr, 'RGBA')
    fw, fh = max(1, round(cut.width * scale)), max(1, round(cut.height * scale))
    cut = cut.resize((fw, fh), Image.LANCZOS)
    _a = cut.getchannel('A')
    rgb = cut.convert('RGB')
    rgb = ImageEnhance.Color(rgb).enhance(1.15)
    rgb = ImageEnhance.Brightness(rgb).enhance(1.05)
    rgb = ImageEnhance.Contrast(rgb).enhance(1.05)
    cut = rgb.convert('RGBA')
    cut.putalpha(_a)
    gw, gh = max(1, round(fw / 3)), max(1, round(fh / 3))
    small = cut.resize((gw, gh), Image.BOX)
    arr = np.asarray(small).copy()
    arr[:, :, 3] = np.where(arr[:, :, 3] > 105, 255, 0)
    arr[arr[:, :, 3] == 0, :3] = (12, 9, 20)
    rgb = (Image.fromarray(arr, 'RGBA').convert('RGB')
           .quantize(colors=64, method=Image.MEDIANCUT).convert('RGB'))
    small = rgb.convert('RGBA')
    small.putalpha(Image.fromarray(arr[:, :, 3]))
    dil = small.getchannel('A').filter(ImageFilter.MaxFilter(3))
    outline = Image.new('RGBA', small.size, (12, 9, 20, 255))
    outline.putalpha(dil)
    outline.alpha_composite(small)
    return outline.resize((gw * 3, gh * 3), Image.NEAREST)


def place(big):
    canvas = Image.new('RGBA', (512, 512), (0, 0, 0, 0))
    bb = big.getchannel('A').getbbox()
    content = big.crop(bb)
    canvas.alpha_composite(content, ((512 - content.width) // 2, 496 - content.height))
    return canvas


def green_residue(im):
    a = np.asarray(im).astype(int)
    m = a[:, :, 3] > 128
    if not m.any():
        return 0
    dom = a[:, :, 1] - np.maximum(a[:, :, 0], a[:, :, 2])
    return int((m & (dom > 40)).sum())


# ---- segment grids -------------------------------------------------------
grid_a = segment_grid(chroma(Image.open(os.path.join(RAW, 'grid_a_raw.webp')).convert('RGB')), NAMES_A)
grid_b = segment_grid(chroma(Image.open(os.path.join(RAW, 'grid_b_raw.webp')).convert('RGB')), NAMES_B)
# run_b in grid A duplicated run_a's stride; use the regenerated single pose
run_b_cut = chroma(Image.open(os.path.join(RAW, 'run_b_raw.webp')).convert('RGB'))
bb = run_b_cut.getchannel('A').point(lambda v: 255 if v > 40 else 0).getbbox()
grid_a['run_b'] = run_b_cut.crop(bb)

for label, grid in [('A', grid_a), ('B', grid_b)]:
    for name, im in grid.items():
        print(f'raw {label} {name:11s} {im.width}x{im.height}')

# ---- uniform scales ------------------------------------------------------
# grid A poses except replacement run_b (scaled separately to run_a height)
a_sizes = [(im.width, im.height) for n, im in grid_a.items() if n != 'run_b']
scale_a = min(430 / grid_a['idle'].height,
              500 / max(w for w, h in a_sizes),
              484 / max(h for w, h in a_sizes))
idle_final_h = grid_a['idle'].height * scale_a
b_sizes = [(im.width, im.height) for im in grid_b.values()]
scale_b = min(idle_final_h / grid_b['a1_f'].height,
              500 / max(w for w, h in b_sizes),
              484 / max(h for w, h in b_sizes))
scale_run_b = min(grid_a['run_a'].height * scale_a / grid_a['run_b'].height,
                  500 / grid_a['run_b'].width)
print(f'scale_a={scale_a:.4f} idle_final_h={idle_final_h:.1f} '
      f'scale_b={scale_b:.4f} a1f_final_h={grid_b["a1_f"].height * scale_b:.1f} '
      f'scale_run_b={scale_run_b:.4f}')

results = {}
for name in NAMES_A:
    s = scale_run_b if name == 'run_b' else scale_a
    sp = place(pixelate_pose(grid_a[name], s))
    sp.save(os.path.join(POSES, name + '.png'))
    results[name] = sp
for name in NAMES_B:
    sp = place(pixelate_pose(grid_b[name], scale_b))
    sp.save(os.path.join(POSES, name + '.png'))
    results[name] = sp

print('\nfinal poses (512x512):')
for name in NAMES_A + NAMES_B:
    sp = results[name]
    bb = sp.getchannel('A').getbbox()
    print(f'{name:11s} content {bb[2]-bb[0]}x{bb[3]-bb[1]} bbox={bb} '
          f'green_residue_px={green_residue(sp)}')

def clean_alpha(im):
    """Remove faint chroma halo: alpha curve + 1px erosion (illustrations)."""
    a = im.getchannel('A').point(lambda v: max(0, min(255, int((v - 20) * 255 / 215))))
    a = a.filter(ImageFilter.MinFilter(3))
    im.putalpha(a)
    return im


# ---- portrait (no pixelation) -------------------------------------------
port = clean_alpha(chroma(Image.open(os.path.join(RAW, 'portrait_raw.webp')).convert('RGB')))
bb = port.getchannel('A').point(lambda v: 255 if v > 40 else 0).getbbox()
port = port.crop(bb)
s = min(744 / port.width, 1000 / port.height)
port = port.resize((round(port.width * s), round(port.height * s)), Image.LANCZOS)
canvas = Image.new('RGBA', (768, 1024), (0, 0, 0, 0))
canvas.alpha_composite(port, ((768 - port.width) // 2, 1024 - 12 - port.height))
canvas.save(os.path.join(BASE, 'portrait.png'))
print(f'\nportrait.png 768x1024 content {port.width}x{port.height} '
      f'green_residue_px={green_residue(canvas)}')

# ---- cutin (no pixelation, full-bleed width) ----------------------------
cut = clean_alpha(chroma(Image.open(os.path.join(RAW, 'cutin_raw.webp')).convert('RGB')))
bb = cut.getchannel('A').point(lambda v: 255 if v > 40 else 0).getbbox()
cut = cut.crop(bb)
s = 1048 / cut.width
cut = cut.resize((1048, round(cut.height * s)), Image.LANCZOS)
canvas = Image.new('RGBA', (1048, 608), (0, 0, 0, 0))
canvas.alpha_composite(cut, (0, (608 - cut.height) // 2))
canvas.save(os.path.join(BASE, 'cutin.png'))
print(f'cutin.png 1048x608 content {cut.width}x{cut.height} '
      f'green_residue_px={green_residue(canvas)}')

# ---- preview -------------------------------------------------------------
cell = 384
prev = Image.new('RGB', (cell * 4, cell * 4), (14, 16, 34))
d = ImageDraw.Draw(prev)
for i, name in enumerate(NAMES_A + NAMES_B):
    sp = results[name].resize((cell, cell), Image.NEAREST)
    x, y = (i % 4) * cell, (i // 4) * cell
    prev.paste(sp, (x, y), sp)
    d.text((x + 10, y + 8), name, fill=(180, 220, 255))
prev.save(os.path.join(BASE, 'preview_poses.jpg'), quality=92)
print('preview_poses.jpg saved', prev.size)
