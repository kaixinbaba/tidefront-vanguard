# 群岛战棋 · 破晓前线

**TL;DR**　[直接在浏览器玩](https://kaixinbaba.github.io/tidefront-vanguard/)　·　[下载 v1.7.0](https://github.com/kaixinbaba/tidefront-vanguard/releases/tag/v1.7.0)　·　[看 58 秒实机演示](https://github.com/kaixinbaba/tidefront-vanguard/releases/download/v1.7.0/Tidefront-v1.7.0-Gameplay.mp4)

这是用 Godot 4.8 开发的中文单机回合制战棋。进入主菜单，连续按两次 **Enter** 就能在「白帆海峡」挑战 AI。

[![群岛战棋主菜单，点击进入网页试玩](docs/images/title.png)](https://kaixinbaba.github.io/tidefront-vanguard/)

## 先玩一局

- **打对战**　选择「出击准备」，可选单人对战 AI、本地双人、AI 观战。支持键盘、手柄和鼠标。想试地形事件和开局技能，切换到「熔岩双城」。
- **打战役**　主菜单按 **F** 进入「七岛来信」。胜负与选择会改变航线。按 **H** 打开航线图，自选关卡练习。
- **看交锋**　按 **R** 打开图鉴，选兵种，按 **Enter** 试演。**Tab** 切到指挥官页，**P** 看立绘。**V** 打开音乐室。
- **自己做关卡**　在「创作工坊」改地图、兵种、对位伤害、指挥官、技能、剧情和胜负条件。下载[三关样板与表格](https://github.com/kaixinbaba/tidefront-vanguard/releases/download/v1.7.0/Tidefront-v1.7.0-Workshop.zip)，从 `Three-Islands.json` 开始。

| 熔岩双城 · 地形与部署 | 海上交锋 · 逐帧演出 |
| --- | --- |
| ![熔岩双城战场](docs/images/caldera.png) | ![交锋预演](docs/images/whale-hit.png) |
| **七岛来信 · 战役航线** | **创作工坊 · 对位伤害** |
| ![航线图](docs/images/chart.png) | ![编辑伤害表](docs/images/studio-matchups.png) |

## 下载

| 设备 | 选择版本 | 如何打开 |
| --- | --- | --- |
| 浏览器 | [网页试玩](https://kaixinbaba.github.io/tidefront-vanguard/) · [本机运行的 Web 包](https://github.com/kaixinbaba/tidefront-vanguard/releases/download/v1.7.0/Tidefront-v1.7.0-Web.zip) | 点击「开始试玩」，首次约 120 MB。支持 WebGL 2，手机建议横屏 |
| Mac | [Apple 芯片和 Intel 通用版](https://github.com/kaixinbaba/tidefront-vanguard/releases/download/v1.7.0/Tidefront-v1.7.0-macOS-universal.zip) | 解压，打开 `Tidefront.app`。本地签名，未经 Apple 公证 |
| Windows | [常用 x86_64](https://github.com/kaixinbaba/tidefront-vanguard/releases/download/v1.7.0/Tidefront-v1.7.0-Windows-x86_64.zip) · [ARM64](https://github.com/kaixinbaba/tidefront-vanguard/releases/download/v1.7.0/Tidefront-v1.7.0-Windows-arm64.zip) | 全部解压，启动 `Tidefront.exe`。未使用商业代码签名 |
| Linux | [x86_64](https://github.com/kaixinbaba/tidefront-vanguard/releases/download/v1.7.0/Tidefront-v1.7.0-Linux-x86_64.tar.gz) · [ARM64](https://github.com/kaixinbaba/tidefront-vanguard/releases/download/v1.7.0/Tidefront-v1.7.0-Linux-arm64.tar.gz) | 解压后运行 `./Tidefront.x86_64` 或 `./Tidefront.arm64` |
| Android | [已签名 APK](https://github.com/kaixinbaba/tidefront-vanguard/releases/download/v1.7.0/Tidefront-v1.7.0-Android.apk) | 支持 arm64-v8a 和 x86_64，横屏操作。本项目未上架应用商店 |

Windows 和 Linux 需要让同目录的 `Tidefront.pck` 与可执行文件保持在一起。iPhone、iPad 可以尝试网页入口，目前没有提供原生 iOS 包。正式战局会自动存档，工坊试玩、图鉴预演和航线练习不会覆盖正式进度。升级前建议备份。

[图文试玩与存档位置](docs/PLAY.md)　·　[下载校验值](https://github.com/kaixinbaba/tidefront-vanguard/releases/download/v1.7.0/SHA256SUMS.txt)　·　[报告问题](https://github.com/kaixinbaba/tidefront-vanguard/issues/new)

## 内容与开发

本版包含 **8 张地图、19 种兵种、5 套军团外观、19 位指挥官、37 项主动技能**。内置 7 章分支战役，支持三个战役进度槽。音乐室收录 47 首曲目与 64 种音效。

直接下载源码或克隆仓库。用 [Godot 4.8 stable 标准版](https://godotengine.org/download/archive/4.8-stable/) 导入根目录的 [project.godot](project.godot)，等首次资源导入完成后按 **F5**。工程已包含运行资源，不需要另找素材包、商业游戏文件或服务端。

| 我想做什么 | 从这里开始 |
| --- | --- |
| 调价格或制作自己的关卡 | [工坊指南](docs/WORKSHOP.md) · [完整示例](examples) · [基础造价](examples/prices.csv) |
| 阅读战棋逻辑和 AI | [对战规则](core/battle.gd) · [AI 决策](ai/captain.gd) · [战役结构](core/campaign.gd) |
| 导出游戏和运行测试 | [构建说明](docs/BUILD.md) · [发布校验](.github/workflows/verify.yml) |
| 查看各版本变化 | [更新记录](CHANGELOG.md) · [版本与发布流程](docs/RELEASE.md) · [全部版本](https://github.com/kaixinbaba/tidefront-vanguard/releases) |

## 关于版权

本项目受 GBA《Advance Wars 2: Black Hole Rising》启发，是非官方同人作品。美术使用项目提供的重绘素材，配乐为重新编写和渲染的曲目。「七岛来信」为本项目独立战役，规则、角色、技能和对位数据以本工程为准。项目未获任天堂或 Intelligent Systems 背书。

可免费试玩并进行个人本地学习和修改。源码可见，未采用通用开源许可证。商用、转载和拆分素材前请先阅读[版权与来源](COPYRIGHT.md)、[项目许可](LICENSE)及[第三方声明](licenses)。
