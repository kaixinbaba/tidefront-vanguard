extends "res://presentation/ink.gd"
const Document = preload("res://workshop/document.gd")
const Inspector = preload("res://workshop/inspector.gd")
const Chart = preload("res://presentation/chart.gd")
const SECTIONS = {
	"maps": "地图编辑",
	"units": "兵种库",
	"commanders": "指挥官",
	"skills": "技能编排",
	"terrain": "地形库",
	"rules": "对战规则",
	"events": "剧情事件",
	"pack": "内容包",
	"matchups": "伤害与演出",
	"campaigns": "战役编排"
}
const CommandTable = preload("res://workshop/command_table.gd")
const Roster = preload("res://workshop/roster_table.gd")
const Table = preload("res://workshop/damage_table.gd")
var trial = preload("res://workshop/trial.gd").new()
var routes = preload("res://workshop/campaign_editor.gd").new()
var matrix = preload("res://workshop/matchup_grid.gd").new()
var csv_mode = ""
var driver
var nav = preload("res://workshop/navigation.gd").new()
var doc = Document.new()
var inspect = Inspector.new()
var chart = Chart.new()
var section = "maps"
var status_text = "已打开副本，内置内容始终保留"
var error_state = false
var hover_pos = -1
var drawing = false
var last_pos = -1
var dialog: ConfirmationDialog
var files: FileDialog
var ask_action = Callable()
var art_field = ""
var exporting = false
var dirty = false


func _ready():
	driver = get_parent()
	init_face()
	mouse_filter = Control.MOUSE_FILTER_STOP
	nav.desk = self
	inspect.attach(self)
	dialog = ConfirmationDialog.new()
	dialog.title = "创作工坊"
	dialog.ok_button_text = "确定"
	dialog.cancel_button_text = "取消"
	dialog.confirmed.connect(
		func():
			if ask_action.is_valid():
				ask_action.call()
	)
	dialog.window_input.connect(_dialog_input)
	dialog.visibility_changed.connect(
		func():
			if dialog.visible:
				driver.controls.held.clear()
				dialog.get_ok_button().grab_focus.call_deferred()
			else:
				nav.restore.call_deferred()
	)
	add_child(dialog)
	files = FileDialog.new()
	files.access = FileDialog.ACCESS_FILESYSTEM
	files.filters = PackedStringArray(["*.json ; 群岛内容包"])
	files.file_selected.connect(_selected_file)
	add_child(files)


func open(pack):
	doc.open(pack)
	section = "maps"
	inspect.rebuild()
	refresh()


func feedback(message, warning = true):
	status_text = message
	error_state = warning
	queue_redraw()


func refresh():
	dirty = doc.dirty()
	queue_redraw()


func open_campaign(id = ""):
	if id and id in doc.data.get("campaigns", {}):
		routes.Book.select(doc, id)
	routes.page = 0
	routes.side = 0
	change_tab("campaigns")


func change_tab(key):
	nav.release()
	nav.zone = "form"
	nav.index = 0
	section = key
	if key == "campaigns":
		routes.panel.reset()
	drawing = false
	hover_pos = -1
	inspect.rebuild()
	feedback("正在编辑 · " + doc.data.name, false)


func create(group, copy):
	var problem = doc.create(group, copy)
	if problem:
		feedback(problem)
		return
	inspect.event_index = 0
	inspect.skill_index = 0
	inspect.rebuild.call_deferred()
	refresh()
	feedback("已添加 · " + doc.data[group][doc.current[group]].name, false)


func ask_delete(group):
	var name_text = doc.data[group][doc.current[group]].name
	_question("删除「" + name_text + "」？本次操作可撤销。", _delete.bind(group))


func _delete(group):
	var error = doc.remove(group)
	if error:
		feedback(error)
	else:
		inspect.rebuild.call_deferred()
		refresh()
		feedback("已移除，可通过撤销恢复", false)


func _dialog_input(event):
	if not dialog.visible:
		return
	var accept = event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_A
	var cancel = event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B
	if not (accept or cancel):
		return
	dialog.set_input_as_handled()
	var confirmed = accept and not dialog.get_cancel_button().has_focus()
	dialog.hide()
	if confirmed:
		dialog.confirmed.emit()
	else:
		dialog.canceled.emit()


func _question(message, callback):
	ask_action = callback
	dialog.dialog_text = message
	dialog.popup_centered(Vector2i(535, 165))


func resize_map():
	if inspect.next_w < doc.map.w or inspect.next_h < doc.map.h:
		_question("缩小后会裁剪右侧和底部地形。确定调整？", _resize)
	else:
		_resize()


func _resize():
	var error = doc.resize(inspect.next_w, inspect.next_h)
	if error:
		feedback(error)
	else:
		hover_pos = -1
		refresh()
		feedback("地图尺寸已生效", false)


func travel(redo):
	if doc.travel(redo):
		if section == "campaigns":
			routes.ensure()
			routes.panel.reset()
		inspect.rebuild.call_deferred(false)
		refresh()
		feedback("已重做" if redo else "已撤销", false)


func validate_pack() -> bool:
	var error = Catalog.validate(doc.data)
	if error:
		feedback(error)
		return false
	feedback(
		(
			"检查通过 · %d 张地图  /  %d 种单位  /  %d 位指挥官"
			% [doc.data.maps.size(), doc.data.units.size(), doc.data.commanders.size()]
		),
		false
	)
	return true


func save_pack() -> bool:
	if not validate_pack():
		return false
	if not driver.qa:
		var error = Catalog.save_json(Record.CUSTOM, doc.data)
		if error:
			feedback(error)
			return false
		var reread = Record.custom()
		if (
			not reread
			or JSON.stringify(reread) != JSON.stringify(JSON.parse_string(JSON.stringify(doc.data)))
		):
			feedback("写入后内容不一致，请导出副本")
			return false
		# Match the JSON number types used by a future launch so that route fingerprints stay stable.
		driver.custom = reread
	else:
		driver.custom = doc.data.duplicate(true)
	driver.front.switch_pack(true)
	doc.saved()
	dirty = false
	driver.sound.play("save")
	feedback("已保存，回到出击准备即可选择该内容包", false)
	return true


func preview_exchange():
	var test = trial.resolve(doc)
	if test.error:
		feedback(test.error)
		return
	driver.show_exchange(test)


func preview():
	if section == "campaigns":
		routes.play()
		return
	if section == "matchups":
		preview_exchange()
		return
	preview_scenario()


func next_case():
	# Skip missing units, forbidden matchups and unusable terrain without changing the user's document.
	var scratch = Document.new()
	scratch.open(doc.data)
	scratch.select("maps", doc.map_id)
	var start = trial.case_cursor(doc)
	var sample = preload("res://workshop/trial.gd").new()
	for offset in range(1, trial.CASES.size() + 1):
		var index = posmod(start + offset, trial.CASES.size())
		if index == start or not sample.load_case(scratch, index):
			continue
		var result = sample.resolve(scratch)
		if result.error:
			continue
		sample.tab = trial.tab
		doc.select("units", scratch.current.units)
		trial = sample
		inspect.rebuild()
		driver.show_exchange(result)
		return
	driver.toast("当前兵种库没有其他可用战例，请返回编辑选择对位")


func preview_scenario():
	if not validate_pack():
		if driver.active != self:
			driver.display(self)
		return
	if section == "matchups":
		trial.ensure(doc)
		var leaders = trial.officers.duplicate()
		if trial.first == 1:
			leaders.reverse()
		driver.start_match(doc.data.duplicate(true), doc.map_id, leaders, 0, 1, true)
		driver.toast("工坊试玩 · 本局不写入存档")
		return
	var ids = doc.data.commanders.keys()
	var chosen = doc.current.commanders
	var other = ids[(ids.find(chosen) + 1) % ids.size()]
	driver.start_match(doc.data.duplicate(true), doc.map_id, [chosen, other], 0, 1, true)


func exit_studio():
	if section == "campaigns":
		var return_to_room = driver.show_campaigns.bind(doc.campaign_key, true)
		if dirty:
			_question("返回战役室并保留未保存的草稿？保存后才可正式出航。", return_to_room)
		else:
			return_to_room.call()
		return
	if dirty:
		_question("保留未保存的修改并返回主菜单？退出游戏前请回到工坊保存。", driver.close_workshop.bind(""))
	else:
		driver.close_workshop(doc.map_id if driver.custom else "")


## The gallery may show the built-in set while the editor still holds a local draft, or vice versa.
func select_from_roster(pack, group, id, local):
	if doc.data == pack:
		_focus_entry(group, id)
		return
	var source = "已保存的自定义包" if local else "内置群岛"
	var current = "未保存的工坊草稿" if doc.dirty() else "工坊当前的内容包"
	feedback("工坊和图鉴内容不同，取消将保留原稿")
	_question(
		"图鉴显示%s，与%s不同。\n载入图鉴里的「%s」和它所在的整个包？\n可以撤销。只有保存时才会替换本地内容包。" % [source, current, pack[group][id].name],
		_load_entry.bind(pack, group, id)
	)


func _focus_entry(group, id):
	doc.select(group, id)
	change_tab(group)


func _load_entry(pack, group, id):
	_replace(pack)
	_focus_entry(group, id)


func request_load(which):
	var pack = driver.stock if which == "stock" else driver.custom
	if pack.is_empty():
		feedback("尚未保存过自定义内容包")
		return
	_question("替换当前编辑内容？操作可撤销，暂不覆盖已保存的副本。", _replace.bind(pack))


func _replace(pack):
	doc.change()
	doc.data = pack.duplicate(true)
	doc.campaign_key = doc.first_campaign()
	for group in doc.current:
		doc.current[group] = doc.data[group].keys()[0]
	inspect.rebuild.call_deferred()
	refresh()
	feedback("已载入 · " + doc.data.name + "，确认后再保存", false)


func load_icon(key):
	csv_mode = ""
	art_field = key
	files.filters = PackedStringArray(["*.png ; PNG"])
	files.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	files.title = "选择横排 PNG，2–16 帧" if key in Catalog.Pairs.SHEETS else "选择 16–256 像素的正方形 PNG"
	if key in Catalog.Art.ICONS:
		files.title = "选择正方形图标，或并排两帧的待机 PNG"
	files.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	files.current_file = ""
	files.popup_centered_ratio(0.76)


func _art_row():
	var group = "units" if section == "matchups" else section
	return doc.data[group][doc.current[group]]


func reset_icon(key):
	var d = _art_row()
	doc.change()
	d.erase(key)
	refresh()
	inspect.rebuild.call_deferred(false)
	feedback("已恢复内置外观", false)


func browse(save_mode):
	csv_mode = ""
	art_field = ""
	files.filters = PackedStringArray(["*.json ; 群岛内容包"])
	if save_mode and not validate_pack():
		return
	exporting = save_mode
	files.file_mode = FileDialog.FILE_MODE_SAVE_FILE if exporting else FileDialog.FILE_MODE_OPEN_FILE
	files.title = "导出内容包" if exporting else "打开内容包"
	files.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	files.current_file = "islands.json" if exporting else ""
	files.popup_centered_ratio(0.76)


func browse_matrix(mode):
	art_field = ""
	csv_mode = mode
	files.filters = PackedStringArray(["*.csv ; CSV"])
	files.file_mode = (
		FileDialog.FILE_MODE_OPEN_FILE if mode.ends_with("import") else FileDialog.FILE_MODE_SAVE_FILE
	)
	files.title = {
		"import": "导入伤害表",
		"sparse": "导出手动覆盖的数值",
		"full": "导出全部基础伤害",
		"roster_import": "导入兵种表",
		"roster_export": "导出兵种参数",
		"commanders_import": "导入指挥官表",
		"commanders_export": "导出指挥官表",
		"skills_import": "导入技能表",
		"skills_export": "导出技能表"
	}[mode]
	files.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	files.current_file = {
		"import": "",
		"sparse": "overrides.csv",
		"full": "matchups.csv",
		"roster_import": "",
		"roster_export": "units.csv",
		"commanders_import": "",
		"commanders_export": "commanders.csv",
		"skills_import": "",
		"skills_export": "skills.csv"
	}[mode]
	files.popup_centered_ratio(0.76)


func _import_commands(result):
	var error = CommandTable.apply(doc, result)
	if error:
		feedback(error)
		return
	inspect.rebuild.call_deferred(false)
	refresh()
	feedback("已更新 %d 项，包含 %d 项新增。可整体撤销。" % [result.count, result.added], false)


func _command_file(mode, path):
	var group = mode.get_slice("_", 0)
	if mode.ends_with("_export"):
		if not validate_pack():
			return
		if path.get_extension().to_lower() != "csv":
			path += ".csv"
		var error = CommandTable.export_file(path, group, doc.data[group])
		feedback(error if error else "已导出 · " + path.get_file(), error != "")
		return
	var result = CommandTable.inspect_file(path, group, doc)
	if result.error:
		feedback(result.error)
	elif not result.count:
		feedback("导入表与当前设置相同", false)
	else:
		_question(
			"将新增 %d 项、覆盖 %d 项，保留表外定义。确认导入？" % [result.added, result.count - result.added],
			_import_commands.bind(result)
		)


func _import_roster(result):
	var error = Roster.apply(doc, result)
	if error:
		feedback(error)
		return
	refresh()
	inspect.rebuild.call_deferred(false)
	feedback("已导入 %d 个兵种，其中新增 %d 种。可整体撤销。" % [result.count, result.added], false)


func _import_damage(result):
	var error = Table.apply(doc, result)
	if error:
		feedback(error)
		return
	refresh()
	inspect.rebuild.call_deferred(false)
	feedback("已导入 %d 个对位，可整体撤销" % result.count, false)


func _selected_file(path):
	if csv_mode:
		var mode = csv_mode
		csv_mode = ""
		if mode.get_slice("_", 0) in CommandTable.HEADERS:
			_command_file(mode, path)
		elif mode == "roster_import":
			var result = Roster.inspect_file(path, doc)
			if result.error:
				feedback(result.error)
			elif not result.count:
				feedback("表中兵种与当前设置相同", false)
			else:
				_question(
					"将新增 %d 种、更新 %d 种。表外兵种与已有伤害表保留。确认导入？" % [result.added, result.count - result.added],
					_import_roster.bind(result)
				)
		elif mode == "import":
			var result = Table.inspect_file(path, doc.data.units)
			if result.error:
				feedback(result.error)
			elif not result.count:
				feedback("表中数值与当前设置相同", false)
			else:
				_question("将更新 %d 个对位，空白单元格恢复继承。确认导入？" % result.count, _import_damage.bind(result))
		else:
			if path.get_extension().to_lower() != "csv":
				path += ".csv"
			var error = (
				Roster.export_file(path, doc.data.units)
				if mode == "roster_export"
				else Table.export_file(path, doc.data.units, mode == "full")
			)
			feedback(error if error else "已导出 · " + path.get_file(), error != "")
		return
	if art_field:
		var value = Catalog.Art.import_local(path, art_field)
		if value.is_empty():
			var size = "请使用 16–256 像素的正方形 PNG"
			if art_field in Catalog.Pairs.SHEETS:
				size = "需要横排 2–16 帧，单帧 16–128 像素"
			elif art_field in Catalog.Art.ICONS:
				size = "仅支持正方形或横排两帧图标，动画单帧 16–128 像素"
			feedback(size + "，PNG ≤ 192 KiB")
			return
		var row = _art_row()
		doc.change()
		row[art_field] = value
		refresh()
		inspect.rebuild.call_deferred(false)
		feedback("自定义图片已嵌入副本 · " + path.get_file(), false)
		return
	if exporting:
		if path.get_extension().to_lower() != "json":
			path += ".json"
		var error = Catalog.save_json(path, doc.data, false)
		feedback(error if error else "已导出 · " + path.get_file(), error != "")
		return
	var input = Catalog.load_json(path)
	var issue = Catalog.validate(input)
	if issue:
		feedback("导入失败 · " + issue)
	else:
		_question("导入「" + input.name + "」并替换当前编辑内容？", _replace.bind(input))


func _input(event):
	if not is_visible_in_tree() or files.visible or driver.quit_dialog.visible:
		return
	if dialog.visible:
		_dialog_input(event)
		return
	if nav.on_input(event):
		get_viewport().set_input_as_handled()


func _process(delta):
	if not is_visible_in_tree() or dialog.visible or files.visible or driver.quit_dialog.visible:
		return
	if section == "units":
		var prior = int(tick * 3.2)
		tick += delta
		if prior != int(tick * 3.2):
			queue_redraw()
	var cmd = driver.controls.repeat(delta)
	if cmd:
		nav.act(cmd)


func _brush(pos, first):
	if section == "events" and doc.map.events.size():
		var ev = doc.map.events[inspect.event_index]
		if ev.kind == "spawn" or ev.trigger == "enter":
			doc.set_field(ev, "pos", pos)
			inspect.rebuild.call_deferred(false)
			refresh()
		return
	if section != "maps":
		return
	last_pos = pos
	var err = doc.paint(pos, first)
	dirty = doc.dirty()
	if err:
		feedback(err)
	else:
		feedback("已绘制  ·  (%d, %d)" % [pos % int(doc.map.w) + 1, int(pos / doc.map.w) + 1], false)


func _gui_input(event):
	if event is InputEventMouseMotion:
		pointer = event.position
		hover(pointer)
		if nav.zone != "board":
			hover_pos = chart.find(pointer)
		if (event.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			drawing = false
		if drawing and hover_pos >= 0 and hover_pos != last_pos:
			_brush(hover_pos, false)
		queue_redraw()
	elif event is InputEventMouseButton:
		if not event.pressed:
			drawing = false
			return
		var focus = get_viewport().gui_get_focus_owner()
		if focus:
			focus.release_focus()
		if event.button_index == MOUSE_BUTTON_LEFT and click(event.position):
			queue_redraw()
			return
		if section == "campaigns":
			if event.button_index == MOUSE_BUTTON_LEFT:
				routes.point(event.position)
			return
		var pos = chart.find(event.position)
		if pos < 0:
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			drawing = section == "maps"
			_brush(pos, true)
		elif event.button_index == MOUSE_BUTTON_RIGHT and section == "maps":
			doc.sample(pos)
			inspect.rebuild.call_deferred(false)
			feedback("已取样当前格", false)


func _draw():
	if doc.data.is_empty():
		return
	hitboxes.clear()
	if Edition.enabled:
		var people = doc.data.commanders
		var first = people.get(doc.current.commanders, {})
		var second = people.get(
			people.keys()[(people.keys().find(doc.current.commanders) + 1) % people.size()], {}
		)
		if section == "matchups":
			first = people.get(trial.officers[trial.first], first)
			second = people.get(trial.officers[1 - trial.first], second)
		uniforms(first, second)
	background()
	header("创作工坊", "未保存" if dirty else "本地副本")
	button(361, 29, 128, 44, "逐项核对", "audit", driver.show_inventory, false, AQUA, 17)
	button(500, 29, 94, 44, "撤销", "undo", travel.bind(false), false, GOLD, 17, not doc.undo_stack.is_empty())
	button(603, 29, 94, 44, "重做", "redo", travel.bind(true), false, GOLD, 17, not doc.redo_stack.is_empty())
	button(709, 29, 118, 44, "检查", "check", validate_pack, false, GOLD, 17)
	button(839, 29, 119, 44, "保存", "save", save_pack, false, AQUA, 18)
	button(970, 29, 127, 44, "预演  ▶" if section == "matchups" else "试玩  ▶", "demo", preview, true, GOLD, 18)
	button(1110, 29, 133, 44, "返回", "back", exit_studio, false, GOLD, 18)
	if nav.zone == "bar":
		var bounds = [[500, 94], [603, 94], [709, 118], [839, 119], [970, 127], [1110, 133]][nav.tool]
		draw_rect(Rect2(bounds[0] - 4, 25, bounds[1] + 8, 52), AQUA, false, 3)
	var i = 0
	for key in SECTIONS:
		button(
			27,
			117 + i * 65 if i < 9 else 697,
			142,
			52 if i < 9 else 37,
			SECTIONS[key],
			"tab" + key,
			change_tab.bind(key),
			section == key,
			AQUA,
			18
		)
		i += 1
	card(188, 111, 664, 613, PANEL)
	card(868, 111, 390, 613, PANEL)
	txt(888, 134, SECTIONS[section] + "  /  属性", 18, CREAM, 1)
	_display()
	txt(35, 770, status_text, 18, RED if error_state else AQUA, 1, 0, 883)
	txt(1245, 770, nav.hint(), 16, DIM, 0, 2, 332)


func _display():
	if section == "campaigns":
		routes.draw(self)
		return
	if section == "matchups":
		matrix.paint(self)
		return
	var m = doc.map
	var small = section in ["units", "skills", "terrain", "commanders"]
	txt(210, 145, m.name, 23, CREAM, 1, 0, 370)
	txt(827, 145, "%d × %d    %s" % [m.w, m.h, Catalog.word(m.weather)], 18, DIM, 1, 2)
	var bounds = Rect2(208, 183, 624, 340 if small else 430)
	card(202, 174, 636, bounds.size.y + 18, INK, EDGE, false)
	chart.fit(m, bounds)
	chart.ground(self, doc.data, m, m.owners, 0)
	chart.army(self, doc.data, m.units, 0, -1, true)
	if section in ["maps", "events"] and hover_pos >= 0:
		chart.cursor(self, hover_pos, 0)
	if section == "events" and not m.events.is_empty():
		var ev = m.events[mini(inspect.event_index, m.events.size() - 1)]
		if ev.trigger == "enter" or ev.kind == "spawn":
			chart.cursor(self, int(ev.pos), 0, RED)
	if section == "maps":
		var brush_desc = {
			"unit": "部署  /  " + doc.data.units[doc.current.units].name,
			"terrain": "绘制  /  " + doc.data.terrain[doc.current.terrain].name,
			"erase": "移除单位",
			"owner": "更改设施归属"
		}[doc.brush]
		var owner = doc.side
		tag(211, 649, FACTIONS[owner] if owner != -1 else "中立", TEAMS[owner] if owner != -1 else CREAM, 71)
		txt(298, 661, brush_desc, 19, WHITE, 1, 0, 337)
		txt(823, 662, "已放置 %d 队" % m.units.size(), 17, DIM, 0, 2)
		txt(211, 697, "地形与单位分层绘制    /    右键拾取画笔", 16, DIM)
	elif small:
		_definition()
	elif section == "events":
		txt(211, 659, "本图共 %d 个事件" % m.events.size(), 20, AQUA, 1)
		txt(211, 696, "触发后只执行一次，点「试玩」验证出现时机。", 16, DIM)
	elif section == "rules":
		txt(211, 662, "本图已独立设置 %d 条规则" % m.overrides.size(), 20, AQUA, 1)
		txt(211, 696, "同名设置优先使用地图值，未覆盖的选项继承全局规则。", 16, DIM)
	else:
		txt(211, 662, doc.data.name, 22, CREAM, 1, 0, 607)
		txt(
			211,
			696,
			(
				"%d 张地图    %d 种兵种    %d 位指挥官    %d 个技能"
				% [
					doc.data.maps.size(),
					doc.data.units.size(),
					doc.data.commanders.size(),
					doc.data.skills.size()
				]
			),
			16,
			DIM
		)


func _definition():
	var row = doc.data[section][doc.current[section]]
	var x = 361
	var summary = ""
	var sub = ""
	match section:
		"commanders":
			face(215, 558, 130, row, AQUA)
			summary = row.title + "    /    " + doc.data.skills[row.skill].name
			if row.get("super_skill", ""):
				summary += "  +  " + doc.data.skills[row.super_skill].name
			sub = Catalog.specialty(row)
		"units":
			draw_texture_rect(chart.pieces.for_unit(row, 0, int(tick * 3.2)), Rect2(202, 570, 96, 96), false)
			draw_texture_rect(chart.pieces.for_unit(row, 1, int(tick * 3.2)), Rect2(259, 603, 96, 96), false)
			summary = (
				"%s   机动 %d   射程 %d–%d    造价 %d"
				% [Catalog.word(row.armor), row.speed, row.min, row.max, row.price]
			)
			sub = "威力 %d    防护 %d    占领 %d    修复 %d" % [row.power, row.defense, row.capture, row.heal]
		"terrain":
			var m = {"w": 1, "h": 1, "tiles": [doc.current.terrain]}
			draw_texture_rect(chart.tiles.get_tile(doc.data, m, 0, -1), Rect2(215, 560, 126, 126), false)
			summary = "特性  /  " + Catalog.word(row.role)
			sub = "防护 %d    收入 %d    占领所需 %d" % [row.defense, row.income, row.capture]
		"skills":
			x = 217
			var list = []
			for e in row.effects:
				list.append("%s%s %+d" % [Catalog.word(e.target), Catalog.word(e.kind), e.value])
			summary = "   /   ".join(list)
			sub = row.desc
	txt(x, 576, row.name, 25, CREAM, 1, 0, 820 - x)
	txt(x, 619, summary, 18, AQUA, 1, 0, 820 - x)
	lines(x, 658, sub, 820 - x, 17, WHITE, 23, 2)
