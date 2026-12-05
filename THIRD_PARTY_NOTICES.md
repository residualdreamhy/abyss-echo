# 素材来源与许可 / Third-party notices

| 组件 | 来源与许可 | 随项目分发 |
|---|---|---|
| Abyss UI | Noto Sans CJK SC 2.004 的字形子集，内部命名改为 Abyss UI，保留原作者声明，[SIL OFL 1.1](https://github.com/notofonts/noto-cjk/blob/main/Sans/LICENSE) | `assets/AbyssUI.otf` 和 [字体版权及完整许可](assets/FONT-LICENSE.txt)；网页版同目录有 `FONT-LICENSE.txt` |
| Godot Engine 4.3 | [Godot 官方 MIT 许可与第三方声明说明](https://godotengine.org/license/) | 源码项目没有捆绑编辑器或导出模板；Web 导出版捆绑运行时，随包保留 [MIT 文本](third-party/Godot-LICENSE.txt) 和 [第三方组件声明](third-party/Godot-COPYRIGHT.txt) |
| 普通怪图形 | 为本项目绘制的 18 组矢量图，共 36 张分层 SVG | `assets/enemies/`；`tools/build_creature_art.py` 可重建；未导入外部素材 |

## 看过、但未导入的参考

- [OpenGameArt / 2D Spider Animated](https://opengameart.org/content/2d-spider-animated)（CC0）：观察多足角色如何用步态加强识别。
- [OpenGameArt / Animated spaceships](https://opengameart.org/content/animated-spaceships)（CC0）：参考小尺寸下用机翼和炮管区分单位。
- [Kenney / Monster Builder Pack](https://kenney.nl/assets/monster-builder-pack)（CC0）：参考将身体与外侧部件分层。
- [0x72 / DungeonTileset II](https://0x72.itch.io/dungeontileset-ii)（原包美术 CC0）：参考剪影差异，没有引入原包或扩展包。

这些链接只记录研究参考，不表示项目中含有这些素材，也不为整款游戏标注 CC0。

## 准备发布到自己的 GitHub

- 原创程序代码按 [代码非商业使用许可](LICENSE.md) 授权；原创美术、音效和剧情不随代码授权。下列第三方许可不变。
- 新素材逐项记录作者、原始链接、准确的许可文本和自己改了什么。不要仅凭仓库是 MIT 就认定其中图片、字体或音频都适用。
- 上传干净的项目源码：保留本文件及上表版权声明。不要上传 `.godot/`、缓存、存档、令牌或托管配置；是否附网页导出包由所有者决定，若附带应保留运行时版权文件。

本项目的战斗提示音由 `tools/build_cue_audio.py` 的原创参数合成；未下载或分发 Kenney / 其他音效包。生成的 `assets/audio/*.wav` 与脚本一并留在项目源码。

### 十二层风险房：设计参考（未导入资源）

- [Dead Cells 官方更新日志](https://deadcells.com/patchnotes/)：参考可选择的额外风险及相应收益。
- [Hades 官方更新日志](https://www.supergiantgames.com/blog/hades-updates/)：参考不同试炼和条件收益。
- [Dungeon Crawl Stone Soup 官方仓库发布记录](https://github.com/crawl/crawl/releases)：参考从主地图进入短小挑战的结构。
- [Brogue CE 许可证](https://github.com/tmewett/BrogueCE/blob/master/LICENSE.txt) 为 AGPLv3；本项目没有移植其代码或素材。

本轮没有添加参考项目的代码、关卡数据、贴图、字体或音效。风险房规则、地图与标识为本项目独立实现；原有 Godot 和字体声明继续保留。

### 怪物攻击模组调研（未导入）

- [CodingQuests Enemy AI](https://github.com/CodingQuests/godot-enemy-ai)：MIT 源码；主分支工程注明 Godot 4.7+，仅作预警和行为参考。
- [BulletUpHell 开源版](https://github.com/Dark-Peace/BulletUpHell)：MIT；作者发布说明有 Godot 4.3 对应版本，尚未做本项目网页兼容试验。
- [Northleaf 弹幕示例](https://northleafstudio.itch.io/free-space-shooter-sprites/devlog/1766226/bullet-hell-patterns-in-godot-4-rings-spirals-and-aimed-fans-free-project)：作者给示例代码注明 MIT，图像素材另核；本项目未导入。
- [Godot BulletML](https://github.com/teo-benavides/godot-bulletml)：仓库 MIT，示例工程配置为 Godot 4.6；未安装。

战斗音效（assets/audio/battle）为项目原创程序合成 PCM。使用 tools/build_battle_audio.py 可复现，不含外部采样或音乐。
