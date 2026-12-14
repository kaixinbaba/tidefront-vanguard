# 从源码运行与导出

**TL;DR**　普通试玩直接打开[发布页](https://github.com/kaixinbaba/tidefront-vanguard/releases/latest)。开发版解压完整源码后，用 Godot 4.8 stable 标准版导入根目录的 `project.godot`，首次导入完成后按 **F5**。仓库已带本版本运行所需的素材、字体、数据和示例。

## 运行和测试

先安装 [Godot 4.8 stable](https://godotengine.org/download/archive/4.8-stable/) 标准版。脚本使用 Python 3.10 或更新版和标准库。下例按 Bash 编写。把 `GODOT` 设为编辑器可执行文件的完整路径，如果命令已经在 PATH 中，可直接使用 `godot`。Windows 也可从 Godot 项目管理器导入。

```bash
git clone --branch v1.7.0 https://github.com/kaixinbaba/tidefront-vanguard.git
cd tidefront-vanguard
export GODOT=godot
python3 tools/version.py --check
"$GODOT" --headless --import --quit
"$GODOT" --path .
```

Mac 典型路径为 `/Applications/Godot.app/Contents/MacOS/Godot`。编辑器默认使用 `TidefrontVanguardEditor` 存档，导出版在桌面使用 `TidefrontRoster`。运行下面的测试脚本时不要更改其中隔离玩家数据的逻辑。

```bash
"$GODOT" --headless --script tests/public_build.gd -- --qa
bash tools/test_vanguard.sh
```

测试覆盖图鉴和角色、技能、交锋、音乐、路线、AI 实战、存档重启与备份回退、工坊导出和回读。测试脚本会为写存档的测试建立独立 HOME，并输出本次报告目录。需要真实窗口截图及战役界面输入测试时，在有显示器的桌面运行 `TIDE_GALLERY=1 bash tools/test_vanguard.sh`。

在桌面发行包上检查存档目录隔离时，请同时传入 `--packed`。例如从源码目录指定解压后的 Windows 或 Linux 数据文件。脚本只使用测试模式，不会载入玩家数据。

```bash
"$GODOT" --headless --main-pack "$PCK" --script "$PWD/tests/public_build.gd" -- --qa --packed
```

## 修改内容

| 入口 | 职责 |
| --- | --- |
| [主场景](../main.tscn)、[主界面](../presentation/main.gd) | 输入、页面切换、存档入口 |
| [内置内容](../content/archipelago.json) | 兵种、指挥官、技能、规则、地形、地图与战役 |
| [资源索引](../content/vanguard.json)、[外观读取](../core/edition.gd) | 部队外观、角色、音频与阵营映射 |
| [核心逻辑](../core)、[AI](../ai) | 回合结算、合法指令、战役路线、自动决策 |
| [工坊](../workshop)、[样例](../examples) | 编辑器、文件校验、内容包与表格交换 |
| [前端](../presentation)、[网页外壳](../web/shell.html) | 菜单、沙盘、交锋、声音和浏览器启动界面 |

想做新地图或修改数值，可以先在[工坊](WORKSHOP.md)中验证。内容包使用稳定 ID 建立引用。更改内置数据后重新生成样例，在仓库外的新目录核对生成结果，再更新 `examples/` 中同名的 7 张 CSV 和 2 个 JSON。

```bash
"$GODOT" --headless --script tools/export_edition.gd -- --kit "$PWD/../tidefront-kit"
```

## 构建平台包

在 Godot 的「管理导出模板」中安装与 **4.8 stable** 匹配的[官方导出模板](https://github.com/godotengine/godot-builds/releases/tag/4.8-stable)。本版完整模板文件的 SHA-256 为 `b8469c093e25fab3b78c8e3e12474cd962550116ba363eac7bb83adc9c730c78`。导出机制参见 [Godot 导出项目文档](https://docs.godotengine.org/en/stable/tutorials/export/exporting_projects.html)。

```bash
python3 tools/build_release.py --output ../tidefront-desktop Windows-x86_64 Windows-arm64 Linux-x86_64 Linux-arm64
python3 tools/build_release.py --output ../tidefront-extra Web Android Workshop
```

macOS 通用版在装有命令行开发工具的 Mac 上构建。一次性打全套可使用下面的命令。

```bash
python3 tools/build_release.py --output ../tidefront-all macOS Windows-x86_64 Windows-arm64 Linux-x86_64 Linux-arm64 Web Android Workshop
```

输出目录需为新路径。构建脚本会检查版本、导入资源、执行公开版冒烟测试、检查平台文件结构，再将成品和日志分别写入 `artifacts/` 与 `logs/`。Mac 会校验双架构和签名。Web 产物带自定义加载页与封面，采用单线程导出，可用[本地 HTTP 服务](PLAY.md)运行。编辑器手动导出 Web 时还需将 `assets/coast.png` 复制到 `index.html` 旁边，命名为 `cover.png`。

### Android 签名

构建器默认在临时工程中调用 Godot 内置的预编译 Android 模板，输出 `Android/Tidefront-unsigned.apk`。如已按 [Godot Android 导出指引](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html) 配置 Java 与 SDK，可加 `--android-sdk`。仅未签名的构建不会进入发行目录。

本地调试请使用自己的密钥。以下命令在已安装 Android SDK Build-Tools 并已有个人签名库时使用。按命令行提示输入密码，不把凭据写入 Git、脚本或命令参数。详细选项见 [Android apksigner](https://developer.android.com/tools/apksigner)。

```bash
apksigner sign --ks "$KEYSTORE" --out Tidefront-local.apk ../tidefront-extra/Android/Tidefront-unsigned.apk
apksigner verify --verbose --print-certs Tidefront-local.apk
```

发布方私钥不在仓库中。自行编译的签名通常与发布包不同，建议换独立的包名在测试设备上运行。发布签名指纹见[版本说明](RELEASE.md)。
