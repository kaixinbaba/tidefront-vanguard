extends "res://presentation/ink.gd"
const Chart = preload("res://presentation/chart.gd")
const NEW_ORDER = [0, 6, 1, 4, 2, 7, 3, 5]
const MODES = ["单人对战 AI", "本地双人", "AI 观战"]
const LEVELS = ["见习", "标准", "老练"]
var driver
var chart = Chart.new()
var selection = 0
var row = 5
var page = "home"
var custom = false
var arena = 0
var mode = 0
var difficulty = 1
var leaders = [0, 1]
var pack = {}
var maps = []
var officers = []
var warning = false


func _ready():
	driver = get_parent()
	init_face()
	switch_pack(not driver.custom.is_empty())


func switch_pack(want_custom):
	custom = want_custom and not driver.custom.is_empty()
	pack = driver.custom if custom else driver.stock
	maps = pack.maps.keys()
	officers = pack.commanders.keys()
	arena = 0
	leaders = [
		0,
		(
			5
			if Edition.enabled and pack.get("edition") == "vanguard" and officers.size() > 5
			else 1 % officers.size()
		)
	]
	chart.tiles.cache.clear()


func setup_for(key):
	switch_pack(true)
	arena = maxi(0, maps.find(key))
	page = "setup"
	row = 5


func _draw():
	hitboxes.clear()
	uniforms(pack.commanders[officers[leaders[0]]], pack.commanders[officers[leaders[1]]])
	if page == "home":
		_home()
	else:
		_setup()
	if warning:
		dim()
		card(346, 263, 588, 274, PANEL, GOLD)
		txt(640, 320, "开始新的战局？", 30, CREAM, 1, 1)
		txt(640, 376, "当前自动存档会被替换，工坊内容不受影响。", 19, DIM, 0, 1)
		button(384, 437, 236, 62, "返回", "no", respond.bind(false))
		button(660, 437, 236, 62, "确认出击", "yes", respond.bind(true), true)


func _home():
	if Edition.enabled:
		_vanguard()
		return
	draw_texture_rect(COAST, Rect2(-141, 0, 1422, 800), false)
	# Taper the navy field into the open water, leaving the coast unobscured.
	for i in 80:
		box(i * 9, 0, 9, 800, Color(0.012, 0.087, 0.184, 0.49 * pow(1.0 - i / 80.0, 1.55)))
	box(0, 0, 1280, 7, GOLD)
	draw_texture_rect(CREST, Rect2(65, 66, 68, 68), false)
	txt(147, 86, "群 岛 通 信 局", 19, WHITE, 1, 0, 350, 3)
	txt(147, 116, "ARCHIPELAGO   •   07", 18, CREAM, 2, 0, 370, 3)
	var letters = ["群", "岛", "战", "棋"] if OS.has_feature("roster_preview") else ["潮", "汐", "战", "线"]
	for i in 4:
		var x = 61 + i * 98
		var y = 204 - 3 * i
		txt(x + 3, y + 7, letters[i], 99, INK, 1, 0, 0, 14)
		txt(x, y, letters[i], 99, CREAM if i < 2 else GOLD, 1, 0, 0, 7)
	draw_colored_polygon(
		PackedVector2Array([Vector2(68, 275), Vector2(456, 263), Vector2(442, 301), Vector2(56, 312)]), INK
	)
	txt(253, 288, "T I D E F R O N T     T A C T I C S", 23, CREAM, 2, 1)
	var items = ["出击准备", "继续战局", "创作工坊", "作战手册", "群岛图鉴", "退出游戏"]
	for i in items.size():
		var chosen = i == selection or hot == "home" + str(i)
		var y = 355 + i * 61
		var x = 72 if not chosen else 83
		var allowed = i != 1 or driver.has_save
		var text_color = INK if chosen else (WHITE if allowed else DIM.darkened(0.24))
		var fill = GOLD if chosen else Color("10283eee")
		card(x, y, 334, 56, fill, CREAM if chosen else Color("5082a2"), true, 6)
		if chosen:
			var dx = roundi(sin(tick * 5) * 3)
			draw_colored_polygon(
				PackedVector2Array(
					[Vector2(x - 26 + dx, y + 15), Vector2(x - 9 + dx, y + 28), Vector2(x - 26 + dx, y + 41)]
				),
				GOLD
			)
		txt(x + 28, y + 28, items[i], 23, text_color, 1)
		txt(
			x + 310,
			y + 28,
			["PLAY", "RESUME" if allowed else "暂无存档", "STUDIO", "GUIDE", "ROSTER", "QUIT"][i],
			16,
			text_color,
			2,
			2
		)
		hotspot(Rect2(x, y, 334, 56), "home" + str(i), _home_select.bind(i))
	card(60, 731, 390, 43, Color("071c34da"), Color.TRANSPARENT, false, 6)
	txt(
		78,
		752,
		"方向键  选择      A  确认      B  返回" if pad else "↑ ↓   选择      Enter   确认      Esc   返回",
		17,
		WHITE
	)
	card(1111, 736, 132, 36, Color("10273ad4"), Color.TRANSPARENT, false, 4)
	txt(
		1177,
		754,
		"v" + ProjectSettings.get_setting("application/config/version", "") + "  /  单机版",
		15,
		CREAM,
		1,
		1
	)
	card(466, 558, 390, 139, Color("0b2138ed"), AQUA, true, 9)
	txt(489, 587, "岛屿战役", 24, CREAM, 1)
	txt(834, 589, "CAMPAIGN", 16, AQUA, 2, 2)
	txt(489, 617, "编排关卡 · 自选阵容 · 独立进度", 16, WHITE)
	button(487, 638, 348, 44, "进入战役室     " + key_text("F"), "campaign", driver.show_campaigns, true, AQUA, 19)
	button(975, 32, 128, 40, "音乐室  " + key_text("V"), "mixer", driver.show_mixer, false, AQUA, 16)
	button(1115, 32, 128, 40, driver.audio_name(), "audio", driver.cycle_audio, false, GOLD, 15)


func _home_select(i):
	selection = i
	match i:
		0:
			page = "setup"
			row = 5
			if Edition.enabled:
				driver.sound.set_scene(Edition.tune(2))
				driver.sound.play("fx02")
		1:
			driver.resume_match()
		2:
			driver.open_workshop()
		3:
			driver.show_guide()
		4:
			driver.show_roster()
		5:
			if OS.has_feature("web") and driver.notices.available():
				driver.show_notices()
			else:
				driver.request_quit()
		6:
			driver.show_campaigns()
		7:
			driver.show_mixer()


func _setup():
	background()
	header("出击准备", "选择战场与双方指挥官")
	button(906, 27, 183, 48, "选指挥官  " + key_text("R"), "gallery", _officer_grid, false, AQUA, 18)
	button(1107, 27, 137, 48, "返回  " + key_text("Esc"), "return", go_back, false, GOLD, 18)
	var m = pack.maps[maps[arena]]
	card(36, 115, 683, 601, PANEL)
	txt(61, 154, m.name, 30, CREAM, 1, 0, 400)
	txt(694, 155, "%d × %d   /   %s" % [m.w, m.h, Catalog.word(m.weather)], 18, AQUA, 1, 2)
	card(58, 190, 638, 372, INK, EDGE, false)
	chart.fit(m, Rect2(69, 202, 616, 348))
	chart.ground(self, pack, m, m.owners, tick, false)
	chart.army(self, pack, m.units, tick, -1, true)
	lines(61, 597, m.desc, 625, 18, WHITE, 27, 2)
	var rules = pack.rules.duplicate()
	rules.merge(m.overrides, true)
	txt(
		62,
		669,
		"上限 %d 天    初始 %d 金    %s" % [rules.days, rules.start, "允许生产" if rules.recruit else "固定阵容"],
		18,
		DIM,
		0,
		0,
		600
	)
	if rules.goal > 0:
		tag(553, 655, "信号目标 %d" % rules.goal, GOLD, 137)
	card(744, 115, 500, 601, PANEL)
	var options = [m.name, MODES[mode], LEVELS[difficulty] if mode != 1 else "本地同屏"]
	for i in 3:
		var y = 143 + i * 63
		txt(768, y + 23, ["地图", "对战", "难度"][i], 19, DIM, 1)
		var disabled = i == 2 and mode == 1
		var active = i == row
		button(840, y, 46, 46, "‹", "less" + str(i), adjust.bind(i, -1), active, GOLD, 28, not disabled)
		button(1170, y, 46, 46, "›", "more" + str(i), adjust.bind(i, 1), active, GOLD, 28, not disabled)
		txt(1029, y + 23, options[i], 21, GOLD if active else WHITE, 1, 1, 265)
		hotspot(Rect2(893, y, 266, 46), "sel" + str(i), adjust.bind(i, 1))
	for team in 2:
		var y = 341 + team * 113
		var selected = row == team + 3
		var c = pack.commanders[officers[leaders[team]]]
		var skill = pack.skills[c.skill]
		card(766, y, 454, 100, BASE, GOLD if selected else DEEP[team], false)
		face(780, y + 12, 76, c, TEAMS[team])
		if Edition.enabled:
			draw_texture_rect(Edition.flag(Edition.teams[team]), Rect2(829, y + 65, 34, 34), false)
		txt(871, y + 22, FACTIONS[team] + "  /  " + c.name, 20, TEAMS[team], 1, 0, 246)
		var high = pack.skills.get(c.get("super_skill", ""), {})
		var label = skill.name + " " + str(int(skill.cost))
		if high:
			label += " / " + high.name + " " + str(int(high.cost))
		txt(871, y + 51, label, 16, CREAM, 1, 0, 243)
		var different = Edition.enabled and Edition.faction(c) != Edition.teams[team]
		txt(871, y + 77, "同军团交锋，使用" + FACTIONS[team] + "配色" if different else _trait(c), 16, DIM, 0, 0, 247)
		button(1122, y + 27, 40, 44, "‹", "prev" + str(team), adjust.bind(team + 3, -1), selected, GOLD, 24)
		button(1169, y + 27, 40, 44, "›", "next" + str(team), adjust.bind(team + 3, 1), selected, GOLD, 24)
		hotspot(Rect2(775, y + 3, 337, 92), "cmd" + str(team), driver.show_roster.bind(1, team))
	button(
		768,
		578,
		452,
		40,
		"内容包   /   " + (pack.name if custom or Edition.enabled else "内置群岛"),
		"pack",
		adjust.bind(6, 1),
		row == 6,
		AQUA,
		17,
		not driver.custom.is_empty()
	)
	button(768, 634, 452, 61, "开始对战   ▶", "start", deploy, row == 5, GOLD, 24)
	hints([["↑ ↓", "选择设置"], ["← →", "更改"], ["Enter", "确认"], ["H", "手册"], ["Esc", "返回"]])


func _trait(c) -> String:
	return Catalog.specialty(c)


func _officer_grid():
	driver.show_roster(1, 1 if row == 4 else 0)


func adjust(i, delta):
	row = i
	match i:
		0:
			arena = posmod(arena + delta, maps.size())
		1:
			mode = posmod(mode + delta, 3)
		2:
			if mode != 1:
				difficulty = posmod(difficulty + delta, 3)
		3, 4:
			leaders[i - 3] = posmod(leaders[i - 3] + delta, officers.size())
		6:
			switch_pack(not custom)


func go_back():
	page = "home"
	if Edition.enabled:
		driver.sound.set_scene("harbor")


func deploy():
	if driver.has_save:
		warning = true
	else:
		respond(true)


func respond(yes):
	warning = false
	if yes:
		driver.start_match(pack, maps[arena], [officers[leaders[0]], officers[leaders[1]]], mode, difficulty)


func act(cmd):
	if warning:
		if cmd in ["accept", "back"]:
			respond(cmd == "accept")
		return
	if cmd == "help":
		driver.show_guide()
		return
	if cmd == "skill":
		if page == "home":
			driver.show_roster()
		else:
			_officer_grid()
		return
	if page == "home":
		match cmd:
			"threat":
				driver.show_campaigns()
			"fast":
				if driver.notices.available():
					driver.show_notices()
			"up", "prev":
				selection = (
					NEW_ORDER[posmod(NEW_ORDER.find(selection) - 1, 8)]
					if Edition.enabled
					else posmod(selection - 1, 6)
				)
			"down", "next":
				selection = (
					NEW_ORDER[(NEW_ORDER.find(selection) + 1) % 8] if Edition.enabled else (selection + 1) % 6
				)
			"accept", "pause":
				_home_select(selection)
			"back":
				selection = 5
		return
	var sequence = [0, 1]
	if mode != 1:
		sequence.append(2)
	sequence.append_array([3, 4])
	if not driver.custom.is_empty():
		sequence.append(6)
	sequence.append(5)
	match cmd:
		"up", "prev":
			row = sequence[posmod(sequence.find(row) - 1, sequence.size())]
		"down", "next":
			row = sequence[(sequence.find(row) + 1) % sequence.size()]
		"left", "right":
			if row != 5:
				adjust(row, 1 if cmd == "right" else -1)
		"accept":
			if row == 5:
				deploy()
			else:
				adjust(row, 1)
		"pause":
			deploy()
		"back":
			go_back()


func _ribbon(x, y, w, h, c, slant = 13):
	draw_colored_polygon(
		PackedVector2Array(
			[Vector2(x + slant, y), Vector2(x + w, y), Vector2(x + w - slant, y + h), Vector2(x, y + h)]
		),
		c
	)


func _vanguard():
	draw_texture_rect(COAST, Rect2(0, -27, 1280, 854), false)
	for i in 56:
		var t = i / 55.0
		box(627 + 12 * i, 0, 12, 800, Color(0.03, 0.085, 0.18, 0.80 * pow(t, .72)))
		box(0, 800 - 3 * i, 1280, 3, Color(0.03, 0.085, 0.18, 0.88 * pow(1.0 - t, 1.6)))
	var navy = Color("0a2344")
	var sun = Color("ffca34")
	var coral = Color("f65130")
	var paper = Color("fff6d4")
	# The supplied background is kept readable on the left, including the central crew.
	_ribbon(47, 52, 319, 36, navy)
	_ribbon(51, 55, 32, 30, coral, 8)
	txt(92, 70, "T I D E F R O N T   /   T A C T I C S", 18, paper, 2)
	for i in 4:
		var x = 43 + 103 * i
		var y = 150 - 3 * i
		var ch = "群岛战棋"[i]
		txt(x + 3, y + 8, ch, 106, Color("983a29"), 1, 0, 0, 15)
		txt(x, y, ch, 106, paper if i < 2 else sun, 1, 0, 0, 10)
	_ribbon(39, 216, 345, 52, navy)
	_ribbon(43, 219, 336, 44, coral)
	txt(206, 241, "破  晓  前  线", 29, paper, 1, 1, 255, 2)
	for i in 3:
		_ribbon(382 + 19 * i, 219, 23, 44, sun, 13)
	var labels = ["出击准备", "继续战局", "创作工坊", "作战手册", "部队图鉴", "退出游戏", "战役模式", "音乐与音效"]
	var small = [
		"对战  /  AI",
		"读取进度" if driver.has_save else "暂无存档",
		"EDITOR",
		"GUIDE",
		"ROSTER",
		"EXIT",
		"CAMPAIGN",
		"SOUND"
	]
	if OS.has_feature("web") and driver.notices.available():
		labels[5] = "制作与许可"
		small[5] = "CREDITS"
	var start = 156
	var current = selection
	for id in NEW_ORDER:
		if hot == "home" + str(id):
			current = id
	card(848, 45, 378, 59, Color("071d36e6"), Color("78bdde"), false, 5)
	for n in 5:
		draw_texture_rect(Edition.flag(n + 1), Rect2(860 + 49 * n, 55, 39, 39), false)
	txt(1208, 76, "v" + ProjectSettings.get_setting("application/config/version", ""), 20, CREAM, 2, 2)
	txt(862, 131, "行 动 选 择", 18, WHITE, 1, 0, 190, 3)
	txt(1215, 131, "%02d    /    08" % (NEW_ORDER.find(current) + 1), 19, sun, 2, 2, 145, 3)
	for i in NEW_ORDER.size():
		var id = NEW_ORDER[i]
		var selected = current == id
		var disabled = id == 1 and not driver.has_save
		var x = 822 if selected else 846
		var y = start + i * 65
		var w = 411 if selected else 387
		var color = navy if selected else (Color("9fafbe") if disabled else WHITE)
		_ribbon(x, y + 4, w, 56, Color("041326cf"))
		_ribbon(x, y, w, 56, paper if selected else Color("5385a4"))
		_ribbon(x + 3, y + 2, w - 6, 52, sun if selected else Color("0b2544f7"))
		_ribbon(x + 12, y + 8, 37, 40, coral if selected else Color("17466a"), 9)
		txt(x + 30, y + 28, "%02d" % (i + 1), 17, WHITE, 2, 1)
		txt(x + 63, y + 28, labels[id], 25, color, 1)
		txt(x + w - 34, y + 28, small[id], 16, color if selected or disabled else Color("a7cced"), 1, 2, 137)
		if selected:
			var arrow = x - 25 + roundi(sin(tick * 6) * 4)
			draw_colored_polygon(
				PackedVector2Array(
					[Vector2(arrow, y + 13), Vector2(arrow + 21, y + 28), Vector2(arrow, y + 43)]
				),
				sun
			)
		hotspot(Rect2(x + 6, y, w - 12, 56), "home" + str(id), _home_select.bind(id))
	_ribbon(32, 705, 574, 60, Color("071d36eb"))
	txt(
		63,
		736,
		"十字键   选择       A    确认       B    返回" if pad else "↑ ↓    选择       Enter    确认       Esc    返回",
		19,
		WHITE,
		1
	)
	if driver.notices.available() and not OS.has_feature("web"):
		var label = "制作与许可" if OS.has_feature("mobile") else "制作与许可  L"
		if pad:
			label = "制作与许可  LT"
		button(638, 710, 181, 50, label, "legal", driver.show_notices, false, GOLD, 17)
	button(840, 710, 184, 50, "阵容  " + key_text("R"), "gallery", driver.show_roster, false, AQUA, 18)
	button(1039, 710, 180, 50, driver.audio_name(), "audio", driver.cycle_audio, false, sun, 17)
