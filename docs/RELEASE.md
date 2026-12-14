# 版本管理与发布核验

**TL;DR**　[GitHub Releases](https://github.com/kaixinbaba/tidefront-vanguard/releases) 提供可下载的历史版本，`v1.7.0` 为首个公开标签。每次发布固定一份源码快照、平台包、变更记录和校验清单。遇到兼容问题请保留旧版和整份存档备份。

## 玩家核对下载

在[本次发布页](https://github.com/kaixinbaba/tidefront-vanguard/releases/tag/v1.7.0)将安装包和 [SHA256SUMS.txt](https://github.com/kaixinbaba/tidefront-vanguard/releases/download/v1.7.0/SHA256SUMS.txt) 下载到同一目录。选择适合本机的一种命令，将结果与清单中同名文件的 64 位十六进制校验值逐字比较。校验值可以发现文件不一致，下载来源也要确认。

```bash
# macOS
shasum -a 256 Tidefront-v1.7.0-macOS-universal.zip

# Linux
sha256sum Tidefront-v1.7.0-Linux-x86_64.tar.gz
```

```powershell
Get-FileHash .\Tidefront-v1.7.0-Windows-x86_64.zip -Algorithm SHA256
```

- Android 包名为 `io.kaixinbaba.tidefront.vanguard`。v1.7.0 的 `versionCode` 为 `1007000`，发行 APK 使用本项目签名。可使用 [apksigner](https://developer.android.com/tools/apksigner) 的 `verify --verbose --print-certs` 核对签名证书 SHA-256 指纹。
- 证书指纹为 `971194f48040d45b95873c7de71fad3b0c74173dcd4b277a489bddbe57234fd7`。这是签名证书的摘要，安装文件本身的摘要另列在清单中。
- Mac 应用标识为 `io.kaixinbaba.tidefront.roster`。发行包采用本地签名，未经过 Apple 公证。Windows 包未附商业代码签名。遇到系统信任提示，可以优先试网页版或自行编译。

## 维护约定

- [VERSION](../VERSION) 只写 `主版本.次版本.修订号`，Git 标签在前面加 `v`。不兼容的内容结构变更升主版本，兼容性新增功能升次版本，修复升修订号。存档格式和内容的 `schema` 另行管理。
- `release/1.7` 是当前公开版本的维护分支。功能和修复在独立分支提交，通过 Issue 和 PR 记录、审查。通过测试的发布提交打附注标签，已发布标签不移动。下次修复另发修订版。
- 修改版本后执行 `python3 tools/version.py`。该脚本更新 `project.godot` 和 `export_presets.cfg`。Android 编号采用 `主版本 × 1000000 + 次版本 × 1000 + 修订号`，次版本和修订号各占三位。手动导出设置要同步维护脚本。
- 每次同步更新[变更记录](../CHANGELOG.md)、[首页](../README.md)中的下载路径、[构建指南](BUILD.md)和发行说明。涉及新素材、字体或音频时同步更新[来源和许可](../COPYRIGHT.md)与游戏内声明。

## 发布检查

1. 从干净的源码副本执行 `python3 tools/version.py --check`，按[构建说明](BUILD.md)完成内容测试、窗口验证和工坊文件回读。
2. 核对 Mac 通用包、Windows 与 Linux 的两种架构、Web 包与 Android 签名包。检查文档、示例、运行资源和第三方声明，排除个人存档、密钥、缓存、开发日志与内部路径。
3. 将已签名的 APK 和实机演示放入成品目录，在目录内执行 `shasum -a 256 Tidefront-* > SHA256SUMS.txt`。将清单及各成品上传同一个 GitHub Release，核对下载后的摘要。GitHub 自动生成的源码包按标签定位，不计入这张成品清单。
4. 将 Web 目录内容部署到 `gh-pages` 分支根目录，保留 `.nojekyll`。仅上传静态网页、运行资源和随包声明。实际打开[试玩链接](https://kaixinbaba.github.io/tidefront-vanguard/)，确认加载、中文、暂停、结束回合、重新载入和声音。
5. [Verify Tidefront 工作流](../.github/workflows/verify.yml)由维护者在[Actions](https://github.com/kaixinbaba/tidefront-vanguard/actions/workflows/verify.yml)中手动启动，默认执行源码测试。对已发布版本，可在 `manifest` 填入本地可信的 `SHA256SUMS.txt` 文件本身的 SHA-256，选择全部平台、桌面或 Android。工作流先比对摘要，再启动平台包。Android 另检查证书，并在模拟器采集游戏画面。工作流使用只读权限，不持有发布私钥。

## 回退与存档

回退时从 Releases 重新下载目标标签对应的程序，恢复与它匹配的存档副本。网页可用上一标签的 Web 产物重新部署。Android 不保证支持直接降级。版本间可能存在存档兼容差异，具体变化看更新记录。报告问题请附版本、设备、处理器架构和最短复现步骤，不要公开个人存档或密钥。

[返回首页](../README.md) · [存档位置](PLAY.md)
