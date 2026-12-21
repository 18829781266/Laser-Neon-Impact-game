# 双主角新外观（2026-12-20）

雷恩（红发/红围巾/粉刃大剑）与星野（粉色高马尾/护目镜/脉冲步枪）全新像素精灵，
银白亮甲 + 各自标志色发光件，与新 Boss/小怪统一风格。

- 游戏内图集：`assets/sprites/heroes_new/`（512 画布、脚底 y=496、0.25 缩放约 96px 高）
- 动画名/帧数与旧 forge 一致：idle 8、run 8、jump 2、dash 1、attack_1 3、attack_2 2、attack_3 3、skill_e 雷恩 2/星野 3
- idle 8 帧为呼吸浮动派生，run 8 帧为双步态关键帧 + 浮动/倾斜派生
- 开关：`scripts/combat/player_controller.gd` 中 `USE_NEW_HERO_SPRITES := true`，改 false 切回旧 forge（立绘/头像/cutin 为原路径覆盖，不随开关联动）
- 星野枪口偏移：`assets/sprites/heroes_new/hoshino_muzzle_offsets.json`（按新姿势实测，idle 枪口约 (40,-65)）
- 主菜单立绘 `assets/sprites/{ryan,hoshino}/*_full.png`、头像与大招 cutin `assets/ui/` 已同步新设计
- 源资产：`ryan/`、`hoshino/`（16 姿势源图、立绘、cutin、生成原图、处理脚本），`tools/make_hero_sheets.py` 拼图集
- 验证：`tests/hero_sprite_verify.tscn`（动画帧数/新资源/枪口断言 + 阵容截图）
