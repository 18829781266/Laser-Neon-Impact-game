"""E02 heavy shield / E03 cyber ninja: triptych raw -> 3-frame 512x512 sprites.
Pipeline adapted from design/boss_art/tools/make_attack.py chroma().
"""
from PIL import Image, ImageFilter, ImageEnhance, ImageDraw
import numpy as np, os

BASE = os.path.expanduser(
    '~/workspace/games/Laser-Neon-Impact-game-sprite-integration/design/enemy_art')
RAW = os.path.join(BASE, 'raw')
OUT = os.path.join(BASE, 'sprites')
os.makedirs(OUT, exist_ok=True)

ENEMIES = [
    ('E02_heavy_shield_raw.webp', 'E02_heavy_shield'),
    ('E03_cyber_ninja_raw.webp', 'E03_cyber_ninja'),
]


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
        a[:, :, 1] = np.minimum(g, np.maximum(r, b) + 25)  # despill
    out = np.dstack([np.clip(a, 0, 255), alpha * 255]).astype(np.uint8)
    return Image.fromarray(out, 'RGBA')


def split_three(cut):
    """Split at midpoints of the two largest empty-column gaps between poses."""
    alpha = np.asarray(cut.getchannel('A'))
    col = (alpha > 40).sum(axis=0)
    groups, s = [], None
    for x, v in enumerate(col):
        if v > 0 and s is None:
            s = x
        if v == 0 and s is not None:
            groups.append((s, x - 1)); s = None
    if s is not None:
        groups.append((s, len(col) - 1))
    assert len(groups) == 3, f'expected 3 pose groups, got {groups}'
    cuts = [(groups[i][1] + groups[i + 1][0]) // 2 for i in range(2)]
    w, h = cut.size
    return [cut.crop((0, 0, cuts[0], h)),
            cut.crop((cuts[0], 0, cuts[1], h)),
            cut.crop((cuts[1], 0, w, h))]


def pixelate(cut):
    """Crop to content, brighten, pixelate to ~160 grid, quantize, outline, x3."""
    bbox = cut.getchannel('A').point(lambda v: 255 if v > 40 else 0).getbbox()
    cut = cut.crop(bbox)
    _a = cut.getchannel('A')
    rgb = cut.convert('RGB')
    rgb = ImageEnhance.Color(rgb).enhance(1.25)
    rgb = ImageEnhance.Brightness(rgb).enhance(1.12)
    rgb = ImageEnhance.Contrast(rgb).enhance(1.05)
    cut = rgb.convert('RGBA'); cut.putalpha(_a)
    scale = 160 / max(cut.size)
    gw, gh = max(1, round(cut.width * scale)), max(1, round(cut.height * scale))
    small = cut.resize((gw, gh), Image.BOX)
    arr = np.asarray(small).copy()
    arr[:, :, 3] = np.where(arr[:, :, 3] > 105, 255, 0)
    arr[arr[:, :, 3] == 0, :3] = (12, 9, 20)  # keep palette clean
    rgb = (Image.fromarray(arr, 'RGBA').convert('RGB')
           .quantize(colors=64, method=Image.MEDIANCUT).convert('RGB'))
    small = rgb.convert('RGBA')
    small.putalpha(Image.fromarray(arr[:, :, 3]))
    dil = small.getchannel('A').filter(ImageFilter.MaxFilter(3))
    outline = Image.new('RGBA', small.size, (12, 9, 20, 255))
    outline.putalpha(dil)
    outline.alpha_composite(small)
    return outline.resize((gw * 3, gh * 3), Image.NEAREST)


def place(big, target_h):
    s = target_h / big.height
    if big.width * s > 492:
        s = 492 / big.width
    nw, nh = max(1, round(big.width * s)), max(1, round(big.height * s))
    big = big.resize((nw, nh), Image.NEAREST)
    canvas = Image.new('RGBA', (512, 512), (0, 0, 0, 0))
    canvas.alpha_composite(big, ((512 - nw) // 2, 496 - nh))  # feet at y=496
    return canvas


results = {}
for raw_name, prefix in ENEMIES:
    im = Image.open(os.path.join(RAW, raw_name)).convert('RGB')
    frames = [pixelate(p) for p in split_three(chroma(im))]
    # target height from frame a, fitted within 492 wide x 480 tall
    a = frames[0]
    target_h = min(480, round(a.height * min(1.0, 492 / a.width)))
    for frame, suffix in zip(frames, 'abc'):
        sp = place(frame, target_h)
        name = f'{prefix}_{suffix}.png'
        sp.save(os.path.join(OUT, name))
        bb = sp.getchannel('A').getbbox()
        results[name] = sp
        print(name, 'content', bb[2] - bb[0], 'x', bb[3] - bb[1], 'bbox', bb)

# preview: dark bg, top row E02 a/b/c, bottom row E03 a/b/c
prev = Image.new('RGB', (1536, 1024), (14, 16, 34))
order = [f'E02_heavy_shield_{s}.png' for s in 'abc'] + \
        [f'E03_cyber_ninja_{s}.png' for s in 'abc']
for i, name in enumerate(order):
    sp = results[name]
    prev.paste(sp, ((i % 3) * 512, (i // 3) * 512), sp)
d = ImageDraw.Draw(prev)
for i, name in enumerate(order):
    d.text(((i % 3) * 512 + 14, (i // 3) * 512 + 10), name,
           fill=(180, 220, 255))
prev.save(os.path.join(OUT, 'preview_E02_E03.jpg'), quality=92)
print('preview saved')
