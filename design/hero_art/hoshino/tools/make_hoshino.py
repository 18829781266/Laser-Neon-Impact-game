"""Hoshino new-design hero art: green-screen grids -> 16 pixel poses (512x512),
portrait 768x1024, cutin 1024x666. Pipeline adapted from
design/enemy_art/tools/make_E02_E03.py chroma()/pixelate(), with connected-
component pose extraction (poses drift across fixed cell lines) and a unified
scale per grid (grid A: idle content height ~420px; grid B: shoot_c matched
to idle height)."""
from PIL import Image, ImageFilter, ImageEnhance, ImageDraw, ImageFont
import numpy as np, os, json
from scipy import ndimage

BASE = os.path.expanduser(
    '~/workspace/games/Laser-Neon-Impact-game-sprite-integration/design/hero_art/hoshino')
RAW, POSES = os.path.join(BASE, 'raw'), os.path.join(BASE, 'poses')
os.makedirs(POSES, exist_ok=True)

GRID_A = ['idle', 'run_a', 'run_b', 'jump_up',
          'jump_fall', 'dash', 'shoot_a', 'shoot_b']
GRID_B = ['shoot_c', 'kneel_a', 'kneel_b', 'kneel_c',
          'skill_w', 'skill_flip', 'skill_land', 'idle_b']


def chroma(im):
    """Green-screen key: key colour from green-dominant pixels, despill."""
    a = np.asarray(im).astype(np.float32)
    r, g, b = a[:, :, 0], a[:, :, 1], a[:, :, 2]
    greenish = (g > 140) & (g > r + 70) & (g > b + 70)
    key = np.median(a[greenish], axis=0)
    dist = np.sqrt(((a - key) ** 2).sum(axis=2))
    alpha = np.clip((dist - 45) / 70, 0, 1)
    dom = g - np.maximum(r, b)
    alpha *= np.clip((70 - dom) / 50, 0, 1)
    a[:, :, 1] = np.minimum(g, np.maximum(r, b) + 12)  # despill
    out = np.dstack([np.clip(a, 0, 255), alpha * 255]).astype(np.uint8)
    return Image.fromarray(out, 'RGBA')


def extract_poses(cut, names):
    """8 largest alpha components = pose bodies (sorted row-major);
    smaller components (muzzle flash, energy ball, sparkles) join the
    nearest body. Returns {name: RGBA cropped to content, others masked}."""
    alpha = np.asarray(cut.getchannel('A'))
    lab, n = ndimage.label(alpha > 40, structure=np.ones((3, 3)))
    sizes = ndimage.sum(alpha > 40, lab, range(1, n + 1))
    order = np.argsort(sizes)[::-1]
    mains = [int(order[i]) + 1 for i in range(8)]
    cents = ndimage.center_of_mass(alpha > 40, lab, mains)
    print('main component sizes:', [int(sizes[m - 1]) for m in mains])
    assert min(sizes[m - 1] for m in mains) > 5 * max(
        [sizes[i] for i in range(n) if i + 1 not in mains] + [1]), \
        'a pose body may be merged/split'
    # row-major: top row = 4 smallest centroid-y, each row sorted by x
    idx = sorted(range(8), key=lambda i: cents[i][0])
    rows = [sorted(idx[:4], key=lambda i: cents[i][1]),
            sorted(idx[4:], key=lambda i: cents[i][1])]
    main_of = {}
    for row in rows:
        for i in row:
            main_of[names[len(main_of)]] = mains[i]
    # assign small components to nearest main centroid
    assigned = {name: [m] for name, m in main_of.items()}
    main_cents = {name: cents[mains.index(m)] for name, m in main_of.items()}
    main_bbox = {}
    for name, m in main_of.items():
        ys, xs = np.where(lab == m)
        main_bbox[name] = (xs.min(), ys.min(), xs.max(), ys.max())
    for i in range(n):
        lid = i + 1
        if lid in mains or sizes[i] < 8:
            continue
        cy, cx = ndimage.center_of_mass(alpha > 40, lab, [lid])[0]
        name = min(main_cents,
                   key=lambda k: (main_cents[k][0] - cy) ** 2
                   + (main_cents[k][1] - cx) ** 2)
        # drop stray fragments (e.g. a neighbour's flash specks): keep only
        # sizable effects or bits inside/near the pose's own bbox
        ys, xs = np.where(lab == lid)
        bx0, by0, bx1, by1 = main_bbox[name]
        near = (xs.min() >= bx0 - 25 and xs.max() <= bx1 + 25
                and ys.min() >= by0 - 25 and ys.max() <= by1 + 25)
        if sizes[i] >= 100 or near:
            assigned[name].append(lid)
        else:
            print('dropped stray component size', int(sizes[i]),
                  'near', name)
    arr = np.asarray(cut).copy()
    poses = {}
    for name, lids in assigned.items():
        mask = np.isin(lab, lids)
        keep = ndimage.binary_dilation(mask, iterations=2)
        other = np.isin(lab, [m for m in mains if m not in lids])
        keep &= ~ndimage.binary_dilation(other, iterations=1)
        a = arr.copy()
        a[~keep, 3] = 0
        im = Image.fromarray(a, 'RGBA')
        bbox = im.getchannel('A').point(lambda v: 255 if v > 40 else 0).getbbox()
        poses[name] = im.crop(bbox)
        print(name, 'raw content', poses[name].size)
    return poses


def pixelate(cut, scale):
    """Pixelate at a caller-supplied (grid-unified) scale: enhance,
    BOX-downscale, alpha threshold, 64-colour quantize, dark outline, x3."""
    _a = cut.getchannel('A')
    rgb = cut.convert('RGB')
    rgb = ImageEnhance.Color(rgb).enhance(1.15)
    rgb = ImageEnhance.Brightness(rgb).enhance(1.06)
    rgb = ImageEnhance.Contrast(rgb).enhance(1.05)
    cut = rgb.convert('RGBA'); cut.putalpha(_a)
    gw = max(1, round(cut.width * scale))
    gh = max(1, round(cut.height * scale))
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
    return outline.resize(((gw + 2) * 3, (gh + 2) * 3), Image.NEAREST) \
        if False else _pad_x3(outline)


def _pad_x3(small):
    """Outline already dilated alpha by 1px but canvas may clip it at the
    content edge; pad 1px before x3 so the outline is complete."""
    padded = Image.new('RGBA', (small.width + 2, small.height + 2), (0, 0, 0, 0))
    padded.alpha_composite(small, (1, 1))
    return padded.resize((padded.width * 3, padded.height * 3), Image.NEAREST)


def place(big):
    """Centre on 512x512, content bottom (feet) at y=496."""
    bb = big.getchannel('A').getbbox()
    content = big.crop(bb)
    if content.width > 504 or content.height > 488:
        s = min(504 / content.width, 488 / content.height)
        print('  WARNING shrink to fit:', content.size, 'x', round(s, 3))
        content = content.resize((round(content.width * s),
                                  round(content.height * s)), Image.NEAREST)
    canvas = Image.new('RGBA', (512, 512), (0, 0, 0, 0))
    canvas.alpha_composite(content, ((512 - content.width) // 2,
                                     496 - content.height))
    return canvas


def muzzle(canvas):
    """Rightmost pixel of the largest alpha component (excludes detached
    muzzle flash); y = median y of pixels within 3px of that tip."""
    alpha = np.asarray(canvas.getchannel('A'))
    lab, n = ndimage.label(alpha > 40, structure=np.ones((3, 3)))
    sizes = ndimage.sum(alpha > 40, lab, range(1, n + 1))
    main = int(np.argmax(sizes)) + 1
    ys, xs = np.where(lab == main)
    xmax = xs.max()
    tip_y = int(np.median(ys[xs >= xmax - 3]))
    return int(xmax), tip_y


def premul_resize(im, size):
    a = np.asarray(im).astype(np.float32)
    a[:, :, :3] *= (a[:, :, 3:4] / 255.0)
    r = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), 'RGBA') \
        .resize(size, Image.LANCZOS)
    a = np.asarray(r).astype(np.float32)
    al = np.maximum(a[:, :, 3:4], 1)
    a[:, :, :3] = np.clip(a[:, :, :3] * 255.0 / al, 0, 255)
    return Image.fromarray(a.astype(np.uint8), 'RGBA')


def clean_alpha(cut):
    a = np.asarray(cut).copy()
    a[:, :, 3] = np.clip((a[:, :, 3].astype(np.float32) - 25) * 255 / 205,
                         0, 255).astype(np.uint8)
    return Image.fromarray(a, 'RGBA')


results, report = {}, {}
# --- pose grids: unified scale, idle/shoot_c content height -> ~420px ---
# alpha threshold shrinks content ~2 small px, outline/pad adds 2:
# final height ~= round(h*scale)*3 = 420  =>  scale = 140/h
for raw_name, names, ref in [('grid_a_raw.webp', GRID_A, 'idle'),
                             ('grid_b_raw.webp', GRID_B, 'shoot_c')]:
    cut = chroma(Image.open(os.path.join(RAW, raw_name)).convert('RGB'))
    poses = extract_poses(cut, names)
    scale = 140 / poses[ref].height
    print(raw_name, 'ref', ref, 'h', poses[ref].height, 'scale', round(scale, 4))
    for name in names:
        canvas = place(pixelate(poses[name], scale))
        canvas.save(os.path.join(POSES, name + '.png'))
        bb = canvas.getchannel('A').getbbox()
        results[name] = canvas
        report[name] = {'bbox': bb, 'w': bb[2] - bb[0], 'h': bb[3] - bb[1]}
        print(name, 'content', bb[2] - bb[0], 'x', bb[3] - bb[1], 'bbox', bb)

for name in ['idle', 'run_a']:
    report[name]['muzzle'] = muzzle(results[name])
    print(name, 'muzzle', report[name]['muzzle'])
# shoot_a: flash touches the barrel, so the muzzle is the rightmost
# barrel-coloured (grey-purple, not bright cyan, not outline) pixel
# in the barrel row band
a = np.asarray(results['shoot_a']).astype(int)
band = a[195:245]
barrel = ((band[:, :, 3] > 128) & (band[:, :, :3].max(axis=2) > 40)
          & ~((band[:, :, 1] > band[:, :, 0] + 35)
             & (band[:, :, 2] > band[:, :, 0] + 60))
          & ~((band[:, :, 1] > 200) & (band[:, :, 2] > 200)))
ys, xs = np.where(barrel)
xmax = xs.max()
report['shoot_a']['muzzle'] = (int(xmax),
                               int(np.median(ys[xs >= xmax - 3])) + 195)
print('shoot_a muzzle (barrel tip, flash excluded)',
      report['shoot_a']['muzzle'])

# --- portrait 768x1024 (chroma only, no pixelate) ---
cut = clean_alpha(chroma(Image.open(
    os.path.join(RAW, 'portrait_raw.webp')).convert('RGB')))
bb = cut.getchannel('A').point(lambda v: 255 if v > 40 else 0).getbbox()
fig = cut.crop(bb)
s = min(744 / fig.width, 1000 / fig.height)
fig = premul_resize(fig, (round(fig.width * s), round(fig.height * s)))
portrait = Image.new('RGBA', (768, 1024), (0, 0, 0, 0))
portrait.alpha_composite(fig, ((768 - fig.width) // 2, 1024 - 12 - fig.height))
portrait.save(os.path.join(BASE, 'portrait.png'))
print('portrait', portrait.size, 'content bbox',
      portrait.getchannel('A').getbbox())

# --- cutin ~1024x666 (chroma only) ---
cut = clean_alpha(chroma(Image.open(
    os.path.join(RAW, 'cutin_raw.webp')).convert('RGB')))
cutin = premul_resize(cut, (1024, round(cut.height * 1024 / cut.width)))
top = (cutin.height - 666) // 2
cutin = cutin.crop((0, top, 1024, top + 666))
cutin.save(os.path.join(BASE, 'cutin.png'))
print('cutin', cutin.size, 'content bbox', cutin.getchannel('A').getbbox())

# --- preview: 16 poses, 4x4, dark bg, labels ---
cell = 384
prev = Image.new('RGB', (cell * 4, cell * 4), (14, 16, 34))
try:
    font = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 22)
except OSError:
    font = ImageFont.load_default()
order = GRID_A + GRID_B
for i, name in enumerate(order):
    thumb = results[name].resize((cell, cell), Image.NEAREST)
    x, y = (i % 4) * cell, (i // 4) * cell
    prev.paste(thumb, (x, y), thumb)
    d = ImageDraw.Draw(prev)
    d.text((x + 12, y + 8), name, fill=(180, 220, 255), font=font)
prev.save(os.path.join(BASE, 'preview_poses.jpg'), quality=92)
print('preview saved', prev.size)

# green-fringe check on every output
for name in order:
    a = np.asarray(results[name]).astype(int)
    m = a[:, :, 3] > 128
    green = int((m & (a[:, :, 1] > a[:, :, 0] + 30)
                 & (a[:, :, 1] > a[:, :, 2] + 30)).sum())
    report[name]['green_px'] = green
for label, im in [('portrait', portrait), ('cutin', cutin)]:
    a = np.asarray(im).astype(int)
    m = a[:, :, 3] > 128
    print(label, 'green-dominant px',
          int((m & (a[:, :, 1] > a[:, :, 0] + 30)
               & (a[:, :, 1] > a[:, :, 2] + 30)).sum()))
print(json.dumps(report, indent=1, default=str))
