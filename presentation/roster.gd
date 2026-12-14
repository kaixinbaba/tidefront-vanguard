extends "res://presentation/ink.gd"
## Read-only browser for a pack. Previews use the same resolver as the workshop.
const Field = preload("res://presentation/field_guide.gd")
var art_open = false
var preview_leads = []
const PriceGuide = preload("res://core/price_guide.gd")
const PriceBoard = preload("res://presentation/price_board.gd")
var rates
const COLOR = {"land": Color("99d495"), "sky": Color("96dffe"), "sea": Color("69ccc9")}
const TITLE = {"land": "陆地", "sky": "空中", "sea": "海上"}
const MOTIF = {"foot": "步行", "wheel": "轮式", "track": "履带", "air": "飞行", "hull": "航行"}
var driver
var doc = preload("res://workshop/document.gd").new()
var trial = preload("res://workshop/trial.gd").new()
var pieces = preload("res://presentation/pieces.gd").new()
var figures = preload("res://presentation/battle_figures.gd").new()
var ids = [[], []]
var cursors = [0, 0]
var tab = 0
var side = 0
var from_setup = false
var targets = []
var rival = 0
var showcase
var show_time = 0.0
const LENGTH = 2.45


func _ready():
	driver = get_parent()
	init_face()


func open(page = 0, team = 0):
	rates = null
	var front = driver.front
	var pack = front.pack
	art_open = false
	preview_leads = front.leaders.duplicate()
	from_setup = front.page == "setup"
	doc.open(pack)
	ids = [[], pack.commanders.keys()]
	for domain in Catalog.DOMAINS:
		for k in pack.units:
			if pack.units[k].domain == domain:
				ids[0].append(k)
	tab = page
	side = team
	cursors[0] = clampi(cursors[0], 0, ids[0].size() - 1)
	cursors[1] = front.leaders[team]
	doc.select("maps", front.maps[front.arena] if from_setup or not pack.maps.has("fleet") else "fleet")
	pick(cursors[tab])


func selected() -> String:
	return ids[tab][cursors[tab]]


func pick(i: int):
	cursors[tab] = posmod(i, ids[tab].size())
	if tab == 0:
		doc.select("units", selected())
		var d = doc.data.units[selected()]
		targets.clear()
		for key in ids[0]:
			var value = Catalog.Pairs.base(d, key, doc.data.units[key])
			if value > 0:
				targets.append(key)
		targets.sort_custom(
			func(a, b):
				return (
					Catalog.Pairs.base(d, a, doc.data.units[a]) > Catalog.Pairs.base(d, b, doc.data.units[b])
				)
		)
		rival = 0
	else:
		doc.select("commanders", selected())
	if driver.active == self and Edition.enabled:
		score()
	queue_redraw()


func score():
	if not Edition.enabled:
		return
	if not tab:
		driver.sound.set_scene("harbor")
		return
	var hero = doc.data.commanders[selected()]
	if show_time > 0 and showcase:
		driver.sound.power_theme(hero, showcase.last.kind == "super" or Edition.ultimate(hero))
	else:
		driver.sound.set_scene(driver.sound.officer_theme(selected(), hero))


func switch(which: int):
	if Edition.enabled and tab and preview_leads:
		preview_leads[side] = cursors[1]
	art_open = false
	tab = which
	pick(cursors[tab])


func swap_team():
	side = 1 - side
	cursors[1] = preview_leads[side] if Edition.enabled else driver.front.leaders[side]
	if tab == 1:
		pick(cursors[1])


func lead_for(n: int) -> int:
	for i in ids[1].size():
		if Edition.faction(doc.data.commanders[ids[1][i]]) == n:
			return i
	return -1


func inspect_team(n: int):
	var i = lead_for(n)
	if i < 0:
		return
	var other = 1 - side
	if Edition.faction(doc.data.commanders[ids[1][preview_leads[other]]]) == n:
		preview_leads[other] = preview_leads[side]
	preview_leads[side] = i
	cursors[1] = i
	queue_redraw()


func next_team():
	for k in 5:
		var n = (Edition.teams[side] + k) % 5 + 1
		if lead_for(n) >= 0:
			inspect_team(n)
			return


func toggle_art():
	if not Edition.enabled or not tab:
		return
	art_open = not art_open
	if art_open:
		driver.sound.play("fx15")
	hitboxes.clear()
	queue_redraw()


func _columns():
	return 7 if not tab and ids[0].size() > 24 else 6


func _page_size():
	return 4 * _columns()


func toggle_prices():
	if tab:
		return
	if rates:
		rates = null
	else:
		rates = PriceGuide.new()
		rates.index_units(doc.data.units)
		rates.quote(doc.data, doc.map_id, _leaders(), side)
	hitboxes.clear()
	queue_redraw()


func price_select(key):
	pick(ids[0].find(key))


func price_action(cmd):
	match cmd:
		"pause", "back":
			toggle_prices()
		"left", "right", "up", "down", "prev", "next":
			price_select(rates.next_key(selected(), cmd))
		"threat":
			swap_team()
			rates.quote(doc.data, doc.map_id, _leaders(), side)
		"skill":
			edit()
		"accept":
			try_purchase()


func try_purchase():
	var key = selected()
	if not rates or not rates.facilities.has(key):
		driver.toast("此图开局没有可用的生产位置，可用工坊调整")
		return
	var match_copy = rates.practice(doc.data, _leaders(), side)
	var site = rates.facilities[key]
	if match_copy.s.messages or match_copy.s.turn != side or key not in match_copy.product_list(site):
		driver.toast("本局暂时无法试购该兵种")
		return
	driver.roster_demo = true
	driver.demo = true
	driver.clear_notice()
	driver.play.load_match(match_copy)
	driver.play.focus_purchase(site, key)
	driver.display(driver.play)


func turn_page(delta: int):
	var page_size = _page_size()
	var pages = ceili(ids[tab].size() / float(page_size))
	var page = posmod(int(cursors[tab] / page_size) + delta, pages)
	pick(mini(page * page_size + cursors[tab] % page_size, ids[tab].size() - 1))


func change_rival():
	if targets:
		rival = (rival + 1) % targets.size()


func _leaders():
	var basis = preview_leads if Edition.enabled else driver.front.leaders
	var result = basis.map(func(i): return ids[1][i])
	if tab == 1:
		result[side] = selected()
	return result


func demo():
	# Instant, isolated skirmish. The selected map, content pack and live save are untouched.
	driver.roster_demo = true
	driver.start_match(doc.data, doc.map_id, _leaders(), 0, driver.front.difficulty, true)


func preview():
	if targets.is_empty():
		driver.toast("没有可攻击的对象，可在工坊里设置对位")
		return false
	trial.first = side
	trial.officers = _leaders()
	if side:
		trial.officers.reverse()
	trial.target = targets[rival]
	var result = trial.resolve(doc)
	if result.error:
		driver.toast(result.error)
		return false
	driver.show_exchange(result, true)
	return true


func next_preview():
	for n in ids[0].size():
		pick(cursors[0] + 1)
		if targets and preview():
			return


func confirm():
	if tab == 0:
		preview()
	else:
		var f = driver.front
		f.leaders[side] = cursors[1]
		f.page = "setup"
		f.row = side + 3 if from_setup else 5
		f.arena = f.maps.find(doc.map_id)
		driver.display(f)


func edit():
	var group = "units" if tab == 0 else "commanders"
	driver.open_workshop()
	driver.studio.select_from_roster(doc.data, group, selected(), driver.front.custom)


## The lab uses a disposable copy with no scripted scenes or save path.
func rehearse(high: bool):
	var group = doc.data.commanders[selected()]
	if Edition.ultimate(group):
		high = false
	if high and not group.get("super_skill", ""):
		return
	var data = doc.data.duplicate()
	var m = doc.map.duplicate(true)
	m.events = []
	m.erase("routes")
	data.erase("campaigns")
	m.overrides.charge = 100
	data.maps = {doc.map_id: m}
	showcase = preload("res://core/battle.gd").new()
	showcase.begin(data, doc.map_id, _leaders(), 1)
	if side:
		showcase.execute({"kind": "end"})
	if not showcase.execute({"kind": "super" if high else "cast"}):
		driver.toast("当前场景无法发动")
		showcase = null
		return
	driver.sound.play("fx42" if showcase.last.has("impact") else "super" if high else "cast")
	show_time = LENGTH
	score()
	hitboxes.clear()
	queue_redraw()


func advance(delta):
	if show_time > 0:
		show_time = maxf(0, show_time - delta)
		if show_time <= 0:
			showcase = null
			score()


func act(cmd):
	if show_time > 0:
		showcase = null
		show_time = 0
		score()
		hitboxes.clear()
		return
	if art_open and cmd in ["back", "pause"]:
		toggle_art()
		return
	if art_open and cmd not in ["left", "right", "prev", "next", "end", "fast", "accept"]:
		return
	if rates:
		price_action(cmd)
		return
	match cmd:
		"left", "right":
			pick(cursors[tab] + (-1 if cmd == "left" else 1))
		"up", "down":
			var cols = _columns()
			var n = cursors[tab] + (-cols if cmd == "up" else cols)
			if n < 0:
				n += ceili(ids[tab].size() / float(cols)) * cols
				if n >= ids[tab].size():
					n -= cols
			elif n >= ids[tab].size():
				n = cursors[tab] % cols
			pick(n)
		"prev", "next":
			if art_open:
				pick(cursors[1] + (-1 if cmd == "prev" else 1))
			else:
				switch(1 - tab)
		"end":
			if tab == 0:
				change_rival()
			else:
				rehearse(false)
		"fast":
			if tab:
				rehearse(true)
			elif Edition.enabled:
				next_team()
		"threat":
			swap_team()
		"skill":
			edit()
		"back":
			driver.display(driver.front)
		"help":
			demo()
		"accept":
			confirm()
		"pause":
			if tab and Edition.enabled:
				toggle_art()
			elif tab:
				confirm()
			else:
				toggle_prices()


func _draw():
	if not doc.data:
		return
	hitboxes.clear()
	if Edition.enabled:
		var leaders = _leaders()
		uniforms(doc.data.commanders[leaders[0]], doc.data.commanders[leaders[1]])
	background()
	if rates:
		PriceBoard.paint(self)
		return
	box(0, 0, 1280, 96, INK)
	box(0, 94, 1280, 3, TEAMS[side])
	draw_texture_rect(
		Edition.flag(Edition.teams[side]) if Edition.enabled else CREST, Rect2(33, 20, 55, 55), false
	)
	txt(105, 46, "群岛图鉴", 32, CREAM, 1)
	button(253, 23, 128, 49, "兵种   %02d" % ids[0].size(), "units", switch.bind(0), tab == 0, GOLD, 21)
	button(390, 23, 157, 49, "指挥官   %02d" % ids[1].size(), "leaders", switch.bind(1), tab == 1, GOLD, 21)
	button(556, 26, 102, 44, "核对  " + key_text("C"), "checklist", driver.show_inventory, false, AQUA, 17)
	button(666, 26, 101, 44, "音乐  " + key_text("V"), "mixer", driver.show_mixer, false, AQUA, 17)
	button(
		777, 26, 166, 44, FACTIONS[side] + "方    " + key_text("F"), "swap", swap_team, false, TEAMS[side], 18
	)
	button(957, 26, 139, 44, "工坊  " + key_text("R"), "edit", edit, false, GOLD, 18)
	button(1110, 26, 139, 44, "返回  " + key_text("Esc"), "back", act.bind("back"), false, GOLD, 18)
	var cols = _columns()
	var page_size = _page_size()
	var pitch = 110 if cols == 7 else 129
	var tile_w = pitch - 10
	var page = int(cursors[tab] / page_size)
	var start = page * page_size
	var count = ids[tab].size()
	for k in range(start, mini(start + page_size, count)):
		var slot = k - start
		var x = 32 + slot % cols * pitch
		var y = 120 + int(slot / cols) * 132
		var key = ids[tab][k]
		var focus = k == cursors[tab]
		var id = "entry" + str(k)
		var edge = GOLD if focus else CREAM if id == hot else EDGE
		var fill = GOLD if focus else LIFT if id == hot else PANEL
		card(x, y, tile_w, 122, fill, edge, false, 7)
		var row = doc.data.units[key] if not tab else doc.data.commanders[key]
		if tab == 0:
			var color = COLOR[row.domain]
			var paper = color if not focus else CREAM
			card(x + 4, y + 4, tile_w - 8, 68, paper, paper, false, 5)
			for n in 5:
				box(x + 6 + n * 5, y + 47 + n * 4, tile_w - 12 - n * 5, 4, paper.darkened(0.035 + n * 0.012))
			var frame = int(tick * 3.2) % 2 if focus else -1 if Edition.enabled else 0
			draw_texture_rect(
				pieces.for_unit(row, side, frame), Rect2(x + (tile_w - 64) / 2, y + 6, 64, 64), false
			)
			txt(x + 7, y + 14, "%02d" % (k + 1), 12, INK, 2)
			txt(x + tile_w / 2, y + 85, row.name, 16, INK if focus else WHITE, 1, 1, tile_w - 8)
			txt(x + tile_w / 2, y + 107, "%d 金" % row.price, 16, INK if focus else GOLD, 1, 1, tile_w - 8)
		else:
			face(x + 17, y + 5, 85, row, edge if focus else INK)
			if Edition.enabled:
				draw_texture_rect(Edition.flag(Edition.faction(row)), Rect2(x + 1, y + 64, 29, 29), false)
			for team in 2:
				if k == driver.front.leaders[team]:
					var dx = x + 1 + team * 94
					card(dx, y + 4, 24, 24, DEEP[team], TEAMS[team], false, 4)
					txt(
						dx + 12,
						y + 16,
						str(team + 1) if Edition.enabled else ["蓝", "红"][team],
						14,
						WHITE,
						1,
						1
					)
			txt(x + 59, y + 104, row.name, 17, INK if focus else WHITE, 1, 1, 110)
		hotspot(Rect2(x, y, tile_w, 122), id, pick.bind(k))
	if Edition.enabled and count - start <= 19:
		if tab:
			Field.flag_label(self, doc.data.commanders[selected()])
		else:
			Field.divisions(self)
	if not tab and count == 26:
		card(582, 516, 210, 122, BASE, EDGE, false)
		txt(687, 543, "查价与试购", 18, CREAM, 1, 1)
		button(595, 568, 184, 50, "价目表   " + key_text("P"), "prices", toggle_prices, true, GOLD, 19)
	if tab == 1 and count - start <= page_size - 2:
		card(548, 516, 248, 122, BASE, EDGE, false)
		txt(672, 541, "技能试演", 18, CREAM, 1, 1)
		var single = Edition.ultimate(doc.data.commanders[selected()])
		if single:
			button(
				559,
				568,
				224,
				48,
				"终极技   " + key_text("E"),
				"watch-normal",
				rehearse.bind(false),
				false,
				GOLD,
				17
			)
		else:
			_dual_buttons()
	card(829, 120, 417, 597, PANEL, EDGE, true, 9)
	if tab == 0:
		_unit(doc.data.units[selected()])
	else:
		_officer(doc.data.commanders[selected()])
	_footer(count, page_size, page)


func _dual_buttons():
	button(559, 568, 104, 48, "普通 " + key_text("E"), "watch-normal", rehearse.bind(false), false, AQUA, 17)
	button(
		678,
		568,
		105,
		48,
		"超级 " + key_text("Z"),
		"watch-upper",
		rehearse.bind(true),
		false,
		GOLD,
		17,
		not doc.data.commanders[selected()].get("super_skill", "").is_empty()
	)


func _footer(count, page_size, page):
	if tab == 0 and count != 26:
		button(32, 658, 159, 55, "价目表  " + key_text("P"), "prices", toggle_prices, false, GOLD, 18)
	if count > page_size:
		button(198, 658, 52, 55, "‹", "pgPrev", turn_page.bind(-1), false, GOLD, 26)
		txt(290, 685, "%d / %d" % [page + 1, ceili(float(count) / page_size)], 18, CREAM, 1, 1, 67)
		button(330, 658, 52, 55, "›", "pgNext", turn_page.bind(1), false, GOLD, 26)
	elif not tab and count == 26:
		var x = 35
		for d in Catalog.DOMAINS:
			var number = ids[0].filter(func(i): return doc.data.units[i].domain == d).size()
			box(x, 680, 12, 12, COLOR[d])
			txt(x + 22, 686, "%s %d" % [TITLE[d], number], 17, CREAM, 1)
			x += 110
	elif tab:
		var active = _leaders()
		for t in 2:
			var c = doc.data.commanders[active[t]]
			face(35 + t * 176, 662, 46, c, TEAMS[t])
			txt(94 + t * 176, 685, c.name, 18, TEAMS[t], 1, 0, 110)
	button(399, 660, 397, 53, "试玩   " + doc.map.name + "   " + key_text("H"), "demo", demo, false, AQUA, 20)
	hints(
		[
			["方向键" if not pad else "十字键", "移动"],
			["Tab", "切换图鉴"],
			["Enter", "查看交锋" if tab == 0 else "选用"],
			["F", "换阵营"],
			["P", "价目表"] if tab == 0 else (["P", "立绘"] if Edition.enabled else ["R", "编辑"]),
			["Esc", "返回"]
		]
	)

	if art_open:
		Field.full(self, doc.data.commanders[selected()])
	if show_time > 0 and showcase:
		hitboxes.clear()
		preload("res://presentation/command_burst.gd").paint(
			self, showcase, showcase.last, 1.0 - show_time / LENGTH, true
		)


func _unit(d):
	var tone = COLOR[d.domain]
	card(849, 140, 377, 146, BASE, INK, false, 7)
	for i in 6:
		box(858 + i * 6, 255 + i * 4, 155 - i * 6, 3, Color(0.3, 0.65, 0.8, 0.07 + i * 0.015))
	var frame = [0, 1, 0, 3][int(tick * 2.4) % 4]
	draw_texture_rect(
		Field.showcase(self, d) if Edition.enabled else figures.frame(d, side, frame, pieces),
		Rect2(853, 139, 145, 145),
		false
	)
	txt(1007, 174, d.name, 24, CREAM, 1, 0, 208)
	txt(
		1007,
		214,
		"%s  /  %s" % [d.get("reference", TITLE[d.domain]), MOTIF[d.move_type]],
		18,
		tone,
		1,
		0,
		205
	)
	txt(1007, 252, "基础价  %d 金" % d.price, 20, GOLD, 1, 0, 211)
	var items = [
		["机动", str(int(d.speed))],
		["射程", "%d–%d" % [d.min, d.max]],
		["威力", str(int(d.power))],
		["防护", str(int(d.defense))],
		["占领", str(int(d.capture))],
		["修复", str(int(d.heal))]
	]
	for i in items.size():
		var x = 854 + i % 3 * 125
		var y = 319 + int(i / 3) * 43
		txt(x, y, items[i][0], 16, DIM, 1)
		txt(x + 104, y, items[i][1], 21, WHITE, 2, 2)
	var tags = []
	if d.get("berths", 0) > 0:
		tags.append("搭载 %d 队%s" % [d.berths, "步兵或装甲" if d.get("freight", false) else "步兵"])
	if d.get("dive", false):
		tags.append("可潜航")
	if d.get("sonar", false):
		tags.append("水下探测")
	if d.amphibious:
		tags.append("两栖")
	tags.append("移动后可攻击" if d.mobile else "原地攻击")
	txt(855, 409, "  ·  ".join(tags), 17, AQUA, 1, 0, 368)
	line(852, 439, 1222, 439, EDGE, 2)
	txt(855, 471, "交锋对象", 18, CREAM, 1)
	if targets:
		var target = targets[rival]
		var enemy = doc.data.units[target]
		button(1069, 454, 151, 36, "更换   " + key_text("E"), "cycle", change_rival, false, GOLD, 16)
		draw_texture_rect(pieces.for_unit(enemy, 1 - side), Rect2(851, 505, 88, 88), false)
		txt(954, 528, enemy.name, 20, TEAMS[1 - side], 1, 0, 258)
		txt(954, 565, "基础伤害    " + Catalog.Pairs.label(Catalog.Pairs.base(d, target, enemy)), 19, WHITE, 1)
		txt(855, 612, "兵力、地形与指挥官会影响实际损失", 16, DIM, 0, 0, 363)
	else:
		txt(855, 535, "该兵种没有可攻击的对象", 18, DIM)
	button(
		850,
		642,
		374,
		53,
		"观看交锋    " + key_text("Enter"),
		"confirm",
		confirm,
		true,
		GOLD,
		21,
		not targets.is_empty()
	)


func _classic_profile(c):
	face(854, 146, 135, c, TEAMS[side])
	txt(1012, 174, c.name, 29, CREAM, 1, 0, 208)
	txt(1012, 220, c.title, 19, TEAMS[side], 1, 0, 208)
	txt(1012, 263, FACTIONS[side] + "方候选", 17, DIM, 1)
	txt(854, 317, "常驻    " + Catalog.specialty(c), 18, AQUA, 1, 0, 360)
	for i in 2:
		var power = doc.data.skills.get(c.skill if not i else c.get("super_skill", ""), {})
		var y = 349 + 139 * i
		card(849, y, 377, 130, BASE, CREAM if hot == "watch" + str(i) else INK, false)
		if not power:
			txt(875, y + 62, "尚未配置超级技", 17, DIM)
			continue
		var tone = GOLD if i else AQUA
		tag(863, y + 13, ("超级技 " if i else "普通技 ") + key_text("Z" if i else "E"), tone, 93)
		txt(967, y + 27, power.name, 19, CREAM, 1, 0, 158)
		hotspot(Rect2(849, y, 377, 130), "watch" + str(i), rehearse.bind(bool(i)))
		txt(1211, y + 27, "%d 能量" % power.cost, 16, tone, 1, 2)
		lines(865, y + 62, power.desc, 342, 17, WHITE, 24, 3)


func _officer(c):
	if Edition.enabled:
		Field.officer(self, c)
	else:
		_classic_profile(c)
	button(
		850,
		642,
		374,
		53,
		"选为" + FACTIONS[side] + "指挥官    " + key_text("Enter"),
		"confirm",
		confirm,
		true,
		GOLD,
		20
	)
