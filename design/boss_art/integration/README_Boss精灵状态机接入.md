# Boss 三帧像素精灵接入状态机 — 修改包说明

把 8 个 Boss 的三帧像素精灵（`idle` / `attack` / `break`，游戏内尺寸图集）接入各自状态机：
本体外观由 `AnimatedSprite2D` 承担，原代码 `_draw()` 本体绘制与矢量装甲精修层在精灵启用时跳过；
预警框、危险走廊、光束、血条/体势条（HUD 信号）、可破坏部件的独立绘制与判定、特效全部保留。
未改动任何玩法逻辑、数值与判定。

## 如何应用

在原仓库根目录（提交 `6efbbf8`）执行：

```bash
git apply boss_sprite_integration.patch
# 然后用 Godot 4.3 打开工程或命令行导入一次，生成新 PNG 的 .import 缓存
godot --headless --path . --import
```

patch 已包含新增的图集 PNG、`.tres` 与 `.import` 文件，`git apply` 后可直接运行。

## 如何开关精灵

`scripts/enemies/enemy_base.gd` 顶部常量：

```gdscript
const USE_BOSS_SPRITES := true
```

改成 `false` 即整体恢复原样：7 个 Boss 回到代码 `_draw()` 本体 + 矢量装甲层，
TITAN-09 回到旧 `titan_forge.tres` 机体动画。图集文件缺失/加载失败时也会自动回退到原绘制，不会出现无本体 Boss。

## 接入设计（最小侵入）

- `enemy_base.gd` 新增共享 helper：
  - `setup_boss_sprite(frames_path, offset_y)`：创建 `AnimatedSprite2D`（Nearest 过滤、`z_index=-1`，
    使父节点 `_draw` 的预警/光束与部件子节点画在精灵之上），赋给既有 `sprite_node`
    （受击闪白、破防处理等原有逻辑自动作用于精灵）；
  - `update_boss_sprite(attacking, broken)`：优先级 **破防 > 攻击 > 待机**；
    `stance_broken_timer > 0` 自动切 `break`；精灵原图朝左，`facing > 0` 时 `flip_h`；
  - 基类破防分支 `_hold_paralyzed_sprite(true)` 改为播放 `break` 帧（无精灵的普通敌人行为不变）；
    破防期不再叠加金色 tint（破防姿态本身已表达）；死亡后精灵隐藏。
- 每个 Boss 只声明自己的 `.tres` 路径与 `offset_y`（来自 `godot_atlas/atlas.json` 的
  `offset_y_ingame`，脚底对齐碰撞框原点），并在 `_ai_tick()` 开头一行声明哪些 Phase 算攻击/破防。
- `_draw()` 本体段用 `if not boss_sprite_active():` 包住，预警段原样保留；
  `scripts/art/neon_art_upgrade.gd` 的 `BossArmor` 矢量装甲层在精灵启用时跳过绘制，避免双重身体。
- TITAN-09：旧机体动画换成新三帧精灵；导弹巢/等离子炮部件（含判定、血条、抬臂瞄准）保留；
  破防时精灵不再叠加原 55px 跪姿下沉（`break` 帧本身是跪姿），部件仍随下沉对齐。
- SURTR-08 胸腔熔炉 Shader 视窗在精灵启用时隐藏（精灵已含熔炉核心）；ARES 电容罐 Shader 属部件，保留。

## 状态映射表

| Boss | idle | attack | break |
|---|---|---|---|
| S03 ARES-01 | IDLE、SHIELD_RECHARGE | BULL_WINDUP、BULL_CHARGE、HAMMER_SLAM、SHIELD_BASH、MORTAR_VOLLEY | 体势破防、WALL_STUN（卡墙） |
| S06 TITAN-09 | IDLE_COOL | MISSILE_SALVO、LASER_CHARGE、LASER_SWEEP、HYDRAULIC_STOMP、P2_DOOM_CHARGE | 体势破防（含过载湮灭炮被打断的强制破防） |
| S10 VALKYRIE-07 | IDLE_GROUND、AIR_HOVER | SIG_DIVE_AIM、SIG_DIVING、TWIN_LANCES、RAZOR_SWEEP、FEATHER_STORM、UPDRAFT_SPIN | 体势破防（含弹反坠机） |
| S15 ARCADIA-X | IDLE_FLOAT | SIG_TRINITY_MATRIX、ION_PILLARS、DRONE_PARRY_ORB、SCISSOR_CHARGE、SCISSOR_SWEEP | 体势破防（坠至低空） |
| S18 KAGERO-ZERO | IDLE_STALK、ZANSHIN_PREPOSE、ZANSHIN_GUARD（镜面盾绘制保留） | COUNTER_SLASH、SIG_CLONE_1/2、SIG_FINAL_CRESCENT、PUR_THROAT_GRAB_AIM/LUNGE、IAI_FLOOR_SWEEP、CRESCENT_WAVE | 体势破防、WHIFF_STAGGER |
| S20 CHRONOS-IV | IDLE_ORBIT | SIG_GRAV_WARN/ACTIVE、CLOCK_HOVER_ORB、TIME_DOME_SPEAR、CLOCK_HAND_CHARGE/SWEEP | 体势破防（坠至低空） |
| S23 SURTR-08 | IDLE_MARCH | SIG_BEAT1/2 及拍间 GAP、CLAW_BEAT1/2 及 GAP、MAGMA_WAVE_WINDUP、SLAG_ROLLERS | 体势破防（含热冲击脆化） |
| S25 OUROBOROS-Ω | IDLE_SOVEREIGN | SIG 三拍及拍间 GAP、RING_INNER/OUTER_RED、CHECKER_LIGHTNING、PINCER_GRAB_PUR、MIRROR_BOUNCE_YEL、OUROBOROS_REGEN_GRN | 体势破防、SERPENT_BONK_STUN |

拍间 GAP 保持 `attack` 帧，避免连招中间闪回待机。普通受击硬直（非破防）暂停当前帧，与原行为一致。

## 修改 / 新增文件

修改（6 个脚本）：
- `scripts/enemies/enemy_base.gd` — 共享 helper、开关、破防切帧
- `scripts/enemies/boss_titan_mech.gd` — TITAN 机体动画替换、破防下沉处理、状态映射
- `scripts/enemies/bosses_tier1_to_3.gd` — ARES / VALKYRIE / ARCADIA 接入与本体绘制跳过
- `scripts/enemies/bosses_tier4.gd` — KAGERO / CHRONOS（KAGERO 残影分身仍用原剪影绘制）
- `scripts/enemies/bosses_tier5.gd` — SURTR / OUROBOROS（熔岩浪实体、法阵光环保留）
- `scripts/art/neon_art_upgrade.gd` — BossArmor 矢量层在精灵启用时跳过

新增：
- `assets/sprites/boss/` 下 8 张游戏内三帧图集 PNG + 8 个 SpriteFrames `.tres` + 对应 `.import`
- `tests/boss_sprite_verify.gd` / `.tscn` — 逐 Boss idle/attack/break 切帧断言 + 截图验证场景

## 验证

- `godot --headless --path . --import`：导入成功（首次导入日志中原工程音频 preload 报错为既有现象，
  导入完成后消失，与本次改动无关）。
- 已有测试：`tests/visual_runner.tscn -- --bosses`（结果见 `TEST_验证结果.md`）。
- 新增验证场景：`godot --path . --resolution 1280x720 res://tests/boss_sprite_verify.tscn`，
  走 `CampaignData.instantiate_boss` 真实实例化路径，逐 Boss 断言三帧切换并截图
  （`boss_sprites_1_idle.png` / `2_attack.png` / `3_break.png`）。

## 已知取舍

- 可破坏部件（电容罐、导弹巢/炮臂、六翼、卫队舱、刀鞘、双棱镜、液氮排、双蛇首）的独立绘制与判定全部保留，
  因此部件图形会叠加在精灵对应部位之上，作为弱点高亮；位置与原代码一致，未做美术级对齐微调。
- 精灵只有三帧姿态，攻击前摇/释放共用 `attack` 帧；移动/喘息共用 `idle` 帧，无行走/飞行循环动画。
- KAGERO 残影分身、VALKYRIE 飘带尾迹、ARCADIA 三角矩阵光束与星环、CHRONOS 重力电网、
  SURTR 熔岩浪、OUROBOROS 日轮法阵/相位光环等特效层保留原绘制，与精灵叠加。
- TITAN-09 朝向在原代码中固定朝左（激光/部件均按朝左设计），精灵不翻转，与原行为一致；
  其余 Boss 按 `facing` 翻转，部件位置原本即按 `facing` 镜像。
- P2 阶段 TITAN 仍保留原 modulate 染色提示；其余 Boss 的阶段差异由原特效/预警表达。
