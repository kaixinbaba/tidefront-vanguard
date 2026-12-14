extends "res://presentation/ink.gd"
## Two data sources are kept separate until the player confirms one undoable edit.
const Manifest = preload("res://workshop/manifest.gd")
const PAGE = 8
const STATES = {"unchecked": DIM, "same": AQUA, "changed": GOLD, "missing": RED, "extra": BLUE}
var driver
var doc
var editor = false
var current = {}
var reference = {}
var label = ""
var report = {}
var group = 0
var filtered = false
var entries = []
var cursor = 0
var detail = false
var detail_page = 0
var asking = false
var yes = false
var files = FileDialog.new()
var file_mode = ""
var pieces = preload("res://presentation/pieces.gd").new()
var message = ""
var error_state = false


func _ready():
	driver = get_parent()
	init_face()
	files.access = FileDialog.ACCESS_FILESYSTEM
	files.file_selected.connect(selected_file)
	files.visibility_changed.connect(func(): driver.controls.held.clear())
	add_child(files)


func open(source, editable, start_group, start_id):
	doc = source
	editor = editable
	detail = false
	asking = false
	message = ""
	current = Manifest.snapshot(doc.data)
	report = Manifest.compare(current, reference)
	filtered = false
	switch_group(Manifest.GROUPS.find(start_group))
	for i in entries.size():
		if entries[i].id == start_id:
			cursor = i
			break


func feedback(text, error = false):
	error_state = error
	message = text
	if error:
		driver.sound.play("warn")
	queue_redraw()


func _refresh():
	report = Manifest.compare(current, reference)
	if not report.counts.changed and not report.counts.extra and not report.counts.missing:
		filtered = false
	switch_group(group)


func switch_group(index):
	group = posmod(index, Manifest.GROUPS.size())
	cursor = 0
	detail = false
	entries = report.rows.filter(
		func(row):
			return (
				row.group == Manifest.GROUPS[group]
				and (not filtered or row.state in ["changed", "missing", "extra"])
			)
	)
	queue_redraw()


func toggle_filter():
	if not reference:
		feedback("请先载入清单或内容包", true)
		return
	filtered = not filtered
	switch_group(group)


func _set_reference(data, title):
	reference = data
	label = title
	filtered = false
	message = ""
	_refresh()


func clear_reference():
	_set_reference({}, "")


func browse(mode):
	file_mode = mode
	var reading = mode == "read"
	files.file_mode = FileDialog.FILE_MODE_OPEN_FILE if reading else FileDialog.FILE_MODE_SAVE_FILE
	files.filters = PackedStringArray(
		["*.csv ; 清单 CSV", "*.json ; 内容包 JSON"] if reading else ["*.csv ; UTF-8 CSV"]
	)
	files.title = {"read": "载入对照表 · 不修改当前内容", "full": "导出当前清单", "prices": "导出当前兵种价格", "diff": "导出差异明细"}[mode]
	files.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	files.current_file = {"read": "", "full": "inventory.csv", "prices": "prices.csv", "diff": "changes.csv"}[mode]
	files.popup_centered_ratio(.76)


func selected_file(path):
	if file_mode == "read":
		var result = Manifest.read(path)
		if result.error:
			feedback("载入失败，保留原对照 · " + result.error, true)
			return
		_set_reference(result.data, path.get_file())
		if not "commanders" in reference:
			switch_group(0)
		return
	if path.get_extension().to_lower() != "csv":
		feedback("请保留文件名的 .csv 后缀", true)
		return
	var error = (
		Manifest.save_diff(path, current, reference)
		if file_mode == "diff"
		else Manifest.save(path, current, file_mode == "prices")
	)
	feedback(error if error else "已导出 · " + path.get_file(), not error.is_empty())


func inspect_row(index):
	if entries.is_empty():
		return
	cursor = clampi(index, 0, entries.size() - 1)
	detail_page = 0
	detail = true
	hitboxes.clear()
	queue_redraw()


func edit_entry():
	if entries.is_empty() or not entries[cursor].a:
		return
	var row = entries[cursor]
	detail = false
	if editor:
		driver.display(driver.studio)
		doc.select(row.group, row.id)
		driver.studio.change_tab(row.group)
	else:
		driver.open_workshop()
		driver.studio.select_from_roster(doc.data, row.group, row.id, driver.front.custom)


func can_apply():
	return editor and not reference.is_empty() and report.updates > 0 and report.counts.missing == 0


func confirm():
	if not can_apply():
		return
	asking = true
	yes = false
	hitboxes.clear()
	queue_redraw()


func resolve(commit):
	if not asking:
		return
	asking = false
	if not commit or not can_apply():
		return
	var error = Manifest.apply(doc, current, reference)
	if error:
		feedback(error, true)
		return
	current = Manifest.snapshot(doc.data)
	driver.studio.inspect.rebuild()
	driver.studio.refresh()
	_refresh()
	feedback("已同步到工坊草稿，可撤销。返回工坊保存后生效。")


func turn_page(step):
	if entries.is_empty():
		return
	var page = posmod(int(cursor / PAGE) + step, ceili(float(entries.size()) / PAGE))
	cursor = mini(page * PAGE + cursor % PAGE, entries.size() - 1)


func close():
	if asking:
		resolve(false)
	elif detail:
		detail = false
	else:
		driver.display(driver.studio if editor else driver.roster)


func act(cmd):
	if asking:
		match cmd:
			"back", "audit":
				resolve(false)
			"left", "right", "next", "prev":
				yes = not yes
			"accept":
				resolve(yes)
		return
	if cmd in ["back", "audit"]:
		close()
		return
	if detail:
		match cmd:
			"up", "down":
				inspect_row(posmod(cursor + (1 if cmd == "down" else -1), entries.size()))
			"left", "right", "next", "prev":
				detail_page += 1 if cmd in ["right", "next"] else -1
			"accept":
				detail = false
			"skill":
				edit_entry()
		return
	match cmd:
		"prev", "next":
			switch_group(group + (1 if cmd == "next" else -1))
		"up", "down":
			if entries:
				cursor = posmod(cursor + (1 if cmd == "down" else -1), entries.size())
		"left", "right":
			turn_page(1 if cmd == "right" else -1)
		"accept":
			inspect_row(cursor)
		"threat":
			toggle_filter()
		"skill":
			edit_entry()
		"end":
			browse("read")
		"pause":
			confirm()


func _power(source, id):
	if not id:
		return "无"
	var p = source.skills[id]
	return "%s %d" % [p.name, p.cost]


func summary(data, row):
	if not row:
		return "—"
	match Manifest.GROUPS[group]:
		"units":
			return "%d 金" % row.price
		"commanders":
			return _power(data, row.skill) + "    /    " + _power(data, row.super_skill)
		"skills":
			return "%d 能量    ·    %d 个效果" % [row.cost, row.effects.count("|") + 1]
	return ""


func _row(i, y):
	var row = entries[i]
	var focus = cursor == i
	var id = "row" + str(i)
	var item = row.a if row.a else row.b
	var color = STATES[row.state]
	card(37, y, 1206, 47, LIFT if focus or hot == id else PANEL, GOLD if focus else EDGE, false, 5)
	if row.a:
		var src = doc.data[row.group][row.id]
		if group == 0:
			draw_texture_rect(pieces.for_unit(src, 0), Rect2(53, y + 3, 40, 40), false)
		elif group == 1:
			face(57, y + 7, 33, src, BLUE)
		else:
			txt(73, y + 23, "%02d" % (i + 1), 18, DIM, 2, 1)
	txt(109, y + 23, item.name, 18, CREAM, 1, 0, 132)
	txt(253, y + 23, row.id, 16, DIM, 2, 0, 129)
	txt(399, y + 23, summary(current, row.a), 17, GOLD if row.state == "changed" else WHITE, 1, 0, 281)
	txt(
		693,
		y + 23,
		"未核对" if row.state == "unchecked" else summary(reference, row.b),
		17,
		DIM if row.state == "unchecked" else AQUA,
		0,
		0,
		281
	)
	var reason = Manifest.STATE[row.state]
	if row.state == "changed":
		reason = (
			Manifest.TITLES[row.fields[0]]
			+ (" 等 %d 项" % row.fields.size() if row.fields.size() > 1 else "不同")
		)
	txt(994, y + 23, reason, 16, color, 1, 0, 189)
	txt(1215, y + 22, "›", 24, GOLD if focus else DIM, 1, 2)
	hotspot(Rect2(37, y, 1206, 47), id, inspect_row.bind(i))


func _draw():
	if current.is_empty():
		return
	hitboxes.clear()
	background()
	header("逐项核对", "")
	txt(270, 51, ("工坊草稿" if editor else "图鉴只读") + "    /    " + doc.data.name, 17, DIM, 1, 0, 350)
	button(640, 29, 171, 44, "载入对照  " + key_text("E"), "load", browse.bind("read"), false, AQUA, 17)
	button(823, 29, 128, 44, "对照内置", "stock", use_stock, false, BLUE, 17)
	button(963, 29, 128, 44, "清除对照", "clear", clear_reference, false, GOLD, 17, not reference.is_empty())
	button(1103, 29, 140, 44, "返回  " + key_text("Esc"), "back", close, false, GOLD, 17)
	for i in 3:
		var g = Manifest.GROUPS[i]
		button(
			36 + i * 165,
			112,
			155,
			47,
			"%s   %d" % [Manifest.NAMES[g], current[g].size()],
			"tab" + str(i),
			switch_group.bind(i),
			group == i,
			GOLD,
			19
		)
	var c = report.counts
	if reference:
		var stats = "一致 %d    差异 %d    缺少 %d    多出 %d" % [c.same, c.changed, c.missing, c.extra]
		txt(548, 135, stats, 18, CREAM, 1, 0, 481)
	else:
		txt(548, 135, "未载入对照表，当前仅展示清单", 18, DIM)
	button(
		1064,
		112,
		178,
		47,
		"仅看差异   " + key_text("F"),
		"filter",
		toggle_filter,
		filtered,
		AQUA,
		17,
		not reference.is_empty()
	)
	var name = Manifest.GROUPS[group]
	var heading = ["基础价格", "普通技 / 超级技 · 能量", "消耗与效果数"][group]
	txt(56, 193, "名称", 16, DIM, 1)
	txt(253, 193, "标识", 16, DIM, 1)
	txt(399, 193, "当前 · " + heading, 16, WHITE, 1)
	txt(693, 193, "对照 · " + label if reference and name in reference else "对照", 16, AQUA, 1, 0, 287)
	txt(994, 193, "核对结果", 16, DIM, 1)
	var first = int(cursor / PAGE) * PAGE
	for i in range(first, mini(entries.size(), first + PAGE)):
		_row(i, 217 + (i - first) * 52)
	if entries.is_empty():
		txt(640, 414, "当前分类没有差异" if name in reference else "价格表只核对兵种", 22, DIM, 1, 1)
	button(37, 651, 58, 48, "‹", "previous", turn_page.bind(-1), false, AQUA, 23, entries.size() > PAGE)
	txt(
		164,
		676,
		"%d / %d" % [int(cursor / PAGE) + 1, maxi(1, ceili(float(entries.size()) / PAGE))],
		20,
		CREAM,
		2,
		1
	)
	button(232, 651, 58, 48, "›", "next", turn_page.bind(1), false, AQUA, 23, entries.size() > PAGE)
	button(310, 651, 156, 48, "导出清单", "export", browse.bind("full"), false, AQUA, 17)
	button(476, 651, 156, 48, "导出价格", "prices", browse.bind("prices"), false, AQUA, 17)
	button(642, 651, 156, 48, "导出差异", "diff", browse.bind("diff"), false, AQUA, 17, not reference.is_empty())
	if editor:
		button(810, 651, 202, 48, "同步到草稿  " + key_text("P"), "apply", confirm, false, GOLD, 17, can_apply())
	else:
		txt(914, 675, "在工坊内可同步", 16, DIM, 0, 1)
	button(
		1024,
		651,
		219,
		48,
		"编辑选中项  " + key_text("R"),
		"edit",
		edit_entry,
		false,
		GOLD,
		17,
		not entries.is_empty() and not entries[cursor].a.is_empty()
	)
	var status = message
	if not status:
		if reference and not "skills" in reference:
			status = "已载入独立价格表，仅核对兵种名称和基础价格。"
		elif editor and c.missing:
			status = "请先补齐缺少的标识，再同步。可在「内容包」中导入完整 JSON。"
		else:
			status = "按标识逐项核对价格、指挥官特长、技能关联与效果。点击任一行查看详情。"
	txt(39, 719, status, 15, RED if message and error_state else DIM, 0, 0, 1200)
	hints([["↑ ↓", "选择"], ["← →", "翻页"], ["Tab", "切换分类"], ["Enter", "详情"], ["R", "编辑"], ["Esc", "返回"]])
	if detail:
		_details()
	if asking:
		_question()


func _question():
	dim()
	card(312, 237, 656, 318, BASE, GOLD)
	txt(640, 295, "将 %d 项改动同步到工坊草稿？" % report.updates, 26, CREAM, 1, 1)
	txt(640, 356, "仅同步对照表中的字段，保留多出的条目、地图、美术和伤害表。", 17, WHITE, 0, 1)
	txt(640, 392, "支持一次撤销。返回工坊后手动保存才会写入本地内容包。", 17, DIM, 0, 1)
	button(361, 452, 266, 59, "取消", "cancel", resolve.bind(false), not yes)
	button(653, 452, 266, 59, "同步到草稿", "sync", resolve.bind(true), yes)


func _profile(data, group_name, item):
	var out = {}
	if not item:
		return out
	match group_name:
		"units":
			out["名称"] = item.name
			out["基础价"] = "%d 金" % item.price
		"commanders":
			out["名称"] = item.name
			out["称号"] = item.title
			out["特长"] = "%s  ·  %s  %+d" % [Catalog.word(item.filter), Catalog.word(item.stat), item.bonus]
			for slot in ["skill", "super_skill"]:
				var which = Manifest.TITLES[slot]
				var power = item[slot]
				out[which] = (_power(data, power) + "  /  " + power) if power else "无"
				if power:
					_effect_lines(out, data.skills[power], which)
		"skills":
			out["名称"] = item.name
			out["能量"] = str(item.cost)
			_effect_lines(out, item, "技能")
	return out


func _effect_lines(out, item, prefix):
	var i = 0
	for effect in Manifest._effects(item.effects):
		i += 1
		out[prefix + " · " + str(i)] = (
			"%s  %s  %s  %+d"
			% [
				Catalog.word(effect.target),
				Catalog.word(effect.filter),
				Catalog.word(effect.kind),
				effect.value
			]
		)
	var desc = item.desc
	var part = 1
	while desc:
		var width = mini(22, desc.length())
		if desc.length() > width:
			for char_index in range(width - 1, 10, -1):
				if desc[char_index] in ["。", "，", "、", " ", "！", "？"]:
					width = char_index + 1
					break
		out[prefix + "说明 " + str(part)] = desc.left(width)
		desc = desc.substr(width)
		part += 1


func _details():
	dim()
	var row = entries[cursor]
	card(66, 65, 1148, 669, BASE, GOLD)
	txt(104, 119, Manifest.NAMES[row.group] + "   /   " + row.id, 26, CREAM, 1, 0, 630)
	tag(890, 105, Manifest.STATE[row.state], STATES[row.state], 105)
	button(1021, 94, 153, 47, "关闭  " + key_text("Esc"), "close", close, false, GOLD, 17)
	txt(106, 188, "项目", 17, DIM, 1)
	txt(289, 188, "当前", 17, WHITE, 1)
	txt(746, 188, "对照 · " + label if row.state != "unchecked" else "未载入本类对照", 17, AQUA, 1, 0, 410)
	var left = _profile(current, row.group, row.a)
	var right = _profile(reference, row.group, row.b)
	var keys = left.keys()
	for key in right:
		if key not in left:
			keys.append(key)
	var pages = ceili(float(keys.size()) / 9)
	detail_page = posmod(detail_page, pages)
	var start = detail_page * 9
	for i in range(start, mini(keys.size(), start + 9)):
		var field = keys[i]
		var y = 223 + (i - start) * 48
		var different = row.state != "unchecked" and left.get(field) != right.get(field)
		card(93, y - 20, 1093, 42, LIFT if different else PANEL, EDGE, false, 4)
		txt(107, y, field, 16, GOLD if different else DIM, 1, 0, 165)
		txt(289, y, left.get(field, "—"), 17, GOLD if different else WHITE, 0, 0, 429)
		txt(746, y, right.get(field, "—"), 17, AQUA if different else DIM, 0, 0, 426)
	if pages > 1:
		button(98, 660, 89, 47, "上一页", "prior", act.bind("left"), false, AQUA, 17)
		txt(242, 684, "%d / %d" % [detail_page + 1, pages], 18, CREAM, 2, 1)
		button(300, 660, 89, 47, "下一页", "more", act.bind("right"), false, AQUA, 17)
	txt(632, 683, "↑ ↓   切换条目", 17, DIM, 0, 1)
	button(
		955, 660, 222, 47, "编辑此项  " + key_text("R"), "edit", edit_entry, false, GOLD, 18, not row.a.is_empty()
	)


func use_stock():
	_set_reference(Manifest.snapshot(driver.stock), "内置群岛")
