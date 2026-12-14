extends "res://presentation/ink.gd"
const Pieces = preload("res://presentation/pieces.gd")
const PAGES = [
	[
		"第一场对战",
		[
			["选择单位", "从「出击准备」直接确认即可开局。用方向键或摇杆移动金色光标，确认己方单位，蓝色格表示可抵达的地点。"],
			["行动前预览", "选定终点后，在右侧挑选攻击、占领、修复或待命。攻击会显示双方实际损失。执行前可以随时返回上一步。"],
			["让对手行动", "按 Tab 或右肩键切到下一支未行动队伍。按 E 或右扳机并确认结束回合，AI 会接手。单人模式下你控制湛蓝方。"],
			["赢得战局", "夺取敌方主灯塔或消灭所有对手。设有信号目标时，每个己方信标在回合结束时贡献 1 点。具体条件以当前地图为准。"]
		]
	],
	[
		"战术与资源",
		[
			["占领与驻守", "有占领力的单位停在中立或敌方设施上选择占领。进度跟随单位，离开即清零。伤势会降低占领速度。己方设施在回合开始时修复驻军。"],
			["补给与生产", "从第二天起自动结算收入。选中空闲的己方装配站、船坞或飞行坪即可增编。新单位下一回合行动。"],
			["射程与克制", "固定远程单位须原地攻击。反击取决于射程、对位及地图规则。空中单位不享受地形防护。红色标出可威胁的区域。"],
			["天气与计分", "阵雨使陆地单位机动 −1，强风使空中单位机动 −1。到达天数上限时，每处设施 1500 分、每点信号 800 分，加上各单位按生命折算的造价。"]
		]
	],
	[
		"指令速查",
		[
			["方向键 / WASD · 左摇杆 / 十字键", "移动光标或选择选项。Enter、空格或手柄 A 确认，Esc 或 B 取消。鼠标也能点击棋盘和菜单，右键返回。"],
			["Tab / Q · 右肩 / 左肩", "循环选择己方未行动单位。F 或 X 查看敌人威胁范围，R 或 Y 查看并发动指挥官技能，每回合至多一次。"],
			["E · 右扳机", "结束回合前会二次确认。Z 或左扳机切换 AI 速度。P 或 Start 打开暂停菜单，H 或 View 打开手册。"],
			["自动保存", "每次确认指令都保存战局，工坊试玩除外。V 或按右摇杆进音乐室，M 切换声音模式。F11 切换全屏。"]
		]
	],
	[
		"创作工坊",
		[
			["画地图", "Tab 或肩键切栏目，F 或 X 切到画布，确认绘制，R 或 Y 取样，P 或 Start 打开工具栏。也可用鼠标左键绘制，右键取样。"],
			["建兵种与技能", "复制定义、调整机动和技能效果。「伤害与演出」可逐对设值、导入 CSV 或逐帧检验战斗。"],
			["加剧情", "在「剧情事件」点二选一示例即可试玩分支。设定条件触发增援、天气或胜负，也可按结局跳转至其他地图。"],
			["保存与分享", "「试玩」使用临时副本，随时能回到工坊。「保存」会更新本地内容包，「导出」生成独立 JSON。内置群岛始终保留。"]
		]
	],
	[
		"运载与指挥",
		[
			["群岛图鉴", "主菜单按 R 或 Y 打开。兵种页按 P 或 Start 查价，确认试购，再按 P 返回。Tab 切指挥官，E / Z 试演技能。H 试玩不存档。"],
			["普通技与超级技", "蓝绿和金色技能共用能量，每回合只能选一个。按 R 或 Y 打开面板，左右选择，确认发动。带再动的技能适合先让对应队伍行动。"],
			["搭载与部署", "先操作运兵车、运输机或登陆舰，靠近己方步兵后选搭载。登陆舰还可运装甲。下回合移动运输队，在可通行的相邻空格部署乘员，乘员下一回合行动。"],
			["潜航与探测", "潜艇可在水上选择潜航，到己方下回合自动上浮。潜航期间，只有具备水下探测能力的单位能命中。运输队退场时搭载的队伍一同退场。"]
		]
	]
]
var page = 0
var roster_page = 0
var pieces = Pieces.new()
var pack = {}
var driver


func _ready():
	driver = get_parent()
	init_face()


func _draw():
	hitboxes.clear()
	background()
	header("作战手册", "群岛通信局   /   值班指南")
	button(1094, 27, 149, 48, "返回  " + key_text("Esc"), "return", driver.hide_guide, false, GOLD, 18)
	for i in PAGES.size() + 1:
		var label = PAGES[i][0] if i < PAGES.size() else "兵种图鉴"
		button(36, 126 + i * 73, 230, 58, label, "toc" + str(i), choose.bind(i), i == page, GOLD, 20)
	if page < PAGES.size():
		for i in 4:
			var item = PAGES[page][1][i]
			var y = 125 + i * 148
			card(295, y, 946, 132, PANEL, EDGE, false)
			txt(322, y + 33, "%02d" % (i + 1), 24, AQUA, 2)
			txt(376, y + 33, item[0], 22, CREAM, 1)
			var copy = Edition.ui(item[1])
			if Edition.enabled and page == 4 and i == 0:
				copy = "兵种页按 Z 或左扳机切军团，P 查价。Tab 切指挥官，P 看立绘，E / Z 试演技能。V 进音乐室绑定曲目。"
			lines(376, y + 74, copy, 827, 19, WHITE, 27, 2)
	else:
		var ids = pack.units.keys()
		var pages = ceili(ids.size() / 6.0)
		roster_page = posmod(roster_page, pages)
		for i in 6:
			var idx = roster_page * 6 + i
			if idx >= ids.size():
				break
			var d = pack.units[ids[idx]]
			var x = 297 + (i % 2) * 480
			var y = 122 + int(i / 2) * 174
			card(x, y, 462, 158, PANEL, EDGE, false)
			draw_texture_rect(pieces.for_unit(d, 0), Rect2(x + 13, y + 24, 92, 92), false)
			txt(x + 117, y + 28, d.name, 22, CREAM, 1, 0, 189)
			txt(x + 437, y + 28, str(int(d.price)) + " 金", 18, GOLD, 1, 2)
			txt(
				x + 117,
				y + 63,
				"%s   机动 %d   威力 %d   防护 %d" % [Catalog.word(d.move_type), d.speed, d.power, d.defense],
				16,
				WHITE
			)
			txt(x + 117, y + 92, "射程 %d–%d   占领 %d   修复 %d" % [d.min, d.max, d.capture, d.heal], 16, DIM)
			var matchups = []
			for k in Catalog.ARMOR:
				matchups.append(str(int(d.vs[k])))
			txt(x + 117, y + 124, "默认倍率 %   步 / 甲 / 空 / 海    " + " · ".join(matchups), 15, AQUA, 1, 0, 328)
			if not d.mobile:
				tag(x + 15, y + 117, "固定射击", GOLD, 89)
		button(558, 655, 126, 48, "‹ 上一页", "rp", turn.bind(-1))
		txt(761, 678, "%d / %d" % [roster_page + 1, pages], 20, WHITE, 1, 1)
		button(837, 655, 126, 48, "下一页 ›", "rn", turn.bind(1))
		txt(764, 720, "单独设置的对位优先，实际数值见工坊「伤害与演出」。", 16, CREAM, 1, 1, 870)
	hints([["↑ ↓", "切换章节"], ["← →", "图鉴翻页"], ["Esc", "返回"]])


func turn(by):
	roster_page += by


func choose(i):
	page = posmod(i, PAGES.size() + 1)
	roster_page = 0


func act(cmd):
	match cmd:
		"up", "prev":
			choose(page - 1)
		"down", "next":
			choose(page + 1)
		"left":
			turn(-1)
		"right", "accept":
			turn(1)
		"back", "help", "pause":
			driver.hide_guide()
