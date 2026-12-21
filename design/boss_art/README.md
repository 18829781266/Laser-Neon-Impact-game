# Boss 美术资产（2026-12-20）

8 个 Boss（S03 ARES-01、S06 TITAN-09、S10 VALKYRIE-07、S15 ARCADIA-X、S18 KAGERO-ZERO、S20 CHRONOS-IV、S23 SURTR-08、S25 OUROBOROS-Ω）的全部美术源资产。游戏实际使用的三帧图集在 `assets/sprites/boss/`，已接入各 Boss 状态机（破防 > 攻击 > 待机切帧，`enemy_base.gd` 中 `USE_BOSS_SPRITES` 可整体开关）。登场卡的游戏内 1280×720 版在 `assets/ui/boss_cards/`，WARNING 横幅后全屏演出（任意键跳过），逻辑在 `scripts/ui/boss_entrance_card.gd`。

- `concept/`：外观概念图
- `cards/`：1600×900 登场立绘卡 + 总览
- `sprites/`：待机/攻击/破防透明像素精灵（512 版与游戏内尺寸版）
- `atlas/`：三帧图集（512 版与游戏内尺寸版）、SpriteFrames `.tres`、`atlas.json`、预览场景与验证报告
- `gifs/`：两帧与三帧动画预览 GIF
- `integration/`：状态机接入说明、验证结果与实机截图
- `tools/`：精灵/GIF 生成脚本

未收录：生成过程的原始双联图、重复打包的 zip。
