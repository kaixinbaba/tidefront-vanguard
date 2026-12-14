extends "res://presentation/ink.gd"
const Routes = preload("res://core/campaign.gd")
const Front = preload("res://presentation/front.gd")
const PanelView = preload("res://presentation/route_panel.gd")
var panel = PanelView.new()
var sea = preload("res://presentation/sea_chart.gd").new()
var atlas = false
var journals = []
var edition = ""
var driver
var pack = {}
var tours = []
var index = 0
var chapter = ""
var picks = []
var row = 6
var slot = 0
var slots = []
var mode = 0
var difficulty = 1
var warning = false
var confirm = false


func _ready():
	driver = get_parent()
	init_face()


func open(id = "", local = false):
	warning = false
	atlas = false
	slots.clear()
	journals.clear()
	for i in Routes.SLOTS:
		var entry = {"summary": "", "course": {}, "content_id": ""} if driver.qa else Record.slot_info(i)
		slots.append(entry.summary)
		journals.append(entry)
	if not id and not tours and not driver.qa:
		# Reopening after a restart should point at the most recently played slot.
		var newest = 0
		for i in Routes.SLOTS:
			if not slots[i]:
				continue
			var path = Routes.path(i)
			if not FileAccess.file_exists(path):
				path += ".bak"
			var stamp = FileAccess.get_modified_time(path)
			if stamp > newest:
				newest = stamp
				slot = i
		var info = journals[slot]
		if info.course is Dictionary and info.course.get("id") is String:
			id = info.course.id
			if info.course.get("local") is bool:
				local = info.course.local
			else:
				local = id not in driver.stock.campaigns or (driver.custom and JSON.stringify(driver.custom, "", false).sha256_text() == info.content_id)
			var stored = info.course.get("picks")
			if stored is Array and stored.size() == 2 and stored[0] is String and stored[1] is String:
				picks = stored.duplicate()
	if not id and tours:
		id = tours[index].key
		local = tours[index].local
	tours.clear()
	index = 0
	for source in [true, false]:
		var data = driver.custom if source else driver.stock
		for key in data.get("campaigns", {}):
			if key == id and local == source:
				index = tours.size()
			tours.append({"local": source, "key": key})
	_load()
	var known = _visited()
	if known:
		_visit(known.back())
	row = 7 if slots[slot] else 6


func _load():
	pack = driver.custom if tours[index].local else driver.stock
	var ids = pack.commanders.keys()
	if picks.size() != 2 or picks[0] not in ids or picks[1] not in ids:
		picks = [
			ids[0],
			ids[
				5
				if Edition.enabled and pack.get("edition") == "vanguard" and ids.size() > 5
				else 1 % ids.size()
			]
		]
	panel.reset()
	edition = JSON.stringify(pack, "", false).sha256_text()
	_visit(_tour().entry)


func _visited() -> Array:
	var info = journals[slot]
	var run = info.course
	if info.content_id != edition or not run is Dictionary or run.get("slot") != slot:
		return []
	if run.get("id") != tours[index].key or not run.get("trail") is Array or run.trail.size() > Routes.HISTORY:
		return []
	for id in run.trail:
		if not id is String or not id in _tour().stages:
			return []
	return run.trail


func toggle_map():
	atlas = not atlas
	if atlas:
		sea.setup(_tour(), chapter, _visited())
	queue_redraw()


func practice():
	var run = Routes.start(tours[index].key, picks, slot, chapter, tours[index].local)
	driver.rehearsal = true
	driver.begin_chapter(pack, run, mode, difficulty, true)
	driver.toast("航线图练习 · 不写入存档")


func _tour():
	return pack.campaigns[tours[index].key]


func _visit(key):
	chapter = key
	queue_redraw()


func _move(by):
	var keys = Routes.ordered(_tour())
	_visit(keys[posmod(keys.find(chapter) + by, keys.size())])


func _adjust(field, by):
	row = field
	match field:
		0:
			index = posmod(index + by, tours.size())
			_load()
		1:
			mode = posmod(mode + by, Front.MODES.size())
		2:
			difficulty = posmod(difficulty + by, Front.LEVELS.size())
		3, 4:
			var ids = pack.commanders.keys()
			var side = field - 3
			picks[side] = ids[posmod(ids.find(picks[side]) + by, ids.size())]
		5:
			slot = posmod(slot + by, Routes.SLOTS)
			var known = _visited()
			_visit(known.back() if known else _tour().entry)
	queue_redraw()


func _new_game():
	if slots[slot]:
		warning = true
		confirm = false
		queue_redraw()
		return
	_respond(true)


func _respond(yes):
	warning = false
	if yes:
		var run = Routes.start(tours[index].key, picks, slot, _tour().entry, tours[index].local)
		driver.begin_chapter(pack, run, mode, difficulty)
	else:
		queue_redraw()


func _continue_game():
	if slots[slot]:
		driver.resume_campaign(slot)
	else:
		driver.toast("本存档为空，可从起点开始战役")


func _edit():
	var id = tours[index].key
	driver.edit_campaigns(id)
	if not tours[index].local and driver.custom:
		driver.studio.feedback("已保留本地工坊草稿。可在「内容包」中切换至内置群岛。", false)


func _back():
	driver.front.page = "home"
	driver.display(driver.front)


func act(cmd):
	if atlas:
		match cmd:
			"accept", "back", "help":
				toggle_map()
			"threat":
				practice()
			"left", "right", "up", "down", "prev", "next":
				sea.move(self, cmd)
		return
	if warning:
		match cmd:
			"back":
				_respond(false)
			"left", "right", "up", "down":
				confirm = not confirm
			"accept":
				_respond(confirm)
		return
	match cmd:
		"back":
			_back()
		"prev", "next":
			_move(1 if cmd == "next" else -1)
		"skill":
			_edit()
		"help":
			toggle_map()
		"threat":
			_continue_game()
		"up", "down":
			var by = 1 if cmd == "down" else -1
			row = posmod(row + by, 8)
			if row == 7 and not slots[slot]:
				row = posmod(row + by, 8)
		"left", "right":
			if row < 6:
				_adjust(row, 1 if cmd == "right" else -1)
			elif slots[slot]:
				row = 13 - row
		"accept":
			if row == 6:
				_new_game()
			elif row == 7:
				_continue_game()
			else:
				_adjust(row, 1)
		"pause":
			_new_game()


func _draw():
	hitboxes.clear()
	if not tours:
		return
	background()
	if atlas:
		sea.draw(self)
		return
	header("岛屿战役", "挑选一条航线，带领你的队伍完成旅程")
	button(671, 27, 171, 48, "航线图    " + key_text("H"), "atlas", toggle_map, false, BLUE, 18)
	button(861, 27, 221, 48, "战役编排    " + key_text("R"), "workshop", _edit, false, AQUA, 18)
	button(1103, 27, 142, 48, "返回    " + key_text("Esc"), "back", _back, false, GOLD, 18)
	card(36, 111, 664, 613)
	panel.draw(self, pack, _tour(), chapter, picks, 36, _visit)
	card(720, 111, 524, 613)
	txt(746, 146, "出航设置", 24, CREAM, 1)
	tag(1105, 131, "我的工坊" if tours[index].local else "内置群岛", AQUA, 112)
	var values = [
		_tour().name,
		Front.MODES[mode],
		Front.LEVELS[difficulty],
		pack.commanders[picks[0]].name,
		pack.commanders[picks[1]].name,
		"存档  %d / 3" % (slot + 1)
	]
	for i in values.size():
		var y = 178 + 54 * i + (45 if i == 5 else 0)
		var chosen = row == i
		txt(
			747,
			y + 21,
			["战役", "对战模式", "AI 难度", Edition.ui("蓝方默认"), Edition.ui("红方默认"), "战役进度"][i],
			18,
			GOLD if chosen else DIM,
			1
		)
		button(863, y, 43, 42, "‹", "dec" + str(i), _adjust.bind(i, -1), false, GOLD, 26)
		button(914, y, 253, 42, values[i], "val" + str(i), _adjust.bind(i, 1), chosen, GOLD, 18)
		button(1175, y, 43, 42, "›", "inc" + str(i), _adjust.bind(i, 1), false, GOLD, 26)
	txt(748, 461, "各关可指定指挥官，其余关卡沿用这里的选择。", 16, DIM)
	line(747, 484, 1218, 484)
	var summary = slots[slot] if slots[slot] else "空白存档  ·  与单局进度分开保存"
	if slots[slot] and not _visited():
		summary = "独立进度  ·  " + summary
	txt(746, 560, summary, 18, AQUA, 1, 0, 470)
	txt(747, 597, "新战役始终从「%s」出发" % pack.maps[_tour().entry].name, 17, DIM, 0, 0, 463)
	button(746, 630, 228, 62, "从起点出发", "start", _new_game, row == 6, GOLD, 20)
	button(
		988,
		630,
		228,
		62,
		"继续战役   " + key_text("F"),
		"resume",
		_continue_game,
		row == 7,
		AQUA,
		20,
		slots[slot] != ""
	)
	hints(
		[
			["↑ ↓", "选择"],
			["← →", "调整"],
			["Q", "上关"],
			["Tab", "下关"],
			["Enter", "确认"],
			["P", "新战役"],
			["V", "音乐室"]
		]
	)
	if warning:
		dim()
		card(333, 251, 614, 294, PANEL, GOLD)
		txt(640, 305, "覆盖战役存档 %d ？" % (slot + 1), 30, CREAM, 1, 1)
		txt(640, 362, slots[slot], 19, WHITE, 0, 1, 548)
		txt(640, 400, "其他战役存档、单局和工坊内容均保留。", 17, DIM, 0, 1)
		button(380, 448, 239, 61, "取消", "cancel", _respond.bind(false), not confirm)
		button(660, 448, 239, 61, "覆盖并出发", "confirm", _respond.bind(true), confirm, RED)
