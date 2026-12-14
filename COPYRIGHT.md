# 版权、来源与使用范围

**TL;DR**　《群岛战棋 · 破晓前线》是受 GBA《高级战争 2》启发的非官方同人项目，可免费试玩、阅读源码、个人本地改造和编译。项目没有获得原作方背书，也没有向下载者授予整包商用或素材再分发许可。游戏主菜单按 **L** 可离线查阅制作说明和第三方许可。

## 项目与原作的关系

《Advance Wars 2: Black Hole Rising》及其系列名称、商标、角色、原作图像、音乐与其他内容的相关权利归 Nintendo、Intelligent Systems 等各自权利人所有。项目与上述公司没有隶属、合作或官方授权关系。项目名为「群岛战棋」，请保留这个区分。

本作借鉴掌机回合制战棋的玩法，在公开版本中采用项目提供的角色和兵种设计、基础造价表、可编辑的技能与伤害规则，以及独立战役「七岛来信」。技能费用、伤害、地图和战役按本项目数据运行，不能当作原版游戏的精确资料。运行无需商业游戏 ROM。

## 谁可以做什么

| 场景 | 适用范围 |
| --- | --- |
| 玩家 | 免费下载、安装、个人试玩，在工坊制作自己的地图与战役 |
| 开发者 | 阅读代码，在本地做个人非商业修改、编译和测试。仓库作者就其有权许可的内容提供[有限许可](LICENSE) |
| 在 GitHub 内查看、派生仓库 | 适用 [GitHub 服务条款中的用户内容约定](https://docs.github.com/en/site-policy/github-terms/github-terms-of-service#d-user-generated-content)。项目没有使用通用开源许可证 |
| 计划另行分发游戏、拆出图像或音轨、收费或上架 | 这些用途超出本项目提供的许可范围。请先确认所涉代码、素材、品牌和其他内容的授权 |
| 自制地图、音乐或立绘 | 请使用自己创作或有权使用的内容。项目不会取得你新创作内容的权利。导出的 JSON 可能还含有项目数据和嵌入图片，分享前请核对 |

法律允许的使用和第三方许可另行授予的权利不受本说明限制。仓库可公开读取这一设置本身不代表其他权利人授权，也不担保拥有全部商业权利。

## 发行文件的来源

- **游戏代码与数据**　Godot 工程、AI、编辑工具和内容表由项目维护。代码与素材的使用范围见 [LICENSE](LICENSE)。
- **图像**　项目提供的来源说明记载，美术使用生成式 AI 重新绘制，随后按游戏用途整理为标题图、人物、五套军团配色、地图与交锋帧。没有把网络参考图库或原作截图作为发行文件。重绘这个制作方式本身不能证明全部权利已获许可。
- **音乐与音效**　根据素材包的制作记录，配乐为新编写的乐谱，经 GeneralUser GS 音色库渲染，音效由数字合成生成。本版收录 47 首 OGG、64 种音效及 3 个变体，未随附音色库、商业游戏原录音或 ROM。测试目录的 MP3 为合成测试音。
- **实机图与视频**　展示材料从本项目的运行画面采集，版本与发布说明对应。

## 第三方组件

| 组件 | 用途与依据 | 随包文件 |
| --- | --- | --- |
| Godot Engine 4.8 stable | 引擎采用 [MIT 许可](https://github.com/godotengine/godot/blob/4.8-stable/LICENSE.txt)，引擎依赖见[版权清单](https://github.com/godotengine/godot/blob/4.8-stable/COPYRIGHT.txt) | [引擎许可](licenses/Godot-LICENSE.txt) · [依赖声明](licenses/Godot-COPYRIGHT.txt) |
| Noto Sans SC | 未改动的字体，由 [Google Fonts 分发](https://github.com/google/fonts/tree/main/ofl/notosanssc)，适用 [SIL OFL 1.1](https://github.com/google/fonts/blob/main/ofl/notosanssc/OFL.txt) | [字体许可](licenses/NotoSansSC-OFL.txt) |
| GeneralUser GS | S. Christian Collins 制作的音色库，用于离线渲染。[作者许可](https://github.com/mrbumpy409/GeneralUser-GS/blob/main/documentation/LICENSE.txt)含对历史采样来源不确定性的说明 | [制作工具许可](licenses/GeneralUser-GS.txt) |

游戏内「制作与许可」可以切换以上文档，网页版在主菜单最后一项，桌面版另有专用按钮。第三方声明保留原文，具体许可依原文为准。

## 反馈和权利联系

如果发现错署名、误收录或有权利方面的疑问，请在[项目反馈页](https://github.com/kaixinbaba/tidefront-vanguard/issues/new)提供版本、文件路径或曲目编号、权利来源链接和希望采取的措施。公开反馈中请勿填写身份证件、电话号码、密钥、私人联系方式或上传无权公开的文件。维护者可据此定位并核实相关内容，必要时更正、替换或下架。
