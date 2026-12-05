# 深渊回响 / Abyss Echo

一款用 Godot 制作的 2D 俯视动作肉鸽。带着两把能互相配合的武器下潜，救出队友，在撤离前决定要不要进风险房赌一把。

## 下载即玩：Windows 64 位

到 [GitHub Releases](https://github.com/residualdreamhy/abyss-echo/releases) 下载 `AbyssEcho-Windows-x64-v75.zip`，**解压整个压缩包**，双击 `AbyssEcho.exe`。不用安装 Godot。如果压缩包里有同名 `.pck`，请和 EXE 放在一起。不要直接在 ZIP 内运行。

## 玩法

- **战役（第 1–12 层）**：每层有自己的地形、任务、风险房和首领。救援、地形和异常状态会改变打法，不是只换怪物血量。
- **第 13 层·无尽**：以战斗为主。随着时间推进，远处的怪物会沿地图汇聚过来，后期要面对融合怪和不断升级的压力。
- **武器组合与天赋**：开局选两把武器的组合，局内切换利用联动；部分天赋由武器决定。
- **选层试炼**：直接练某一层。可以重用种子复现地图，也可以随机地形；不会覆盖战役存档。

第一次玩建议先开战役；想直接试 Boss 或怪潮，用「选层试炼」。更多入口见[试玩路线](试玩路线.md)。

| 按键 | 动作 |
|---|---|
| WASD | 移动 |
| 鼠标 / 左键 | 瞄准 / 射击 |
| Shift / 空格 | 冲刺 |
| 1 / 2 | 切换武器 |
| E / T / Esc | 交互 / 天赋树 / 暂停 |

## 从源码运行

安装 **Godot 4.3 stable 标准版**。克隆或下载本仓库，在 Godot 项目管理器导入 `project.godot`，等资源导入完成后按 **F5**。项目使用 Compatibility 渲染器，无需插件。

`scenes/`、`scripts/` 是场景与逻辑；`autoload/` 管理跨场景状态与事件；`resources/` 保存武器、天赋等数据；`assets/` 是运行所需素材；`tests/` 和 `tools/` 用于回归测试与资源重建。

[首领设计](BOSS-DESIGN.md) · [竞技场](ARENAS.md) · [开发记录](docs/DEVELOPMENT_HISTORY.md) · [验证记录](VALIDATION.md)

## 许可

原创程序代码允许在个人非商业项目中使用和修改；分享时保留许可和署名。**不得商用**。详见 [LICENSE.md](LICENSE.md)。

原创美术、音效、剧情与标识随本项目提供，不随代码授权。第三方内容保留原许可，见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
