"""Build hero sprite sheets + SpriteFrames from design/hero_art/<char>/poses.

Cell 512x512, feet y=496, character content scaled so idle height = 384px
(displayed at 0.25 scale in game => ~96px tall, matching old ~93px).
idle 8f = breathing bob/squash; run 8f = two stride poses + bob/lean cycle.
"""
from PIL import Image
import os, json

ROOT = os.path.expanduser('~/workspace/games/Laser-Neon-Impact-game-sprite-integration')
CELL = 512
FEET = 496
# pose -> feet y override (airborne poses)
FEET_Y = {'jump_up': 438, 'jump_fall': 446, 'dash': 484,
          'skill_rise': 468, 'skill_flip': 452}
# x shift (cell px, pre-scale) to compensate muzzle-flash widening the bbox
X_SHIFT = {'shoot_a': 52, 'kneel_b': 52}


def load_pose(char, name, factor):
    im = Image.open(f'{ROOT}/design/hero_art/{char}/poses/{name}.png').convert('RGBA')
    bbox = im.getchannel('A').point(lambda v: 255 if v > 40 else 0).getbbox()
    content = im.crop(bbox)
    nw, nh = round(content.width * factor), round(content.height * factor)
    content = content.resize((nw, nh), Image.LANCZOS)
    return content


def place(content, dy=0, squash=1.0, lean=0.0, feet=FEET, dx=0):
    c = content
    if squash != 1.0:
        c = c.resize((c.width, round(c.height * squash)), Image.LANCZOS)
    canvas = Image.new('RGBA', (CELL, CELL), (0, 0, 0, 0))
    x = (CELL - c.width) // 2 + dx
    y = feet - c.height + dy
    canvas.alpha_composite(c, (x, y))
    if lean:
        canvas = canvas.rotate(lean, resample=Image.BICUBIC, center=(CELL // 2, feet))
    return canvas


def build(char, idle_h, anims):
    factor = 384.0 / idle_h
    poses = {}

    def pose(name):
        if name not in poses:
            poses[name] = load_pose(char, name, factor)
        return poses[name]

    def frame(name, dy=0, squash=1.0, lean=0.0):
        return place(pose(name), dy=dy, squash=squash, lean=lean,
                     feet=FEET_Y.get(name, FEET),
                     dx=round(X_SHIFT.get(name, 0) * factor))

    idle_bob = [0, -4, -8, -10, -8, -4, 0, 2]
    idle_sq = [1.0, 1.005, 1.01, 1.012, 1.01, 1.005, 1.0, 0.995]
    if char == 'hoshino':
        idle_frames = [frame('idle', idle_bob[i], idle_sq[i]) for i in range(4)] + \
                      [frame('idle_b', idle_bob[i], idle_sq[i]) for i in range(4, 8)]
    else:
        idle_frames = [frame('idle', idle_bob[i], idle_sq[i]) for i in range(8)]

    run_seq = [('run_a', 2, 0.98, 0.5), ('run_a', -8, 1.0, -1.0),
               ('run_a', -16, 1.0, -2.0), ('run_a', -8, 1.0, -1.0),
               ('run_b', 2, 0.98, 0.5), ('run_b', -8, 1.0, -1.0),
               ('run_b', -16, 1.0, -2.0), ('run_b', -8, 1.0, -1.0)]
    run_frames = [frame(n, dy, sq, ln) for n, dy, sq, ln in run_seq]

    frames = {'idle': idle_frames, 'run': run_frames}
    for anim, names in anims.items():
        frames[anim] = [frame(n) for n in names]

    order = ['idle', 'run', 'jump', 'dash', 'attack_1', 'attack_2', 'attack_3', 'skill_e']
    flat = []
    index = {}
    for anim in order:
        index[anim] = []
        for f in frames[anim]:
            index[anim].append(len(flat))
            flat.append(f)
    cols = 6
    rows = (len(flat) + cols - 1) // cols
    sheet = Image.new('RGBA', (cols * CELL, rows * CELL), (0, 0, 0, 0))
    for i, f in enumerate(flat):
        sheet.alpha_composite(f, ((i % cols) * CELL, (i // cols) * CELL))
    out_png = f'{ROOT}/assets/sprites/heroes_new/{char}_sheet_{cols * CELL}x{rows * CELL}.png'
    sheet.save(out_png)

    speeds = {'idle': 8.0, 'run': 13.0, 'jump': 8.0, 'dash': 8.0,
              'attack_1': 12.0, 'attack_2': 12.0, 'attack_3': 12.0, 'skill_e': 10.0}
    lines = [f'[gd_resource type="SpriteFrames" load_steps={len(flat) + 2} format=3]', '',
             f'[ext_resource type="Texture2D" path="res://assets/sprites/heroes_new/{os.path.basename(out_png)}" id="1"]', '']
    for i in range(len(flat)):
        lines += [f'[sub_resource type="AtlasTexture" id="AtlasTexture_{i}"]',
                  'atlas = ExtResource("1")',
                  f'region = Rect2({(i % cols) * CELL}, {(i // cols) * CELL}, {CELL}, {CELL})', '']
    lines.append('[resource]')
    lines.append('animations = [')
    anim_blocks = []
    for anim in order:
        fr = '}, {\n'.join(
            '"duration": 1.0,\n"texture": SubResource("AtlasTexture_%d")' % i
            for i in index[anim])
        anim_blocks.append('{\n"frames": [{\n%s\n}],\n"loop": %s,\n"name": &"%s",\n"speed": %s\n}'
                           % (fr, 'true' if anim in ('idle', 'run') else 'false',
                              anim, speeds[anim]))
    lines.append(', '.join(anim_blocks) + ']')
    out_tres = f'{ROOT}/assets/sprites/heroes_new/{char}_frames.tres'
    open(out_tres, 'w').write('\n'.join(lines) + '\n')
    print(char, 'frames', len(flat), 'sheet', sheet.size,
          {a: len(frames[a]) for a in order})
    return index


build('ryan', 399, {
    'jump': ['jump_up', 'jump_fall'], 'dash': ['dash'],
    'attack_1': ['a1_w', 'a1_s', 'a1_f'], 'attack_2': ['a2_w', 'a2_s'],
    'attack_3': ['a3_w', 'a3_s', 'a3_f'], 'skill_e': ['skill_w', 'skill_rise']})
build('hoshino', 420, {
    'jump': ['jump_up', 'jump_fall'], 'dash': ['dash'],
    'attack_1': ['shoot_a', 'shoot_b', 'shoot_c'],
    'attack_2': ['kneel_a', 'kneel_b'],
    'attack_3': ['kneel_a', 'kneel_b', 'kneel_c'],
    'skill_e': ['skill_w', 'skill_flip', 'skill_land']})

# Hoshino muzzle offsets (local px, facing right), measured from new poses:
# idle muzzle (432,213)/512 canvas -> display (40,-65); run (44,-63) etc.
muzzle = {"clips": {
    "idle": [[40, -65]] * 8,
    "run": [[44, -62], [44, -64], [44, -66], [44, -64],
            [44, -62], [44, -64], [44, -66], [44, -64]],
    "jump": [[40, -79], [40, -72]],
    "dash": [[44, -56]],
    "attack_1": [[40, -65], [41, -65], [40, -65]],
    "attack_2": [[40, -50], [41, -50]],
    "attack_3": [[40, -50], [41, -50], [40, -50]],
    "skill_e": [[40, -65], [36, -58], [38, -46]],
}}
json.dump(muzzle, open(f'{ROOT}/assets/sprites/heroes_new/hoshino_muzzle_offsets.json', 'w'),
          indent=1)
print('muzzle json written')
