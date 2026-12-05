# 三层通关版验证

测试引擎：Godot 4.3 stable，兼容渲染。自动测试使用固定 60 FPS；
地图种子 1–256 的布局检查和运行种子 60201、81103、100039 均通过。
每次自动运行 2372 项断言，无失败。流程包括第一层完成危险房并奖励，
第二层直接下潜，第三层两种预警攻击、子弹命中、通关和重开。
部分实体位置与受击通过测试脚本设置，不等于人工完整战斗或难度标定。
浏览器以 Chromium 试玩，验证了第一层加载、小地图目标显示和 Esc 暂停。
未测 Windows 原生、手机操作或 10–15 分钟的人工通关时长。

角色美术更新：种子 60201 再次通过 2372 项，未见绘制错误。
在 Godot Web 的 Chromium 试玩中，确认第一层的新角色轮廓、移动、切枪和暂停正常。第三层已跑自动流程，未人工验收首领美术。

扩大洞穴：同一批 128 个种子平均可走地格由 522.1 增至 825.1，房间从 9.46 增至 13.95。每个抽样地图都挖了两条有实际绕行收益的连接。验证了 256 个种子的全图连通性和目标布置；三次固定种子完整流程测试各 2888 项全过。Chromium 实际启动了第一层，确认新地图与标记完整呈现在小地图框内。第三层竞技场仍为 475 格可走地面。

第一域「失落矿坑」：Godot 4.3 自动验证 546 项，新模式检查了 128 个种子的取样点、四把武器（含不同组合重跑相同种子）、六类敌人、两种挑战、晶柱真实碰撞、弱点增伤、低血量弹幕、通关和返回菜单。原版三层回归 2888 项。Chromium 浏览器实际操作了菜单换装、进入矿坑、切枪和发射回响；未做 Windows 原生或真人全程通关和难度标定。

三域战役更新：Godot 4.3 的 173 项战役自动检查、546 项第一域回归与 2888 项原型回归全部通过。战役测试覆盖三域六个场景、两种双生击杀顺序、节点拆除或绕过、预告增援、孢子喷口、精英挑战、补给、冷凝碎冰和诱饵。部分战斗以可重复的脚本设置位置与受击，不等同于手动通关或 25～35 分钟难度标定。Chromium 手动验证了唯一战役入口、八把武器菜单和选装后进场。

救援与天赋扩展：Godot 4.3 战役回归 195 项、第一域回归 546 项、早期原型回归 2888 项全部通过。独立地图检查覆盖 128 种子；分别通过导航实际路径、接应、受击与扶起；四种新增怪物通过独立动作与预警行为检查。整合管线测出远处未警戒怪物被真实弹道命中并唤醒附近同伴，以及三个阶段的装备限制、撤离选择和天赋跨域保留。浏览器实测 T 面板与装备锁定，第二域全流程用引擎自动测试验证，不等于人工从头通关。

队友支援修订：战役自动测试 205 项全部通过，包括 E 接应、F 直接开火且实际弹丸扣血、自动射击、G 轻伤治疗扣一次、满血不消耗、自动治疗、冷却与撤离后禁用。另用 Chromium 的局部测试场景确认支援面板、冷却反馈和战斗中的实际血量变化，测试场景不进入发行包。

矿脉崩塌：Godot 4.3 通过矿坑 553 项、主战役 205 项、早期原型 2888 项。专项验证了首次阈值触发、锁向不跟踪、实际撞柱取消落石且进入长弱点、两次冲锋后正常落石、不用冲刺普通走位避伤、技能不重复触发。Chromium 在独立测试场中检查了冲锋箭头、落石圈和界面提示；测试场没有打进正式包。

12 层版本：Godot 4.3 战役自动测试 285 项通过，包含完整 24 场景的推进及结算、8×6 武器节点和 24 通用节点、续玩恢复、前序路线与终战关联。首批矿坑回归 553 项、原版机制回归 2888 项。独立任务测试覆盖三个种子的 30 条流程；地图独立验证 329 项，真导航路线 264 条；新增首领独立行为验证 22 项。浏览器实际打开新版、创建战役、刷新并继续到同一张地图，未做真人全流程难度或时长标定。

### Ordinary-enemy visual rework
- Godot 4.3 headless: Bestiary 188, Campaign 296, Practice 264, Boss Sequences 680 checks passed.
- The 18 registered types use separate core and rig textures. Bestiary shows the pooled enemy actor with no hitbox; a display-only pose drives its mock attack.
- The compact lineup contains original color art, grayscale silhouettes and scale references, rebuilt from the same SVG shapes.

### 溢流闸室
Godot 4.3：30 个 F04 地图种子均生成可达且不重叠任务的独立入口。116 项溢流测试覆盖两条路线、真实伤害、失败退出、存档与奖励防重发。战役 299、选层 264、风险房传送 44、契约 32 项回归通过；旧风险房均做 24 种种子回归。未完成真人走位调平。

### 工程师武器联动
工程支援试炼、射线视野、选择限制、实际弹丸触发跳击、减速扩散、共享冷却、不重复触发与存档保护，23 项通过。战役 299、选层 264、原武器三联动 8、溢流 116 项回归通过。

### 战斗提示声与字幕
定向 22 项通过：触发事件、去重、静音副作用、关卡状态、选项存储隔离；战役 299、试炼 264、首领连招 680、溢流 116、工程师 23 项回归通过。五个 PCM 文件校验 22.05kHz、16 位单声道、时长、峰值和尾部静音。未声称真人验听或所有浏览器自动播放行为一致。

### F06 signal room
Run: `godot --headless --path . res://tests/signal_room_test.tscn --fixed-fps 60 -- --skip-preview --seed=60201`. Checks 40 seeded solvable boards and portal safety, a full-route walking budget, real floor picker and interact handlers, linked dial movement, retry and timeout, exploration return, first-time payout, and unchanged campaign save in practice.

### F09 frost core
Run: `godot --headless --path . res://tests/frost_core_test.tscn --fixed-fps 60 -- --skip-preview --seed=60201`. Exercises the warm-only teaching phase and all three placements in both later phases, using two live pooled piercing projectiles per placement. Verifies walkable lines of sight, independent warm circle safety, actual opening damage multiplier, collision shutdown after strike, and cleanup.

### Boss phase practice
Run: `godot --headless --path . res://tests/boss_practice_health_test.tscn --fixed-fps 60 -- --skip-preview` (omit a fixed seed to check seed retention). Exercises all 12 boss picker buttons at 30%, including both twins, F09 middle phase at 65%, same-seed pause restart, exploration ignoring boss setup, default 100% and checkpoint restore.

### F08 arena support pair
Run: `godot --headless --path . res://tests/arena_formation_test.tscn --fixed-fps 60 -- --skip-preview --seed=60201`. Checks live warning and entry cancellation, original pooled roster/cap, actual projectile reduction from the front, flanking, range and wall separation, support death, and boss-only win cleanup.

### F08 convoy overdrive
Run: `godot --headless --path . res://tests/convoy_overdrive_test.tscn --fixed-fps 60 -- --skip-preview --seed=60201`. Opens the real F08 exploration trial, drives the cart's contextual E handler, confirms cancellable startup and real pooled enemies, measures the gameplay displacement and tighter follow radius, checks one charge per leg, and verifies normal mission completion.

### F10 gravity anchor borrow
Run: `godot --headless --path . res://tests/anchor_borrow_test.tscn --fixed-fps 60 -- --skip-preview --seed=60201`. Verifies the real movement and damage handlers, spent aura, no consumption when dash is ready, one charge per stage, and unchanged completion and campaign save.

### Night build regression command
From the project root, run `python tools/run_regression.py --godot /path/to/godot --logs qa-results`. It imports with Godot, executes the shipped headless suites at independent test save paths and reports the exit statuses. This is automated integration testing, not a human start-to-finish playthrough.

### Twelve bespoke boss finales
Run `res://tests/all_finales_test.tscn` at fixed 60 FPS. It enters all twelve actual 30% boss trials, simulates the combo through its third tell, checks nearby safe and dangerous floor and different shapes, and tests the twin-survivor split, new F10 interaction and F11/F12 inherited choices. Verified at seeds 60201, 81103, and 100039. This is not a manual difficulty assessment.

### Mid-floor routes
Run `res://tests/midfloor_routes_test.tscn` at fixed 60 FPS with `--skip-preview`. Exercises real F05–F07 exploration trials, including cargo speed/travel and a pooled reinforcement wave, hold reset and retry without duplication, manual tuning, timed real detector, disabling the detector, clean reward into boss, loud fallback, and campaign-save isolation.

### Tactical pressure update

- F02 and F07: `tests/risk_combat_test.tscn` exercises both real electric hit receivers, safe/bankable blue gate, and no repeat reward. `tests/f07_risk_cashout_test.tscn` isolates the F07 optional reinforcement and reward paths.
- F06: `tests/f06_live_followup_test.tscn` compares the real warning geometry, dodge and interrupt behavior with the two unchanged drills.
- F13: `tests/f13_pressure_world_test.tscn` checks staggered waves and no teleport, and `tests/f13_hybrid_merge_world_test.tscn` checks legal offscreen spawns and cancellation near the player.
- `tools/weapon_lane_probe.tscn` compares damage through the real projectiles for one target, a straight line, and a tight fan. It is not a test of survival, crowd control, or weapon-pair synergies. `tools/pressure_frame_probe.tscn` is an isolated headless performance probe, not a browser FPS benchmark.

### Gravity and endless presentation (second round)

- `tests/f10_live_cross_test.tscn`, Godot 4.3, seeds 60201, 71 and 78101: 217/217 checks. The second live beat locks a lateral lane and applies gravity only at strike. Sampling confirms a walkable escape; late anchor interrupt and F13 variants are unchanged.
- A/B headless profiling of the same F13 loadout and seed 60201, 16 active seconds after advancing the heat clock to 485s, two passes per version: objective-HUD builds 960 → 192 per pass; local measured build CPU time 217–270 ms → 49–111 ms summed over the window. Both builds peak at 54 field enemies and 29 hunters. Whole-loop p95 was variable and this does not measure browser or GPU FPS.

### F13 dense hunt flow
- `tests/f13_packed_hunt_test.tscn` checks every playable cell against reference BFS from up to three origins per seed, stale complete publication across a slice, and legal cardinal steps.
- Godot 4.3 headless A/B uses real F13 maps (44,739 and 45,063 tiles), the same slice limit, alternating old/new order and excluding warm-up. 20 rebuilds per implementation. Median rebuild 71.6 → 18.3 ms; p95 per slice 2.765 → 0.821 ms. These are subsystem results, not browser FPS. Counts, spawn rules and damage unchanged.

### F05 brake shunts

On A and B, green-window success first advances the brake and alerts the usual
pooled patrol, then telegraphs a horizontal/vertical fixed strip for 1.48 s.
The single rail burst costs 15 base HP and one clean-run fault if still inside
its painted strip. Exit and controls remain walkable, and C still settles 1
point after a fault or 2 after a clean run. Red-window backlash is unchanged.
`--script res://tests/f05_shunt_test.gd` checks both layouts, wall clipping,
a 30 px safe side step, absence of warning damage, one physical hit event,
and both payout branches. `res://tests/risk_combat_test.tscn` additionally
checks that the shunt reaches the real player health component and that the
two existing pooled guard waves and non-kill completion are preserved.

### F13 combat-card focus

`tests/endless_outposts_test.tscn` exercises the real AIs and checks that the
distant main guardian remains the map goal without using the combat card.
A regional boss keeps its own title and wind-up instructions; approaching the
main guardian selects its card, and retreating hides distant HP. Optional
victory never opens the exit; the main guardian still does. Readouts consume
existing attack flags; boss movement, damage, and attack timing are unchanged.

The Boss HP menu regression intentionally exercises a real new F01 campaign.
It verifies the chosen multiplier in the checkpoint during the six-second
safe start, then waits for the actual field guard and verifies its HP is
unscaled. It also checks rematch, old save fallback and continued-run arenas.

### F13 movement workload

F13-only change: cached floor decoration is partitioned into 16×16 tile canvas
items so off-screen batches can be culled. Identical clear navigation cells
are merged into runs and connected with conforming polygon edges; F01–F12 and
risk-room navigation are unchanged. `tests/f13_mesh_budget_test.tscn` verifies
exact total navigation area, connected routes to stations and outer regions,
no wall crossings, and chunk cleanup over three seeds (12,519 checks). The
navigation polygon count falls from 34,940–35,362 to 3,854–3,961.

A local Chrome smoke comparison used F13 seed 60201, 53 starting enemies and
a fixed 1363×936 canvas. Movement was more responsive after the change;
absolute frame timing on the cloud machine is not a Windows FPS guarantee.
