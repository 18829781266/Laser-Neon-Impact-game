from PIL import Image, ImageFilter, ImageEnhance
import numpy as np, os

BASE = os.path.expanduser('~/workspace/games/Laser-Neon-Impact-game-sprite-integration/design/enemy_art')
RAW = os.path.join(BASE, 'raw'); OUT = os.path.join(BASE, 'sprites')
os.makedirs(OUT, exist_ok=True)

SETS = [
    ('E07_mag_hound_raw.webp', ['E07_mag_hound_a.png', 'E07_mag_hound_b.png', 'E07_mag_hound_c.png']),
    ('E08_refract_sniper_raw.webp', ['E08_refract_sniper_a.png', 'E08_refract_sniper_b.png', 'E08_refract_sniper_c.png']),
]

def chroma(im):
    """Same approach as design/boss_art/tools/make_attack.py chroma()."""
    a = np.asarray(im).astype(np.float32)
    key = np.median(np.concatenate([a[:20,:20].reshape(-1,3), a[:20,-20:].reshape(-1,3),
                                    a[-20:,:20].reshape(-1,3), a[-20:,-20:].reshape(-1,3)]), axis=0)
    dist = np.sqrt(((a - key) ** 2).sum(axis=2))
    alpha = np.clip((dist - 45) / 70, 0, 1)
    r, g, b = a[:,:,0], a[:,:,1], a[:,:,2]
    if key[1] > key[0] + 40 and key[1] > key[2] + 40:  # green key: kill green spill/fringe
        dom = g - np.maximum(r, b); alpha *= np.clip((70 - dom) / 50, 0, 1)
        a[:,:,1] = np.minimum(g, np.maximum(r, b) + 25)
    out = np.dstack([np.clip(a, 0, 255), alpha * 255]).astype(np.uint8)
    return Image.fromarray(out, 'RGBA')

def process(cut):
    bbox = cut.getchannel('A').point(lambda v: 255 if v > 40 else 0).getbbox()
    cut = cut.crop(bbox)
    alpha = cut.getchannel('A')
    rgb = cut.convert('RGB')
    rgb = ImageEnhance.Brightness(rgb).enhance(1.14)
    rgb = ImageEnhance.Color(rgb).enhance(1.28)
    rgb = ImageEnhance.Contrast(rgb).enhance(1.06)
    cut = rgb.convert('RGBA'); cut.putalpha(alpha)
    # pixelate to ~160 grid on the long side
    scale = 160 / max(cut.size)
    gw, gh = max(1, round(cut.width * scale)), max(1, round(cut.height * scale))
    small = cut.resize((gw, gh), Image.BOX)
    arr = np.asarray(small).copy(); arr[:,:,3] = np.where(arr[:,:,3] > 105, 255, 0)
    rgb = Image.fromarray(arr, 'RGBA').convert('RGB').quantize(colors=64, method=Image.MEDIANCUT).convert('RGB')
    small = rgb.convert('RGBA'); small.putalpha(Image.fromarray(arr[:,:,3]))
    # dark outline
    dil = small.getchannel('A').filter(ImageFilter.MaxFilter(3))
    outline = Image.new('RGBA', small.size, (12, 9, 20, 255)); outline.putalpha(dil)
    outline.alpha_composite(small)
    return outline  # small pixel grid, RGBA

all_sprites = []
for src, names in SETS:
    im = Image.open(os.path.join(RAW, src)).convert('RGB')
    w, h = im.size
    # assign each connected component to a pose by centroid x (thirds);
    # exact-third cropping clips tails/cloaks that cross the boundary
    from scipy import ndimage
    cut_full = chroma(im)
    arr = np.asarray(cut_full).copy()
    labels, n = ndimage.label(arr[:, :, 3] > 40)
    centroids = ndimage.center_of_mass(arr[:, :, 3] > 40, labels, range(1, n + 1))
    grids = []
    for i in range(3):
        keep = [j + 1 for j, c in enumerate(centroids) if i * w / 3 <= c[1] < (i + 1) * w / 3]
        masked = arr.copy()
        masked[~np.isin(labels, keep), 3] = 0
        grids.append(process(Image.fromarray(masked, 'RGBA')))
    print(src, 'components', n)
    # target content height: frame a scaled up x3 nearest (capped by width 492)
    a = grids[0]
    target_h = a.height * 3
    if a.width * 3 > 492:
        target_h = round(target_h * 492 / (a.width * 3))
    for grid, name in zip(grids, names):
        s = target_h / grid.height
        if grid.width * s > 492:
            s = 492 / grid.width
        nw, nh = max(1, round(grid.width * s)), max(1, round(grid.height * s))
        big = grid.resize((nw, nh), Image.NEAREST)
        canvas = Image.new('RGBA', (512, 512), (0, 0, 0, 0))
        canvas.alpha_composite(big, ((512 - nw) // 2, 496 - nh))  # feet/bottom at y=496
        canvas.save(os.path.join(OUT, name))
        bb = canvas.getchannel('A').getbbox()
        print(name, 'grid', grid.width, 'x', grid.height, '| content bbox', bb,
              'size', bb[2] - bb[0], 'x', bb[3] - bb[1])
        all_sprites.append(canvas)

# preview: dark bg, E07 top row, E08 bottom row
prev = Image.new('RGB', (1536, 1024), (14, 16, 34))
for i, sp in enumerate(all_sprites):
    prev.paste(sp, ((i % 3) * 512, (i // 3) * 512), sp)
prev.save(os.path.join(OUT, 'preview_E07_E08.jpg'), quality=92)
print('preview saved')
