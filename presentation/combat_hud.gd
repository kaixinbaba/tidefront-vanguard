extends RefCounted
## Rendering reads the live match and interaction state, never mutating the simulation.
const Ink = preload("res://presentation/ink.gd")
const C = preload("res://core/catalog.gd")
const WHITE = Ink.WHITE
const CREAM = Ink.CREAM
const DIM = Ink.DIM
const GOLD = Ink.GOLD
const AQUA = Ink.AQUA
const RED = Ink.RED
const BLUE = Ink.BLUE
const INK = Ink.INK
const EDGE = Ink.EDGE
const PANEL = Ink.PANEL
const LIFT = Ink.LIFT
const BASE = Ink.BASE
var v
var b
var s
var chart
var exchange = preload("res://presentation/skirmish.gd").new()


func attach(canvas):
	v = canvas


func paint():
	b = v.b
	s = b.s
	chart = v.chart
	v.background()
	_top()
	_board()
	_sidebar()
	if v.price_trial:
		v.hints([["↑ ↓", "选择"], ["Enter", "确认"], ["Esc", "返回"], ["P", "退出试购 · 不存档"]])
	elif v.state in ["orders", "shop"]:
		v.hints([["↑ ↓", "选择"], ["Enter", "执行"], ["Esc", "撤销选择"], ["P", "暂停"]])
	elif b.bot_turn():
		v.hints([["Z", "切换速度"], ["Enter", "跳过动画"], ["P", "暂停"]])
	else:
		v.hints(
			[
				["Enter", "确认"],
				["Esc", "返回"],
				["Tab", "下一队"],
				["F", "威胁"],
				["R", "技能"],
				["E", "结束回合"],
				["P", "暂停"]
			]
		)
	if v.remaining > 0:
		_effect()
	elif s.messages:
		_speech()
	elif s.winner != -1:
		_victory()
	elif v.banner > 0.12:
		var team = s.turn
		var x = chart.rect.get_center().x
		v.card(x - 185, 351, 370, 84, INK, Ink.TEAMS[team])
		v.face(x - 165, 362, 62, b.leader(team), Ink.TEAMS[team])
		v.txt(x + 30, 393, "第 %d 天   /   %s行动" % [s.day, Ink.FACTIONS[team]], 25, CREAM, 1, 1)
	if v.modal:
		_modal()


func _top():
	v.box(0, 0, 1280, 100, INK)
	for side in 2:
		var x = 18 if side == 0 else 795
		var lead = b.leader(side)
		var active = s.turn == side
		var color = Ink.TEAMS[side]
		v.card(
			x,
			11,
			465,
			78,
			Ink.DEEP[side].darkened(0.25) if active else BASE,
			color if active else EDGE,
			false,
			6
		)
		if Ink.Edition.enabled and not lead.has("portrait_png"):
			v.draw_texture_rect(Ink.Edition.face(lead, "hud"), Rect2(x + 8, 16, 132, 40), false)
			v.draw_texture_rect(Ink.Edition.flag(Ink.Edition.teams[side]), Rect2(x + 9, 55, 26, 26), false)
			v.txt(x + 40, 72, "AI" if b.cpu_side(side) else Ink.FACTIONS[side], 14, color, 1, 0, 62)
			v.txt(x + 163, 33, lead.name, 22, WHITE, 1, 0, 126)
			v.meter(
				x + 101,
				61,
				146,
				13,
				s.energy[side] * .01,
				GOLD if s.energy[side] >= b.skill(side).cost else color,
				10
			)
			for high in [false, true]:
				var skill = b.skill(side, high)
				if skill:
					var pos = x + 101 + roundi(144 * skill.cost / 100.0)
					v.box(pos, 58, 2, 19, AQUA if high else CREAM)
			v.txt(x + 252, 66, "%d" % s.energy[side], 15, CREAM, 2)
			v.txt(x + 298, 32, "金", 15, GOLD, 1)
			v.txt(x + 449, 31, "%d" % s.money[side], 26, GOLD, 2, 2, 127)
			v.txt(x + 448, 66, "+%d / 天   ·   %d 队" % [b.income(side), b.count(side)], 15, WHITE, 1, 2, 162)
			continue
		v.face(x + 10, 19, 62, lead, color)
		v.txt(x + 86, 33, lead.name, 22, WHITE, 1, 0, 113)
		var ai = s.mode == 2 or (side == 1 and s.mode == 0)
		v.txt(x + 213, 33, "AI" if ai else Ink.FACTIONS[side], 15, color, 1)
		v.txt(x + 298, 32, "金", 15, GOLD, 1)
		v.txt(x + 449, 31, "%d" % s.money[side], 26, GOLD, 2, 2, 127)
		v.meter(
			x + 86,
			54,
			157,
			15,
			s.energy[side] * 0.01,
			GOLD if s.energy[side] >= b.skill(side).cost else color,
			10
		)
		for high in [false, true]:
			var tier = b.skill(side, high)
			if tier:
				var mark = x + 86 + roundi(155 * tier.cost / 100.0)
				v.box(mark, 52, 2, 19, AQUA if high else CREAM)
				v.box(mark - 1, 51, 4, 2, AQUA if high else CREAM)
		v.txt(x + 250, 62, "%d" % s.energy[side], 16, CREAM, 2)
		v.txt(x + 448, 63, "+%d / 天   ·   %d 队" % [b.income(side), b.count(side)], 16, WHITE, 1, 2, 163)
	v.txt(640, 32, b.map.name, 23, CREAM, 1, 1, 286)
	var end_day = b.mission.get("days", b.rules.days)
	v.txt(640, 69, "第 %02d 天  /  %d     %s" % [s.day, end_day, C.word(b.climate())], 18, AQUA, 1, 1, 288)
	v.box(0, 97, 1280, 3, Ink.TEAMS[s.turn])


func _board():
	v.card(17, 111, 937, 613, Color("16374b"), EDGE, false)
	for n in range(8):
		var y = 160 + n * 72
		for x in [32, 912]:
			v.line(x, y, x + 13, y - 6, EDGE, 2)
			v.line(x + 13, y - 6, x + 26, y, EDGE, 2)
	chart.ground(v, b.pack, b.map, s.owners, v.tick)
	_weather()
	for pos in b.field.danger:
		var cell = chart.cell(pos)
		var mark = clampi(int(chart.step * .28), 4, 14)
		v.draw_rect(cell, Color("ff520c20"))
		v.draw_colored_polygon(
			PackedVector2Array(
				[cell.position, cell.position + Vector2(mark, 0), cell.position + Vector2(0, mark)]
			),
			Color("ff6529")
		)
		v.box(cell.position.x + 1, cell.position.y + 1, mark * .28, mark * .28, CREAM)
	for p in v.danger:
		chart.highlight(v, p, Color("ff393f55"), Color("ff664790"))
	if v.state in ["move", "orders"]:
		for p in v.paths:
			chart.highlight(v, p, Color("047aff6c"), Color("a0eeffbd"))
		if v.paths.has(v.cursor):
			chart.path(v, v.paths[v.cursor])
		var actor = b.unit(v.selected)
		if not actor.is_empty():
			for t in s.units:
				if t.side == s.turn:
					continue
				if v.paths.has(v.cursor) and b.can_hit(actor, v.cursor, t, t.pos):
					chart.highlight(v, t.pos, Color("fe464965"), Color("ffe7b1"))
	var moving = false
	var route = []
	var elapsed = v.duration - v.remaining
	var travel = 0.0
	if v.remaining > 0 and v.fx.has("actor") and v.fx.route.size() > 1:
		route = v.fx.route
		travel = clampf((route.size() - 1) * 0.068, 0, 0.45)
		moving = elapsed < travel
	chart.army(v, b.pack, s.units, v.tick, v.fx.actor.id if moving else -1)
	if b.beacon >= 0:
		chart.marker(v, b.beacon, v.tick)
	if moving:
		var section = elapsed / travel * (route.size() - 1)
		var i = floori(section)
		var from = chart.cell(route[i]).position
		var to = chart.cell(route[i + 1]).position
		chart.unit(v, b.pack, v.fx.actor, from.lerp(to, section - i).round())
	if v.danger_id != -1 and b.unit(v.danger_id):
		chart.cursor(v, b.unit(v.danger_id).pos, v.tick, RED)
	if v.state == "orders":
		var cmd = v.options[v.index]
		if cmd.has("target"):
			chart.cursor(
				v,
				cmd.drop if cmd.has("drop") else b.unit(cmd.target).pos,
				v.tick,
				RED if cmd.kind == "strike" else AQUA
			)
		if b.unit(v.selected).pos != v.cursor:
			chart.unit(v, b.pack, b.unit(v.selected), chart.cell(v.cursor).position, false, 0.72)
	if v.remaining <= 0:
		chart.cursor(v, v.cursor, v.tick)


func _weather():
	var weather = b.climate()
	if weather == "clear":
		return
	if weather == "snow":
		v.draw_rect(chart.rect, Color("bdd7ed33"))
		for i in 96:
			var px = fposmod(i * 193 + 19 * sin(v.tick * 1.2 + i), chart.rect.size.x - 4)
			var py = fposmod(i * 31 + v.tick * (54 + i % 5 * 20), chart.rect.size.y - 4)
			v.draw_rect(
				Rect2(chart.rect.position + Vector2(px, py), Vector2.ONE * (2 + i % 3)), Color("f9ffffdd")
			)
		return
	var rain = weather == "rain"
	var bounds = chart.rect
	if rain:
		v.draw_rect(bounds, Color("28488223"))
	for i in 105 if rain else 25:
		var speed = 162 + (i % 5) * 31
		var x = fposmod(i * 173 + v.tick * speed * (-0.3 if rain else 1.0), bounds.size.x - 37) + 5
		var y = (
			fposmod(i * 97 + (v.tick * speed if rain else sin(i + v.tick * 3) * 5), bounds.size.y - 18) + 2
		)
		var pos = bounds.position + Vector2(x, y)
		v.draw_line(pos, pos + (Vector2(-4, 12) if rain else Vector2(25, -3)), Color("e2fbff85"), 1.5)


func _sidebar():
	var x = 969
	v.card(x, 111, 294, 112, PANEL)
	v.txt(x + 17, 135, "试购 · 不存档" if v.price_trial else "战场目标", 17, AQUA, 1)
	v.button(
		x + 188,
		121,
		92,
		32,
		("价目 " if v.price_trial else "暂停 ") + v.key_text("P"),
		"pause",
		v.act.bind("pause"),
		false,
		GOLD,
		15
	)
	var goals = []
	if b.rules.hq:
		goals.append(Ink.Edition.ui("夺灯塔"))
	if b.rules.rout:
		goals.append("全歼")
	if b.rules.goal > 0:
		goals.append("信号 %d" % b.rules.goal)
	if goals.is_empty():
		goals.append("限时计分")
	if b.mission:
		v.txt(x + 17, 169, Ink.FACTIONS[0] + " · " + b.Assignment.label(b.mission), 17, GOLD, 1, 0, 264)
		if b.rules.goal > 0:
			goals[-1] += "  (%d / %d)" % [s.score[0], s.score[1]]
		v.txt(x + 17, 200, " / ".join(goals), 16, CREAM, 1, 0, 264)
		return _context_panel(x)
	v.txt(x + 17, 170, "  /  ".join(goals), 18, CREAM, 1, 0, 264)
	if b.rules.goal > 0:
		v.txt(x + 17, 199, "%s  %s" % [Ink.FACTIONS[0], s.score[0]], 16, Ink.TEAMS[0], 1)
		v.txt(x + 158, 199, "%s  %s" % [Ink.FACTIONS[1], s.score[1]], 16, Ink.TEAMS[1], 1)
	else:
		v.txt(x + 17, 198, "到期按设施、信号与战力计分", 16, DIM)
	_context_panel(x)


func _context_panel(x):
	if v.state in ["orders", "shop"]:
		_orders(x)
		return
	var p = v.cursor
	var tile = b.tile(p)
	var own = s.owners[p]
	v.card(x, 235, 294, 103, PANEL)
	v.draw_texture_rect(chart.tiles.get_tile(b.pack, b.map, p, own), Rect2(x + 14, 252, 66, 66), false)
	v.txt(x + 96, 260, tile.name, 21, WHITE, 1, 0, 115)
	v.txt(x + 278, 260, "%02d,%02d" % [p % b.grid.w + 1, int(p / b.grid.w) + 1], 16, DIM, 2, 2)
	v.txt(x + 96, 287, "防护 %d   收入 %d" % [tile.defense, tile.income], 16, DIM, 0, 0, 186)
	var owner = Ink.FACTIONS[own] if own >= 0 else ("中立" if tile.role else "无归属")
	var facility = "  ·  可生产" if b.product_domain(p) and b.rules.recruit else ""
	if p in b.field.danger:
		v.txt(x + 96, 313, "今日结算   −%d 兵力" % mini(99, b.field.danger[p]), 16, GOLD, 1, 0, 184)
	else:
		v.txt(x + 96, 313, owner + facility, 16, Ink.TEAMS[own] if own >= 0 else CREAM, 1)
	v.card(x, 350, 294, 204, PANEL)
	var u = b.unit(v.selected) if v.selected != -1 else b.at(p)
	if not u.is_empty():
		_details(x, u, p)
	else:
		v.txt(x + 18, 382, "战术提示", 20, CREAM, 1)
		var tip = "选择己方单位查看移动范围。按 " + v.key_text("Tab") + " 可直接找到下一支尚未行动的队伍。"
		if b.field.label(b, p):
			tip = b.field.label(b, p)
		elif b.product_domain(p) and own == s.turn and b.rules.recruit:
			tip = "确认此格即可打开生产列表。新队伍将在下个己方回合开始行动。"
		elif tile.capture > 0 and own != s.turn:
			tip = "让有占领力的单位停在这里，再选择占领。需要累计 %d 点，离开格子会重置进度。" % tile.capture
		elif v.danger_id != -1:
			tip = "红色格是这支队伍的潜在攻击范围，具体伤害取决于兵类和防护。"
		v.lines(x + 18, 422, tip, 254, 18, DIM, 28, 4)
	if b.bot_turn():
		v.card(x, 568, 294, 151, BASE, Ink.TEAMS[s.turn])
		v.txt(x + 147, 605, "AI 正在行动" + ".".repeat(int(v.tick * 3) % 4), 20, WHITE, 1, 1)
		v.button(
			x + 14,
			644,
			266,
			54,
			"速度   " + v.SPEED_LABELS[v.ai_speed] + "   " + v.key_text("Z"),
			"fast",
			v.act.bind("fast"),
			false,
			AQUA,
			18
		)
	else:
		v.button(
			x,
			568,
			294,
			45,
			(
				(
					"普通技 %d  ·  超级技 %d    %s"
					% [b.skill(s.turn).cost, b.skill(s.turn, true).cost, v.key_text("R")]
				)
				if b.skill(s.turn, true)
				else (
					"%s   %d / %d    %s"
					% [b.skill(s.turn).name, s.energy[s.turn], b.skill(s.turn).cost, v.key_text("R")]
				)
			),
			"skill",
			v.act.bind("skill"),
			b.can_cast() or b.can_cast(true),
			GOLD if b.can_cast(true) else AQUA,
			17
		)
		v.button(x, 623, 141, 40, "下一队 " + v.key_text("Tab"), "cycle", v.act.bind("next"), false, GOLD, 16)
		v.button(
			x + 153,
			623,
			141,
			40,
			"威胁 " + v.key_text("F"),
			"danger",
			v.act.bind("threat"),
			v.danger_id != -1,
			RED,
			16
		)
		v.button(
			x,
			674,
			294,
			47,
			"结束回合   " + v.key_text("E"),
			"end",
			v.act.bind("end"),
			b.ready(s.turn).is_empty(),
			GOLD,
			19
		)


func _details(x, u, p):
	var d = b.definition(u)
	v.draw_texture_rect(chart.pieces.for_unit(d, u.side), Rect2(x + 12, 359, 73, 73), false)
	v.txt(x + 91, 376, d.name, 22, Ink.TEAMS[u.side], 1, 0, 180)
	v.meter(x + 92, 402, 132, 14, u.hp / 100.0, AQUA if u.hp >= 40 else RED)
	v.txt(x + 275, 410, u.hp, 18, WHITE, 2, 2)
	v.txt(
		x + 16,
		446,
		"机动 %d   威力 %d   射程 %d–%d" % [b.speed(u), d.power, d.min, b.reach(u)],
		17,
		WHITE,
		1,
		0,
		263
	)
	v.txt(x + 16, 478, "%s   防护 %d   占领 %d" % [C.word(d.armor), d.defense, b.capture_points(u)], 16, DIM)
	var desc = "选择单位开始行动" if u.side == s.turn else "确认查看威胁范围"
	if u.done and u.side == s.turn:
		desc = "本回合已行动"
	if u.progress > 0:
		desc = "占领进度  %d / %d" % [u.progress, b.tile(u.pos).capture]
	if v.state == "move":
		desc = "选择蓝色格或可攻击目标"
		if not d.mobile and p != u.pos:
			desc = "移动后无法攻击"
	if d.heal > 0 and v.state != "move":
		desc = "相邻修复  +%d" % d.heal
	if d.get("berths", 0) > 0:
		var names = u.get("cargo", []).map(func(man): return b.definition(man).name)
		desc = (
			"搭载 %d/%d · %s"
			% [
				names.size(),
				d.berths,
				"、".join(names) if names else ("步兵和装甲" if d.get("freight", false) else "靠近步兵")
			]
		)
	elif u.get("submerged", false):
		desc = "潜航中 · 仅可被探测单位命中"
	elif d.get("dive", false) or d.get("sonar", false):
		desc = depth_traits(d)
	v.txt(x + 16, 520, desc, 17, GOLD, 1, 0, 264)


static func depth_traits(d: Dictionary) -> String:
	var tags = []
	if d.get("dive", false):
		tags.append("可潜航")
	if d.get("sonar", false):
		tags.append("可探测水下目标")
	return " · ".join(tags)


func _orders(x):
	var shop = v.state == "shop"
	var y = 236
	v.card(x, y, 294, 484, PANEL, GOLD)
	v.txt(x + 16, y + 28, "生产队伍" if shop else "选择行动", 21, CREAM, 1)
	v.txt(x + 273, y + 28, "%d / %d" % [v.index + 1, v.options.size()], 17, DIM, 2, 2)
	var page_start = clampi(v.index - 3, 0, maxi(0, v.options.size() - 6))
	for i in range(page_start, mini(v.options.size(), page_start + 6)):
		var item = v.options[i]
		var label = ""
		var value = ""
		var color = WHITE
		if shop:
			var def = b.pack.units[item]
			label = def.name
			value = "%d 金" % b.price(item, s.turn)
			if b.price(item, s.turn) > s.money[s.turn]:
				color = RED
		else:
			match item.kind:
				"claim":
					label = "占领"
					value = b.tile(item.dest).name
				"strike", "assist":
					label = "攻击" if item.kind == "strike" else "修复"
					value = b.definition(b.unit(item.target)).name
				"board":
					label = "搭载"
					value = b.definition(b.unit(item.target)).name
				"land":
					label = "部署"
					var men = b.unit(item.id).cargo
					for man in men:
						if man.id == item.target:
							value = b.definition(man).name
					var diff = item.drop - item.dest
					label += "  " + ("右" if diff == 1 else "左" if diff == -1 else "上" if diff < 0 else "下")
				"dive":
					label = "潜航"
					value = "至下回合"
				"hold":
					label = "待命"
		var row = y + 55 + (i - page_start) * 44
		var active = i == v.index
		var id = "order" + str(i)
		v.card(
			x + 12, row, 270, 39, GOLD if active else LIFT, CREAM if active or id == v.hot else EDGE, false, 5
		)
		if shop:
			v.draw_texture_rect(
				chart.pieces.for_unit(b.pack.units[item], s.turn), Rect2(x + 16, row + 1, 36, 36), false
			)
		v.txt(x + (55 if shop else 25), row + 19, label, 17, INK if active else color, 1, 0, 135)
		v.txt(x + 268, row + 19, value, 16, INK if active else color, 0, 2, 107)
		v.hotspot(Rect2(x + 12, row, 270, 39), id, v.choose.bind(i))
	var item = v.options[v.index]
	if shop:
		var d = b.pack.units[item]
		var actual = b.price(item, s.turn)
		v.txt(
			x + 17,
			y + 330,
			"基础 %d    实付 %d 金" % [d.price, actual],
			16,
			GOLD if actual != d.price else CREAM,
			1,
			0,
			264
		)
		v.txt(x + 17, y + 355, "机动 %d   威力 %d   防护 %d" % [d.speed, d.power, d.defense], 16, CREAM, 1, 0, 264)
		v.txt(x + 17, y + 380, "射程 %d–%d    占领 %d   修复 %d" % [d.min, d.max, d.capture, d.heal], 16, DIM)
		v.txt(
			x + 17,
			y + 405,
			(
				"搭载 %d 队" % d.berths
				if d.get("berths", 0)
				else (
					depth_traits(d)
					if d.get("dive", false) or d.get("sonar", false)
					else ("移动后可攻击" if d.mobile else "须原地攻击")
				)
			),
			16,
			AQUA
		)
	elif item.kind == "strike":
		var u = b.unit(item.id)
		var t = b.unit(item.target)
		var f = b.forecast(u, item.dest, t)
		v.txt(x + 17, y + 342, "损伤预览", 18, CREAM, 1)
		v.txt(x + 17, y + 371, "敌方  %d → %d   (−%d)" % [t.hp, t.hp - f.hit, f.hit], 18, RED, 1)
		v.txt(x + 17, y + 401, "己方  %d → %d   (−%d)" % [u.hp, u.hp - f.back, f.back], 18, BLUE, 1)
	elif item.kind in ["board", "land", "dive"]:
		var help = {
			"board": "接上相邻友军，运输队在下回合可移动并部署乘员。运输队退场时乘员也会退场。",
			"land": "在高亮的相邻格部署乘员。乘员将在己方下回合恢复行动。",
			"dive": "潜航至己方下次行动。在此期间，只有具备水下探测能力的对手能够命中。"
		}
		v.lines(x + 17, y + 344, help[item.kind], 260, 16, AQUA, 25, 3)
	elif item.kind == "claim":
		var a = b.unit(item.id)
		var progress = a.progress if item.dest == a.pos else 0
		var total = b.tile(item.dest).capture
		v.txt(x + 17, y + 351, "进度  %d + %d / %d" % [progress, b.capture_points(a), total], 18, AQUA, 1)
		v.txt(x + 17, y + 389, "移动离开会重置占领进度", 16, DIM)
	else:
		v.txt(x + 17, y + 359, "修复相邻友军" if item.kind == "assist" else "移动至此并结束该队行动", 17, DIM)
	v.button(
		x + 13, y + 426, 268, 42, "返回重选   " + v.key_text("Esc"), "cancel", v.act.bind("back"), false, GOLD, 17
	)


func _effect():
	var e = v.fx
	if e.has("pulses"):
		_pulses(e, clampf(1 - v.remaining / v.duration, 0, 1))
		return
	if e.kind == "strike" and v.cut_time > 0:
		if v.remaining <= v.cut_time:
			exchange.paint(v, e, 1.0 - v.remaining / v.cut_time)
		return
	if e.kind in ["cast", "super"]:
		var phase = clampf(1 - v.remaining / v.duration, 0, 1)
		if Ink.Edition.enabled and e.has("impact") and v.driver.exchanges:
			if phase < .65:
				_command(e, phase / .65)
			else:
				_meteor(e.impact, (phase - .65) / .35)
		else:
			_command(e, phase)
		return
	if e.dest == -1 or e.kind == "hold":
		return
	var t = 1.0 - v.remaining / (0.66 if e.kind == "strike" else 0.4)
	if t < 0:
		return
	var q = chart.cell(e.target.pos if e.has("target") else e.dest)
	var center = q.get_center()
	if e.kind == "strike" and t < 0.32:
		var src = chart.cell(e.dest).get_center()
		var p = src.lerp(center, t / 0.32)
		v.draw_line(src, p, INK, 7)
		v.draw_line(src, p, GOLD, 3)
		v.draw_circle(p, 7, CREAM)
		return
	if Ink.Edition.enabled and e.kind == "strike":
		var image = exchange.impact.frame(b.definition(e.target).domain, (t - .32) / .68)
		v.draw_texture_rect(image, q.grow(chart.step * .32), false, Color(1, 1, 1, 1 - smoothstep(.8, 1, t)))
	var radius = chart.step * (0.25 + t * 0.6)
	var color = RED if e.kind == "strike" else AQUA
	for j in 10:
		var pos = center + Vector2.from_angle(j * TAU / 10) * radius
		var width = roundi(9 - 7 * t)
		v.box(pos.x, pos.y, width, width, GOLD if j % 2 else color)
	v.txt(center.x, maxf(115, center.y - 25 - t * 38), e.effect, 24, color, 1, 1, 230, 6)
	if e.back and t > 0.52:
		var back = chart.cell(e.dest).get_center()
		v.txt(back.x, back.y - 20, "−%d" % e.back, 20, WHITE, 1, 1, 90, 4)


func _pulses(e, t):
	for pulse in e.pulses:
		var origin = chart.cell(pulse.source).get_center()
		var arrival = chart.cell(pulse.pos).get_center()
		if t < .47:
			var f = t / .47
			var pulse_size = chart.step * (.22 + .61 * f)
			v.draw_arc(origin, pulse_size, 0, TAU, 24, Color("ffa637"), 3)
			if pulse.kind == "silo":
				var sample = origin.lerp(arrival, f)
				sample.y -= minf(87, minf(origin.y, arrival.y) - 136) * sin(PI * f)
				v.draw_line(origin, sample, Color("ffbd45"), 3)
				v.draw_circle(sample, 8, CREAM)
		for hit in pulse.hits:
			var area = chart.cell(hit[0])
			var cell = area.get_center()
			var frame = clampf((t - .47) / .53, 0, 1)
			if t < .47:
				chart.highlight(v, hit[0], Color("ff451845"), GOLD)
				continue
			if pulse.kind in ["ray", "laser", "turret", "cannon"] and frame < .4:
				v.draw_line(origin, cell, Color("d52641"), 6)
				v.draw_line(origin, cell, CREAM, 3)
			var spark = exchange.impact.frame("sky" if pulse.kind in ["laser", "ray"] else "land", frame)
			v.draw_texture_rect(
				spark, area.grow(chart.step * .22), false, Color(1, 1, 1, 1 - smoothstep(.67, 1, frame))
			)
			v.txt(cell.x, maxf(120, cell.y - 16 - 26 * frame), "−%d" % hit[1], 20, GOLD, 2, 1, 92, 4)
	var label = b.tile(e.pulses[0].source).name + "  ·  " + ("特殊设施启动" if e.kind == "claim" else "本日结算")
	v.card(304, 675, 348, 40, INK, GOLD, false)
	v.txt(478, 695, label, 18, CREAM, 1, 1, 321)


func _meteor(pos, t):
	var impact = chart.cell(pos).get_center()
	var radius = chart.step * 2.4
	var half = Vector2.ONE * radius * .5
	for p in b.map.tiles.size():
		if b.grid.distance(p, pos) <= 2:
			chart.highlight(v, p, Color(1, .36, .13, .14 + .22 * sin(t * PI)), GOLD)
	if t < .5:
		var anchor = impact - Vector2(77, 83) * (1 - pow(2 * t, 2)) * 3.0
		v.draw_texture_rect(Ink.Edition.picture("vfx/8"), Rect2(anchor - half, half * 2), false)
	else:
		var frame = exchange.impact.frame("land", (t - .5) * 2)
		var span = half * lerpf(1.0, 2.25, smoothstep(.5, .86, t))
		v.draw_texture_rect(
			frame, Rect2(impact - span, span * 2), false, Color(1, 1, 1, 1 - smoothstep(.85, 1, t))
		)


func _speech():
	var event = s.messages[0]
	v.dim()
	v.card(74, 430, 1132, 284, BASE, Ink.TEAMS[event.side])
	var speaker = b.leader(event.side)
	if Ink.Edition.enabled and not speaker.has("portrait_png"):
		v.draw_texture_rect(Ink.Edition.face(speaker, "art"), Rect2(-42, 120, 480, 600), false)
		v.draw_texture_rect(Ink.Edition.flag(Ink.Edition.faction(speaker)), Rect2(108, 615, 74, 74), false)
		v.box(274, 444, 718, 200, Color("10283ef5"))
	else:
		v.face(105, 468, 152, speaker, Ink.TEAMS[event.side])
	v.txt(292, 472, event.speaker if event.speaker else b.leader(event.side).name, 25, CREAM, 1, 0, 630)
	v.prepare_text()
	var rows = v.text_pages[v.page_number]
	for i in rows.size():
		v.txt(292, 516 + i * 26, rows[i], 19, WHITE)
	if v.text_pages.size() > 1:
		v.txt(1170, 471, "%d / %d" % [v.page_number + 1, v.text_pages.size()], 17, DIM, 1, 2)
	if event.has("choices") and v.page_number == v.text_pages.size() - 1:
		if b.cpu_side(event.side):
			v.txt(880, 472, "AI 决策中", 17, AQUA, 1)
		for i in 2:
			v.button(
				291 + i * 451,
				650,
				438,
				45,
				event.choices[i],
				"answer" + str(i),
				v._ack.bind(i),
				v.choice == i,
				GOLD,
				18
			)
	else:
		v.button(1015, 650, 164, 44, "继续   " + v.key_text("Enter"), "continue", v._ack, true, GOLD, 17)


func _victory():
	v.dim()
	var team = s.winner
	v.card(257, 121, 766, 556, BASE, GOLD)
	v.txt(640, 188, (Ink.FACTIONS[team] + "方胜利") if team != 2 else "平局", 42, CREAM, 1, 1)
	v.txt(640, 247, s.reason + "   ·   第 %d 天" % s.day, 21, AQUA, 1, 1)
	for side in 2:
		var x = 291 + side * 356
		v.card(x, 293, 341, 236, PANEL, Ink.TEAMS[side], false)
		v.face(x + 23, 313, 73, b.leader(side), Ink.TEAMS[side])
		v.txt(x + 113, 331, b.leader(side).name, 23, Ink.TEAMS[side], 1, 0, 202)
		v.txt(x + 113, 367, "综合分  %d" % b.value(side), 19, CREAM, 1)
		v.txt(x + 23, 423, "击破 %d 队    生产 %d 队" % [s.kills[side], s.built[side]], 19, WHITE)
		v.txt(x + 23, 462, "占领 %d 次    技能 %d 次" % [s.captured[side], s.used[side]], 19, DIM)
		v.txt(x + 23, 497, "持有信号  %d" % s.score[side], 17, AQUA)
	var next = v.next_arena()
	if b.course:
		var label = "第 %d 站  ·  %s" % [b.course.step, b.pack.campaigns[b.course.id].name]
		v.txt(640, 552, label + ("  /  继续航程" if next else "  /  战役结束"), 17, GOLD, 1, 1, 676)
	var w = 222 if next else 337
	v.button(
		292, 575, w, 63, "重新试购" if v.price_trial else "再战一局", "retry", v._win_select.bind(0), v.outcome == 0
	)
	v.button(292 + w + 16, 575, w, 63, _exit_label(), "home", v._win_select.bind(1), v.outcome == 1)
	if next:
		v.button(
			768, 575, w, 63, "前往 " + b.pack.maps[next].name, "next", v._win_select.bind(2), v.outcome == 2
		)


func _exit_label(paused = false):
	if v.price_trial:
		return "回价目表"
	if v.driver.roster_demo:
		return "返回图鉴"
	if v.driver.rehearsal:
		return "返回航线图"
	if v.driver.demo:
		return "返回工坊"
	if b.course:
		return "返回战役室"
	return "保存并返回主菜单" if paused else "返回主菜单"


func _modal():
	v.dim()
	if v.modal == "pause":
		v.card(390, 102, 500, 598, BASE, GOLD)
		if b.course:
			v.txt(430, 154, "第 %d 站 · %s" % [b.course.step, b.map.name], 21, CREAM, 1, 0, 290)
		else:
			v.txt(640, 154, "已暂停", 30, CREAM, 1, 1)
		v.button(744, 133, 110, 36, "音乐室 " + v.key_text("V"), "mixer", v.driver.show_mixer, false, AQUA, 16)
		var items = [
			"继续对战",
			"行动记录",
			"作战手册",
			"声音 · " + v.driver.audio_name(),
			"交锋动画 · " + ("开" if v.driver.exchanges else "关"),
			"重新试购" if v.price_trial else "重新开始",
			_exit_label(true)
		]
		for i in items.size():
			v.button(
				427,
				187 + i * 64,
				426,
				52,
				items[i],
				"pause" + str(i),
				v._pause_select.bind(i),
				v.paused_index == i
			)
		v.txt(640, 658, "本次试玩不覆盖存档" if v.driver.demo else "每次行动后自动保存", 16, DIM, 0, 1)
		return
	if v.modal == "log":
		v.card(250, 96, 780, 601, BASE, GOLD)
		v.txt(297, 149, "行动记录", 28, CREAM, 1)
		v.txt(982, 149, "↑ ↓ 翻阅  /  最近 40 条", 17, DIM, 0, 2)
		var last = s.log.size() - v.communications
		for i in range(maxi(0, last - 10), last):
			var entry = Ink.journal_line(b, s.log[i])
			v.txt(297, 575 - 40 * (last - 1 - i), entry, 20, WHITE, 0, 0, 670)
		v.button(556, 614, 168, 50, "返回", "logclose", v._open.bind("pause"), true)
		return
	if v.modal in ["skill", "ability"]:
		_power_panel()
		return
	var restart = v.modal == "restart"
	v.card(299, 207, 682, 386, BASE, GOLD)
	var title = "重新开始本局？" if restart else "确认结束回合？"
	var description = (
		"重新部署所有单位，当前战局进度将被替换。"
		if restart
		else "还有 %d 支队伍未行动。结束后轮到%s方。" % [b.ready(s.turn).size(), Ink.FACTIONS[1 - s.turn]]
	)
	var confirm = "重新开始" if restart else "结束回合"
	if restart and v.price_trial:
		title = "重新试购？"
		description = "恢复本次试购的阵营和开局资金，重新选中原来的兵种。正式存档不变。"
		confirm = "重新试购"
	v.txt(342, 268, title, 30, CREAM, 1, 0, 490)
	v.lines(342, 342, description, 590, 20, WHITE, 28, 4)
	v.button(342, 496, 274, 59, "取消   " + v.key_text("Esc"), "cancel", v._finish_ask.bind(false))
	v.button(648, 496, 287, 59, confirm + "   " + v.key_text("Enter"), "yes", v._finish_ask.bind(true), true)


func _power_panel():
	var team = s.turn
	var co = b.leader(team)
	var dual = not b.skill(team, true).is_empty()
	var accent = GOLD if v.upper else AQUA
	v.card(178, 124, 924, 552, BASE, accent)
	v.face(213, 158, 102, co, Ink.TEAMS[team])
	v.txt(346, 184, co.name + "   /   " + co.title, 25, CREAM, 1, 0, 426)
	v.txt(346, 231, "常驻    " + C.specialty(co), 19, WHITE, 1, 0, 410)
	v.txt(1060, 183, "能量    %d / 100" % s.energy[team], 22, accent, 1, 2)
	v.meter(807, 222, 252, 15, s.energy[team] * 0.01, accent, 10)
	for high in [false, true]:
		var ability = b.skill(team, high)
		if not ability:
			continue
		var x = (654 if high else 210) if dual else 432
		var tone = GOLD if high else AQUA
		var selected = v.upper == high
		v.card(x, 291, 416, 226, LIFT if selected else PANEL, tone if selected else EDGE, false)
		v.tag(x + 20, 312, "超级技" if high else "普通技", tone, 84)
		v.txt(x + 392, 325, "消耗 %d" % ability.cost, 18, tone, 1, 2)
		v.txt(x + 21, 372, ability.name, 28, CREAM, 1, 0, 378)
		v.lines(x + 21, 416, ability.desc, 374, 18, WHITE, 25, 4)
		v.hotspot(Rect2(x, 291, 416, 226), "power_" + str(high), v.pick_power.bind(high))
	var available = b.can_cast(v.upper)
	var note = "每回合限一次"
	if s.cast:
		note = "本回合已发动"
	elif not available:
		note = "还需 %d 点能量" % (b.skill(team, v.upper).cost - s.energy[team])
	v.txt(640, 547, ("← →  切换技能    ·    " if dual else "") + note, 17, DIM if available else RED, 1, 1)
	v.button(210, 585, 416, 56, "返回    " + v.key_text("Esc"), "cancel", v._close)
	v.button(
		654,
		585,
		416,
		56,
		("发动超级技" if v.upper else "发动普通技") + "    " + v.key_text("Enter") if available else "暂不可用",
		"cast",
		v._finish_ask.bind(true),
		available,
		accent,
		19,
		available
	)


func _command(event, t):
	preload("res://presentation/command_burst.gd").paint(v, b, event, t)
