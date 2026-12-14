# 从开局到第一回合

**TL;DR**　[打开网页版](https://kaixinbaba.github.io/tidefront-vanguard/) 后点「开始试玩」，或从[下载页](https://github.com/kaixinbaba/tidefront-vanguard/releases/latest)选设备对应的安装包。进入标题画面，连续按两次 **Enter** 或手柄 **A**，就能打一局单人对战。第一次可用「见习」难度。

## 先学会移动和结束回合

1. 进入「出击准备」。用上下选地图、模式、难度和双方指挥官，左右改变值。默认是白帆海峡、单人对战 AI、标准难度。选择出击。已有单局进度时请留意替换提示。
2. 在战场点选一支己方部队，或用方向键移动光标后按 Enter。选择高亮格，再选「待命」「占领」或「攻击」。可用指令由地形、兵种和目标决定。
3. **Tab** 找下一支可动单位，**F** 看威胁范围。选中己方空闲生产设施可以查看可生产的兵种和实付价格。**R** 查看指挥官能力，达到能量要求才能发动。
4. 按 **E** 再确认，等 AI 行动。进到第 2 天后，按 **P** 暂停。下次从主菜单选「继续战局」。

![战场、目标与回合操作](images/strait.png)

想先熟悉系统又保留旧局，可以在「部队图鉴」按 Enter 试演，或从战役室按 **H** 打开航线图，再按 **F** 练习所选章节。练习与工坊试玩不会替换正式存档。

## 键盘、手柄和触屏

| 用途 | 键盘 | 手柄 |
| --- | --- | --- |
| 移动、选菜单 | 方向键、WASD | 十字键、左摇杆 |
| 确定、返回 | Enter / J、Esc / K | A、B |
| 上一个、下一个 | Q、Tab | 左、右肩键 |
| 主菜单进战役、战场看威胁 | F | X |
| 主菜单进图鉴、战场用技能 | R | Y |
| 暂停、手册 | P、H | Start、View / Back |
| 结束回合、快进 | E、Z | 右、左扳机 |
| 音乐室、逐项核对 | V、C | 按下右、左摇杆 |
| 主菜单查看制作与许可 | L | 左扳机 |

按 **M** 切换声音状态。网页版全屏请使用底部按钮。浏览器可能拦截快捷键，先点一下游戏画面再操作。触屏使用横屏，点击菜单、地格和界面按钮。Android 系统返回键可逐层返回。键鼠更适合长对白和工坊导入导出。

![图鉴人物与能力](images/full.png)

想看军团差异，主菜单按 **R**，在兵种页按 **Z** 切换外观、**P** 看基础价和试购、**E** 更换演练对手、**Enter** 播放交锋。按 **Tab** 到人物页，**P** 看立绘，**E** 或 **Z** 试演可用技能。

## 安装与故障排查

- **Mac**　解压后打开 `Tidefront.app`。通用包包含 arm64 和 x86_64。此版为本地签名，未通过 Apple 公证。如果系统拦截，请先核对下载来源与 SHA-256。也可以直接用网页版或从 Godot 运行源码。
- **Windows**　Intel 或 AMD 处理器一般选 x86_64。ARM 设备取 ARM64 版。请先全部解压，不能只从压缩包中拖出 EXE。应用未附带商业签名，遇到信任提示时请核对发行页，不必关闭系统防护。
- **Linux**　运行 `uname -m` 看架构。x86_64 对应同名包，aarch64 选 ARM64。解压后在目录中执行 `./Tidefront.x86_64` 或 `./Tidefront.arm64`。若经复制丢失执行位，用 `chmod +x` 加回对应文件的执行权限。
- **Android**　使用[发布页](https://github.com/kaixinbaba/tidefront-vanguard/releases/latest)带版本号的 APK。安装前检查签名和文件校验值。遇到安装来源受限或相同包名的签名不兼容时，优先使用网页试玩。卸载可能清除本地成绩和地图。
- **Web**　需要 WebGL 2 和 WebAssembly。首载约 120 MB，建议用 Wi-Fi。没有声音时点一下游戏，再按 M。页面加载失败时检查网络或换桌面版。下载的 Web 压缩包需通过 HTTP 打开，双击 HTML 会受浏览器本地文件限制。
- **iPhone 和 iPad**　可尝试 Safari 横屏试玩。未提供 IPA，移动浏览器的内存、音频和存储能力会影响体验。

在 Web 压缩包的 `index.html` 所在目录执行以下命令，然后打开 [http://127.0.0.1:8000/](http://127.0.0.1:8000/)。关闭服务按 Ctrl+C。

```bash
python3 -m http.server 8000 --bind 127.0.0.1
```

## 存档和升级

| 平台 | 已发布游戏的存档位置 |
| --- | --- |
| macOS | `~/Library/Application Support/TidefrontRoster/` |
| Windows | `%APPDATA%\TidefrontRoster\` |
| Linux | `$XDG_DATA_HOME/TidefrontRoster/`，默认 `~/.local/share/TidefrontRoster/` |
| Android | 应用私有数据，卸载前先备份能导出的内容 |
| Web | 当前浏览器的站点存储。隐私模式、清除站点数据或更换网址可能使进度不可用 |

桌面版先完全退出游戏，再复制整个存档目录。普通单局保存在 `last_match.json` 及其内容快照和备份文件中，战役独立使用 `campaign_1.json` 至 `campaign_3.json` 及配套文件。`workshop.json` 是当前工坊内容，`settings.json` 保存设置，`radio/` 保存个人导入的音频副本。请把同一局的文件一起备份。

桌面导出版沿用旧版的 `TidefrontRoster` 目录。编辑器按 F5 使用 `TidefrontVanguardEditor` 目录。正式战局会沿用开局时的内容快照，更新后的规则或工坊修改在新开局中生效。进度没有云端同步。

[工坊使用方法](WORKSHOP.md) · [核对下载文件](RELEASE.md) · [返回首页](../README.md)
