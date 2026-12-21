# Godot 实机验证报告（2026-12-20）

验证环境：Godot **4.3.stable**（与工程 `project.godot` 的 `config/features=4.3` 一致），
把仓库复制到临时目录后，将 8 张游戏内图集 + 8 个 `.tres` 放入 `assets/sprites/boss/`，
执行 `--headless --import` 后用脚本逐个加载，未改动原仓库。

## 结果：8/8 全部通过 ✅

每个 `.tres` 均成功加载为 `SpriteFrames`，含 `idle / attack / break / preview` 四个动画
（前三者各 1 帧，preview 为三帧轮播），`AnimatedSprite2D.play("preview")` 播放正常：

| Boss | 帧尺寸 | offset.y |
|---|---|---|
| S03 ARES-01 重盾破城者 | 257×257 | -120.6 |
| S06 TITAN-09 霓虹粉碎者 | 314×314 | -147.3 |
| S10 VALKYRIE-07 苍穹裂风使 | 183×183 | -85.6 |
| S15 ARCADIA-X 神圣蜂巢母舰 | 224×224 | -104.8 |
| S18 KAGERO-ZERO 影流剑圣零式 | 293×293 | -137.4 |
| S20 CHRONOS-IV 时空裁决官 | 221×221 | -103.4 |
| S23 SURTR-08 炼狱熔炉巨神 | 265×265 | -124.4 |
| S25 OUROBOROS-Ω 衔尾蛇神明核心 | 220×220 | -103.3 |

另外新增 `boss_atlas_preview.tscn` 预览场景（8 个 Boss 按游戏内尺寸、脚底对齐地面线、
自动轮播三帧），已在同一工程副本中实际运行并截图
（`00_Godot实机预览_攻击帧.png`，1280×720）。浮空型 Boss（S10/S15 等）内容底部高于
地面线是预期效果，进游戏时按悬浮高度再加 y 偏移即可。

## 用法

1. 把 `*_sheet_ingame_*.png` + `*_frames.tres` 放进工程 `assets/sprites/boss/`。
2. 想先看效果：把 `boss_atlas_preview.tscn` 放进工程任意目录，在编辑器里打开运行当前场景。
3. 正式接入：`AnimatedSprite2D` 选对应 `.tres`，`offset.y` 用上表数值，
   按状态 `play("idle" / "attack" / "break")`。

注：验证只覆盖资源加载与播放；Boss 本体目前是代码 `_draw()` 绘制，
把精灵接进各 Boss 的状态机（替换/叠加绘制、攻击与破防时机触发）尚未做。
