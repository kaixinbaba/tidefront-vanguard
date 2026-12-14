extends RefCounted
## Read-only view of what the active pack actually charges. A trial uses the normal production menu.
const Ink = preload("res://presentation/ink.gd")
const C = Ink.CREAM
const D = Ink.DIM
const G = Ink.GOLD
const W = Ink.WHITE
const A = Ink.AQUA
const WIDTH = 398


static func heading(v, x, y, title, total, accent, extra = false):
	v.card(x, y, WIDTH, 44, Ink.LIFT, Ink.LIFT, false, 6)
	v.box(x + 3, y + 6, 5, 32, accent)
	v.txt(x + 17, y + 22, "%s   %02d" % [title, total], 18, accent, 1)
	v.txt(x + 154, y + 22, "生产类别" if extra else "群岛兵种", 15, C, 1)
	v.txt(x + WIDTH - 16, y + 22, "基础价", 15, C, 1, 2)


static func _row(v, key, x, y, i, extra = false):
	var row = v.doc.data.units[key]
	var focused = v.selected() == key
	var hot = v.hot == "rate-" + key
	var accent = v.COLOR[row.domain]
	var tone = Ink.PANEL if i % 2 == 0 else Ink.BASE
	var edge = G if focused else C if hot else tone
	var fill = G if focused else Ink.LIFT if hot else tone
	v.card(x, y, WIDTH, 45, fill, edge, false, 5)
	v.draw_texture_rect(
		v.pieces.for_unit(row, v.side, -1 if Ink.Edition.enabled else 0, true),
		Rect2(x + 8, y + 2, 40, 40),
		false
	)
	var name = row.name if extra else v.rates.RATES[key][0]
	var caption = v.TITLE[row.domain] if extra else row.name
	var changed = not extra and v.rates.RATES[key][1] != row.price
	var numcolor = Ink.RED if changed else G
	v.txt(x + 54, y + 22, name, 17, Ink.INK if focused else W, 1, 0, 96)
	v.txt(x + 154, y + 22, caption, 16, Ink.INK if focused else accent, 0, 0, 125)
	v.txt(
		x + WIDTH - 16,
		y + 22,
		("◆  " if changed else "") + str(int(row.price)),
		21,
		Ink.INK if focused else numcolor,
		2,
		2,
		96
	)
	v.hotspot(Rect2(x, y, WIDTH, 45), "rate-" + key, v.price_select.bind(key))


static func paint(v):
	var p = v.rates
	var key = v.selected()
	var row = v.doc.data.units[key]
	v.box(0, 0, 1280, 96, Ink.INK)
	v.box(0, 93, 1280, 3, Ink.TEAMS[v.side])
	v.draw_texture_rect(
		Ink.Edition.flag(Ink.Edition.teams[v.side]) if Ink.Edition.enabled else v.CREST,
		Rect2(32, 20, 54, 54),
		false
	)
	v.txt(101, 46, "兵种价目表", 31, C, 1)
	v.txt(301, 33, "按编号核对基础价   ·   单位为金", 16, D, 0)
	var summary = "%d / %d 一致" % [p.exact, p.RATES.size()]
	if p.changed or p.missing:
		summary += "     ◆ 差异 %d     缺少 %d" % [p.changed, p.missing]
	v.txt(301, 62, summary, 19, Ink.RED if p.changed or p.missing else A, 1, 0, 368)
	v.button(
		710,
		23,
		174,
		50,
		v.FACTIONS[v.side] + "方   " + v.key_text("F"),
		"swap",
		v.price_action.bind("threat"),
		false,
		Ink.TEAMS[v.side],
		18
	)
	v.button(896, 23, 163, 50, "工坊   " + v.key_text("R"), "edit", v.edit, false, G, 18)
	v.button(1071, 23, 178, 50, "回图鉴   " + v.key_text("Esc"), "back", v.toggle_prices, false, C, 18)
	var land = p.columns[0]
	var air = p.columns[1].filter(func(k): return v.doc.data.units[k].domain == "sky")
	var sea = p.columns[1].filter(func(k): return v.doc.data.units[k].domain == "sea")
	var extras = p.columns[2]
	heading(v, 29, 119, "陆地", land.size(), v.COLOR.land)
	heading(v, 441, 119, "空中", air.size(), v.COLOR.sky)
	heading(v, 441, 375, "海上", sea.size(), v.COLOR.sea)
	var showcase = Ink.Edition.enabled and extras.is_empty()
	if showcase:
		preload("res://presentation/field_guide.gd").quote_panel(v, row)
	else:
		heading(v, 853, 119, "扩展", extras.size(), C, true)
	for i in land.size():
		_row(v, land[i], 29, 171 + i * 50, i)
	for i in air.size():
		_row(v, air[i], 441, 171 + i * 48, i)
	for i in sea.size():
		_row(v, sea[i], 441, 427 + i * 48, i)
	var page = maxi(0, extras.find(key)) / 7
	for i in mini(7, extras.size() - 7 * page):
		_row(v, extras[i + 7 * page], 853, 171 + i * 48, i, true)
	if extras.size() > 7:
		v.button(853, 513, 77, 33, "‹", "prev", v.price_action.bind("prev"))
		v.txt(1052, 529, "%d  /  %d" % [page + 1, ceili(extras.size() / 7.0)], 18, C, 1, 1)
		v.button(1174, 513, 77, 33, "›", "next", v.price_action.bind("next"))
	elif not showcase:
		v.txt(1052, 530, "扩展兵种单独定价", 15, D, 0, 1)
	if not land:
		v.txt(228, 205, "当前包无对应兵种", 18, D, 0, 1)
	if not air:
		v.txt(640, 205, "当前包无对应兵种", 18, D, 0, 1)
	if not sea:
		v.txt(640, 462, "当前包无对应兵种", 18, D, 0, 1)
	if not extras and not showcase:
		v.txt(1052, 205, "当前包无扩展兵种", 18, D, 0, 1)
	v.card(441, 630, WIDTH, 86, Ink.INK, Ink.EDGE, false, 7)
	v.draw_texture_rect(v.pieces.for_unit(row, v.side, int(v.tick * 3) % 2), Rect2(452, 635, 73, 73), false)
	v.txt(536, 654, row.name, 21, W, 1, 0, 280)
	var details = "基础 %d" % row.price
	if key not in extras:
		details += "    /    参考 %d" % p.RATES[key][1]
	else:
		details += "    /    扩展兵种"
	v.txt(536, 689, details, 17, G, 1, 0, 280)
	v.card(853, 560, WIDTH, 156, Ink.PANEL, Ink.EDGE, true, 8)
	var co = v.doc.data.commanders[v._leaders()[v.side]]
	v.face(871, 576, 60, co, Ink.TEAMS[v.side])
	v.txt(947, 590, p.officer + "   ·   开局实付", 17, D, 1, 0, 280)
	v.txt(947, 622, "%d 金" % p.quotes[key], 24, G, 1, 0, 276)
	var enabled = p.facilities.has(key)
	v.button(
		869,
		650,
		366,
		52,
		("试购   ·   不存档    " + v.key_text("Enter")) if enabled else "无空闲设施或暂不可生产",
		"buy",
		v.try_purchase,
		true,
		G,
		19,
		enabled
	)
	v.hints(
		[["方向键" if not v.pad else "十字键", "选兵"], ["Enter", "进入生产菜单"], ["F", "换阵营"], ["R", "编辑"], ["Esc", "返回"]]
	)
