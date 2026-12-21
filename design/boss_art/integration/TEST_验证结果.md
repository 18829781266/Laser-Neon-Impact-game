# 验证结果（2026-12-20，Godot 4.3.stable.official.77dcf97d8，Linux + Xvfb/OpenGL3）

工作副本：`Laser-Neon-Impact-game-sprite-integration`（原克隆 `6efbbf8` 的本地 clone，原克隆未改动）。

## 1. 导入

```
godot --headless --path . --import
```

成功生成 8 张新图集的 `.import`。首次导入日志有原工程音频 preload 报错
（`boss_warning_user.mp3` 尚未导入），导入完成后不再出现，与本次改动无关。

## 2. 已有 Boss 测试子集

```
xvfb-run godot --path . --resolution 1280x720 --audio-driver Dummy \
  --rendering-driver opengl3 res://tests/visual_runner.tscn -- --bosses
```

结果：`VISUAL_SUITE_RESULT checks=31 failures=0`，退出码 0，无 SCRIPT ERROR。
（注：`--headless` 下该套件会在截图 `frame_post_draw` 处等待，需真实渲染；
首次运行另有 1 项失败为录音写文件目录 `../verification` 不存在，建目录后 31/31 全过。）
套件实机截图见 `ingame_S03_ARES-01.png`、`ingame_S06_TITAN-09.png`（精灵本体 + 部件叠加 + HUD 正常）。

## 3. 新增三帧切帧验证场景

```
xvfb-run godot --path . --resolution 1280x720 --audio-driver Dummy \
  --rendering-driver opengl3 res://tests/boss_sprite_verify.tscn
```

走 `CampaignData.instantiate_boss` 真实实例化路径（含 BossArmor 精修层），
逐 Boss 切 idle → 签名攻击 Phase（经各自 `_ai_tick` 映射）→ 体势破防，断言当前动画：

```
BOSS_SPRITE_VERIFY_RESULT PASS 8/8 idle/attack/break
```

24 项断言全过，无 SCRIPT ERROR。截图：`boss_sprites_1_idle.png` / `2_attack.png` / `3_break.png`。

## 4. Patch 可应用性

在原克隆的 fresh clone 上 `git apply --check` + `git apply boss_sprite_integration.patch` 成功，
共 32 个文件（6 修改 + 26 新增，含二进制图集）。
