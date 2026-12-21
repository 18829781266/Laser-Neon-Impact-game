#!/usr/bin/env python3
"""把 design/enemy_art/sprites/ 的 512 三帧源精灵缩放为游戏内尺寸，
拼三帧图集 + SpriteFrames .tres 到 assets/sprites/enemies_new/。
帧顺序固定 A=移动1 B=移动2 C=攻击；动画名覆盖各敌人脚本全部 play() 调用。
地面单位内容脚底贴帧底（接入 offset=-帧高/2），飞行单位内容居中。
"""
from PIL import Image, ImageDraw
import os, json

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
SRC = os.path.join(ROOT, "design/enemy_art/sprites")
OUT = os.path.join(ROOT, "assets/sprites/enemies_new")
os.makedirs(OUT, exist_ok=True)

# code: (源文件前缀, 输出名, 帧宽, 帧高, 内容目标高, 飞行, {动画名: (帧序, fps, loop)})
ENEMIES = {
    "E01": ("E01_suicide_drone", "e01_suicide_drone", 96, 72, 56, True, {
        "idle": ([0, 1], 6.0, True), "hover": ([0, 1], 6.0, True),
        "arming": ([2, 1], 10.0, True)}),
    "E02": ("E02_heavy_shield", "e02_heavy_shield", 132, 132, 124, False, {
        "idle": ([0], 5.0, True), "walk": ([0, 1], 5.0, True),
        "bash_windup": ([2], 6.0, False), "bash_charge": ([2, 1], 8.0, True)}),
    "E03": ("E03_cyber_ninja", "e03_cyber_ninja", 140, 120, 112, False, {
        "idle": ([0], 6.0, True), "run": ([0, 1], 9.0, True),
        "telegraph": ([2], 8.0, False), "iaido_dash": ([2], 10.0, False)}),
    "E04": ("E04_railgun", "e04_railgun", 148, 112, 104, False, {
        "idle": ([0], 5.0, True), "walk": ([0, 1], 6.0, True),
        "aim_rail": ([2], 7.0, False)}),
    "E05": ("E05_mortar", "e05_mortar", 120, 112, 104, False, {
        "idle": ([0], 5.0, True), "walk": ([0, 1], 6.0, True),
        "fire_mortar": ([2, 1], 7.0, False)}),
    "E06": ("E06_aegis_relay", "e06_aegis_relay", 104, 80, 64, True, {
        "idle": ([0, 1], 6.0, True), "hover": ([0, 1], 6.0, True),
        "relay_hover": ([0, 1, 2, 1], 6.0, True)}),
    "E07": ("E07_mag_hound", "e07_mag_hound", 132, 72, 62, False, {
        "idle": ([0], 6.0, True), "prowl": ([0, 1], 7.0, True),
        "lunge": ([0, 2], 8.0, False)}),
    "E08": ("E08_refract_sniper", "e08_refract_sniper", 148, 122, 114, False, {
        "idle": ([0, 1], 3.0, True), "walk": ([0, 1], 6.0, True),
        "aim": ([2], 7.0, False)}),
}

def load_frame(prefix, idx):
    return Image.open(os.path.join(SRC, f"{prefix}_{'abc'[idx]}.png")).convert("RGBA")

manifest = {}
for code, (prefix, out_name, fw, fh, target_h, airborne, anims) in ENEMIES.items():
    frames = [load_frame(prefix, i) for i in range(3)]
    bboxes = [f.getchannel("A").getbbox() for f in frames]
    assert all(bboxes), (code, bboxes)
    # 以 A 帧内容高定缩放，三帧同倍率避免切换跳变；宽度超帧则整体再缩
    scale = target_h / (bboxes[0][3] - bboxes[0][1])
    max_w = max(b[2] - b[0] for b in bboxes) * scale
    if max_w > fw - 4:
        scale *= (fw - 4) / max_w
    sheet = Image.new("RGBA", (fw * 3, fh), (0, 0, 0, 0))
    sizes = []
    for i, (f, bb) in enumerate(zip(frames, bboxes)):
        content = f.crop(bb)
        nw = max(1, round(content.width * scale))
        nh = max(1, round(content.height * scale))
        small = content.resize((nw, nh), Image.NEAREST)
        x = i * fw + (fw - nw) // 2
        y = (fh - nh) // 2 if airborne else fh - nh
        sheet.alpha_composite(small, (x, y))
        sizes.append([nw, nh])
    sheet_name = f"{out_name}_sheet_{fw * 3}x{fh}.png"
    sheet.save(os.path.join(OUT, sheet_name))

    lines = ['[gd_resource type="SpriteFrames" load_steps=5 format=3]', "",
             f'[ext_resource type="Texture2D" path="res://assets/sprites/enemies_new/{sheet_name}" id="1"]', ""]
    for i in range(3):
        lines += [f'[sub_resource type="AtlasTexture" id="AtlasTexture_{i}"]',
                  'atlas = ExtResource("1")',
                  f"region = Rect2({i * fw}, 0, {fw}, {fh})", ""]
    lines += ["[resource]", "animations = ["]
    anim_blocks = []
    for name, (seq, fps, loop) in anims.items():
        fr = ", ".join(
            '{\n"duration": 1.0,\n"texture": SubResource("AtlasTexture_%d")\n}' % i for i in seq)
        anim_blocks.append(
            '{\n"frames": [%s],\n"loop": %s,\n"name": &"%s",\n"speed": %s\n}'
            % (fr, "true" if loop else "false", name, fps))
    lines.append(", ".join(anim_blocks) + "]")
    tres_name = f"{out_name}_frames.tres"
    with open(os.path.join(OUT, tres_name), "w") as fh_:
        fh_.write("\n".join(lines) + "\n")
    manifest[code] = {"sheet": sheet_name, "tres": tres_name, "frame": [fw, fh],
                      "content_sizes": sizes, "airborne": airborne,
                      "animations": {k: v[0] for k, v in anims.items()}}
    print(code, sheet_name, "content", sizes)

with open(os.path.join(ROOT, "design/enemy_art/enemy_atlas.json"), "w") as fh_:
    json.dump(manifest, fh_, ensure_ascii=False, indent=2)

# 阵容预览（游戏内实际尺寸 2x，深色底，A 帧一排 + C 帧一排）
cell_w, cell_h = 320, 300
prev = Image.new("RGB", (cell_w * 4, cell_h * 2), (13, 16, 32))
draw = ImageDraw.Draw(prev)
for i, (code, (prefix, out_name, fw, fh, target_h, airborne, anims)) in enumerate(ENEMIES.items()):
    sheet = Image.open(os.path.join(OUT, manifest[code]["sheet"]))
    for row, fi in enumerate([0, 2]):
        frame = sheet.crop((fi * fw, 0, (fi + 1) * fw, fh)).resize((fw * 2, fh * 2), Image.NEAREST)
        x = (i % 4) * cell_w + (cell_w - fw * 2) // 2
        y = (i // 4) * cell_h + row * 140 + (140 - fh * 2) // 2 + 8
        prev.paste(frame, (x, y), frame)
    draw.text(((i % 4) * cell_w + 12, (i // 4) * cell_h + 6),
              f"{code} {'move' if i < 4 else ''}", fill=(220, 230, 255))
prev.save(os.path.join(ROOT, "design/enemy_art/00_小怪新精灵阵容预览.jpg"), quality=92)
print("preview saved")
