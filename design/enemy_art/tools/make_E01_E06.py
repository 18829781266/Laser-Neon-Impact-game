"""E01 suicide drone + E06 aegis relay: triptych raw -> 3-frame 512x512 pixel sprites.
Adapted from design/boss_art/tools/make_attack.py chroma() pipeline.
Differences: split at emptiest columns near thirds (flame/ring may cross thirds),
gentler green-dominance penalty so E06 emerald parts survive, despill only on
semi-transparent edge pixels, content centered on canvas (flying units)."""
from PIL import Image, ImageFilter, ImageEnhance
import numpy as np, os
from scipy import ndimage

BASE = os.path.expanduser('~/workspace/games/Laser-Neon-Impact-game-sprite-integration/design/enemy_art')
RAW = os.path.join(BASE, 'raw'); OUT = os.path.join(BASE, 'sprites')
os.makedirs(OUT, exist_ok=True)

JOBS = [
    ('E01_suicide_drone_raw.webp', 'E01_suicide_drone'),
    ('E06_aegis_relay_raw.webp', 'E06_aegis_relay'),
]

def chroma(im):
    a = np.asarray(im).astype(np.float32)
    key = np.median(np.concatenate([a[:20, :20].reshape(-1, 3), a[:20, -20:].reshape(-1, 3),
                                    a[-20:, :20].reshape(-1, 3), a[-20:, -20:].reshape(-1, 3)]), axis=0)
    dist = np.sqrt(((a - key) ** 2).sum(axis=2))
    alpha = np.clip((dist - 38) / 62, 0, 1)
    r, g, b = a[:, :, 0], a[:, :, 1], a[:, :, 2]
    if key[1] > key[0] + 40 and key[1] > key[2] + 40:
        # green key: only penalize strongly lime-dominant pixels (E06 emerald has
        # high blue channel, dom ~60-90, must survive); bg dom ~190
        dom = g - np.maximum(r, b)
        alpha *= np.clip((150 - dom) / 70, 0, 1)
        # despill: edge pixels, plus grayish-green pixels (motion-blurred rotor
        # over green bg). Emerald/teal subject parts have r<40, untouched.
        edge = (alpha > 0) & (alpha < 0.98)
        gray_green = (g - np.maximum(r, b) > 12) & (r > 40) & (b > 40)
        a[:, :, 1] = np.where(edge | gray_green,
                              np.minimum(g, np.maximum(r, b) + 8), g)
    out = np.dstack([np.clip(a, 0, 255), alpha * 255]).astype(np.uint8)
    return Image.fromarray(out, 'RGBA'), key

def clean(cut, min_area=150):
    """Drop tiny stray alpha components (sparkle dust) at raw resolution."""
    arr = np.asarray(cut).copy()
    mask = arr[:, :, 3] > 40
    lab, n = ndimage.label(mask)
    if n > 1:
        sizes = ndimage.sum(mask, lab, range(1, n + 1))
        drop = np.isin(lab, [i + 1 for i, s in enumerate(sizes) if s < min_area])
        arr[drop, 3] = 0
    return Image.fromarray(arr, 'RGBA')

def bbox_of(cut):
    return cut.getchannel('A').point(lambda v: 255 if v > 40 else 0).getbbox()

def process(cut, grid_scale):
    """bbox crop -> brighten/saturate -> pixelate (shared grid_scale, a-frame
    max dim = 160) -> quantize 64 -> outline -> x3 nearest."""
    cut = cut.crop(bbox_of(cut))
    _a = cut.getchannel('A')
    rgb = cut.convert('RGB')
    rgb = ImageEnhance.Color(rgb).enhance(1.28)
    rgb = ImageEnhance.Brightness(rgb).enhance(1.13)
    rgb = ImageEnhance.Contrast(rgb).enhance(1.06)
    cut = rgb.convert('RGBA'); cut.putalpha(_a)
    gw, gh = max(1, round(cut.width * grid_scale)), max(1, round(cut.height * grid_scale))
    small = cut.resize((gw, gh), Image.BOX)
    arr = np.asarray(small).copy()
    arr[:, :, 3] = np.where(arr[:, :, 3] > 90, 255, 0)
    arr[arr[:, :, 3] == 0, :3] = 0
    rgb = Image.fromarray(arr, 'RGBA').convert('RGB').quantize(
        colors=64, method=Image.MEDIANCUT).convert('RGB')
    small = rgb.convert('RGBA'); small.putalpha(Image.fromarray(arr[:, :, 3]))
    dil = small.getchannel('A').filter(ImageFilter.MaxFilter(3))
    outline = Image.new('RGBA', small.size, (12, 9, 20, 255))
    outline.putalpha(dil); outline.alpha_composite(small)
    return outline.resize((gw * 3, gh * 3), Image.NEAREST)

results = {}
for src, stem in JOBS:
    im = Image.open(os.path.join(RAW, src)).convert('RGB')
    cut_all, key = chroma(im)
    w, h = im.size
    col = (np.asarray(cut_all)[:, :, 3] > 40).sum(axis=0)
    s1 = int(np.argmin(col[int(w * .22):int(w * .45)])) + int(w * .22)
    s2 = int(np.argmin(col[int(w * .55):int(w * .78)])) + int(w * .55)
    print(stem, 'key', key, 'splits', s1, s2, 'col@split', col[s1], col[s2])
    thirds = [clean(cut_all.crop((x0, 0, x1, h))) for x0, x1 in [(0, s1), (s1, s2), (s2, w)]]
    # shared pixelation scale from a frame (max dim -> 160 grid) so body size
    # and pixel size stay identical across frames; b flame / c ring extend wider
    bb = bbox_of(thirds[0])
    grid_scale = 160 / max(bb[2] - bb[0], bb[3] - bb[1])
    frames = [process(t, grid_scale) for t in thirds]
    # one shared final scale: widest frame fits 492, a height <=480, c <=492.
    # Heights then match by construction; c ends up slightly larger naturally.
    s = min(492 / max(f.width for f in frames),
            480 / frames[0].height,
            492 / max(f.height for f in frames))
    print(stem, 'grid_scale', round(grid_scale, 4), 'frame sizes',
          [f.size for f in frames], 'final scale', round(s, 4))
    for i, big in enumerate(frames):
        nw, nh = max(1, round(big.width * s)), max(1, round(big.height * s))
        big = big.resize((nw, nh), Image.NEAREST)
        canvas = Image.new('RGBA', (512, 512), (0, 0, 0, 0))
        canvas.alpha_composite(big, ((512 - nw) // 2, (512 - nh) // 2))  # flying: centered
        name = f"{stem}_{'abc'[i]}.png"
        canvas.save(os.path.join(OUT, name))
        bb = canvas.getchannel('A').getbbox()
        print(name, 'content', bb[2] - bb[0], 'x', bb[3] - bb[1], 'bbox', bb)
        results[name] = canvas

# preview: dark bg, 2 rows x 3 (E01 top, E06 bottom), half scale
prev = Image.new('RGB', (768, 512), (14, 16, 32))
order = ['E01_suicide_drone_a.png', 'E01_suicide_drone_b.png', 'E01_suicide_drone_c.png',
         'E06_aegis_relay_a.png', 'E06_aegis_relay_b.png', 'E06_aegis_relay_c.png']
for i, name in enumerate(order):
    sp = results[name].resize((256, 256), Image.NEAREST)
    prev.paste(sp, ((i % 3) * 256, (i // 3) * 256), sp)
prev.save(os.path.join(OUT, 'preview_E01_E06.jpg'), quality=92)
print('preview saved')
