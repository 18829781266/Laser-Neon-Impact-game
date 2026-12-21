# Boss 三帧动画图集（Godot 4）

每个 Boss 一张横向三帧图集：`idle 待机 | attack 攻击 | break 破防`，三帧同画布、脚底对齐（512 版脚底在每帧 y=496），换帧不跳位。

## 文件
- `*_sheet_1536x512.png`：512 帧版（每帧 512×512）
- `*_sheet_ingame_*.png`：游戏内尺寸版（整画布按碰撞框比例缩放，帧为正方形）
- `*_frames.tres`：Godot `SpriteFrames` 资源，含 `idle`（循环）/ `attack` / `break` / `preview`（三帧轮播）四个动画，指向游戏内尺寸图集
- `00_全部Boss三帧图集_1536x4096.png`：8 Boss 合集（行=Boss，列=待机/攻击/破防）
- `atlas.json`：每帧 region、offset 等元数据

## 接入步骤
1. 把 `*_sheet_ingame_*.png` 和对应 `*_frames.tres` 放进工程 `assets/sprites/boss/`（.tres 里写的是这个路径；放别处就改 .tres 第一行 `path=`，或在编辑器里重新指定纹理）。
2. PNG 导入设置：Filter 设为 **Nearest**（保像素感），Mipmaps 关。
3. 场景里加 `AnimatedSprite2D`，`sprite_frames` 选对应 .tres。
4. 脚底对齐地面：`centered=true` 时 `offset.y` 用 atlas.json 里的 `offset_y_ingame`（512 版为 -240）。

## 代码示例
```gdscript
@onready var spr: AnimatedSprite2D = $AnimatedSprite2D

func _ready() -> void:
    spr.play("idle")

func on_attack() -> void:
    spr.play("attack")

func on_stance_break() -> void:  # 体势条清空 / BREAK
    spr.play("break")

func on_recover() -> void:
    spr.play("idle")
```
朝向：精灵默认朝左（朝玩家）；Boss 向右移动/转身时 `spr.flip_h = true`。

注：每种姿态目前只有 1 帧，`idle` 想做呼吸感可在代码里对 `spr.position.y` 做正弦浮动，或后续补中间帧再往图集里加列。

## 实机验证（2026-12-20）
已用 Godot 4.3.stable 在工程副本中实际导入并加载：8 个 `.tres` 全部通过
（idle/attack/break/preview 动画齐全、可正常播放）。包内新增
`boss_atlas_preview.tscn` 预览场景（放进工程运行即可看 8 个 Boss 三帧轮播）
和 `VALIDATION_Godot实机验证.md` 验证报告。
