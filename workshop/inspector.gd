extends RefCounted
## Native controls keep text input, including Chinese IMEs, independent of game hotkeys.
const Ink = preload("res://presentation/ink.gd")
const C = preload("res://core/catalog.gd")
var desk
var doc
var form
var scroll
var width = 326
var skill_index = 0
var event_index = 0
var local_rules = false
var next_w = 13
var next_h = 9


func attach(view):
	desk = view
	doc = desk.doc
	var theme = Theme.new()
	theme.default_font = desk.regular
	theme.default_font_size = 16
	for kind in ["Button", "OptionButton", "LineEdit", "TextEdit", "PopupMenu", "SpinBox"]:
		for prop in [
			"font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_selected_color"
		]:
			theme.set_color(prop, kind, Ink.WHITE)
		for state in ["normal", "hover", "pressed", "focus", "read_only", "panel"]:
			var style = StyleBoxFlat.new()
			style.bg_color = Ink.LIFT if state in ["normal", "panel"] else Ink.BASE
			if kind in ["LineEdit", "TextEdit"]:
				style.bg_color = Ink.INK
			style.border_color = Ink.AQUA if state in ["focus", "hover"] else Ink.EDGE
			style.set_border_width_all(1)
			style.set_corner_radius_all(5)
			style.content_margin_left = 8
			style.content_margin_right = 8
			style.content_margin_top = 5
			style.content_margin_bottom = 5
			if state == "focus":
				style.draw_center = false
				style.set_border_width_all(3)
				style.border_color = Ink.GOLD
			theme.set_stylebox(state, kind, style)
	desk.theme = theme
	scroll = ScrollContainer.new()
	scroll.position = Vector2(887, 155)
	scroll.size = Vector2(355, 559)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	desk.add_child(scroll)
	form = VBoxContainer.new()
	form.custom_minimum_size.x = width
	form.add_theme_constant_override("separation", 9)
	scroll.add_child(form)


func rebuild(reset = true):
	desk.nav.start_form()
	var top = 0 if reset else scroll.scroll_vertical
	for child in form.get_children():
		form.remove_child(child)
		child.queue_free()
	doc.last_edit = ""
	desk.dirty = doc.dirty()
	match desk.section:
		"maps":
			_maps()
		"units":
			_units()
		"commanders":
			_commanders()
		"skills":
			_skills()
		"terrain":
			_terrain()
		"rules":
			_rules()
		"events":
			_events()
		"pack":
			_pack()
		"matchups":
			_pairs()
		"campaigns":
			desk.routes.form(self)
	scroll.set_deferred("scroll_vertical", top)
	desk.nav.complete_form()
	desk.queue_redraw()


func _row():
	var line = HBoxContainer.new()
	line.custom_minimum_size = Vector2(width, 37)
	line.add_theme_constant_override("separation", 6)
	form.add_child(line)
	return line


func _label(parent, text, w = 118, color = Ink.DIM):
	var l = Label.new()
	l.text = text
	l.custom_minimum_size.x = w
	l.add_theme_color_override("font_color", color)
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(l)
	return l


func _heading(text):
	var l = _label(form, text, width, Ink.AQUA)
	l.add_theme_font_override("font", desk.bold)
	l.custom_minimum_size.y = 30


func _tip(text):
	var l = _label(form, text, width)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	l.custom_minimum_size.y = (
		24
		* maxf(
			1, ceili(desk.regular.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x / (width - 18))
		)
	)
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_constant_override("line_spacing", 4)


func _grow(widget, parent):
	widget.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	widget.custom_minimum_size.y = 37
	parent.add_child(widget)
	desk.nav.register(widget)
	return widget


func _button(parent, title, action, selected = false):
	var b = Button.new()
	b.text = title
	b.pressed.connect(action)
	if selected:
		for state in ["normal", "hover", "pressed"]:
			var style = StyleBoxFlat.new()
			style.bg_color = Ink.GOLD
			style.set_corner_radius_all(4)
			b.add_theme_stylebox_override(state, style)
		for prop in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(prop, Ink.INK)
	_grow(b, parent)
	return b


func _edit(row, key, label, limit = 24, multiple = false):
	if multiple:
		_heading(label)
		var field = TextEdit.new()
		field.set_meta("field_key", key)
		field.text = row.get(key, "")
		field.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		field.custom_minimum_size = Vector2(width, 104)
		field.text_changed.connect(
			func():
				doc.set_field(row, key, field.text)
				desk.refresh()
		)
		form.add_child(field)
		desk.nav.register(field)
	else:
		var h = _row()
		_label(h, label)
		var field = LineEdit.new()
		field.set_meta("field_key", key)
		field.text = row.get(key, "")
		field.max_length = limit
		field.text_changed.connect(
			func(value):
				doc.set_field(row, key, value)
				desk.refresh()
		)
		_grow(field, h)


func _list(parent, values, current, action, names = []):
	var select = OptionButton.new()
	select.fit_to_longest_item = false
	select.clip_text = true
	select.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for i in values.size():
		select.add_item(str(names[i]) if names else C.word(values[i]))
		if current == values[i]:
			select.select(i)
	select.item_selected.connect(func(i): action.call(values[i]))
	return _grow(select, parent)


func _select(row, key, values, label = "", names = [], redraw = false):
	var h = _row()
	_label(h, label if label else C.word(key))
	_list(
		h,
		values,
		row.get(key, values[0]),
		func(value):
			doc.set_field(row, key, value)
			if key == "kind" and value == "refresh":
				row.target = "self"
				row.value = clampi(row.value, 1, 50)
			desk.refresh()
			if redraw:
				rebuild.call_deferred(false),
		names
	)


func _qty(parent, start, low, high, action, step = 1.0):
	var field = SpinBox.new()
	field.min_value = low
	field.max_value = high
	field.step = step
	field.value = start
	field.update_on_text_changed = false
	field.value_changed.connect(func(n): action.call(int(n) if step >= 1.0 else n))
	return _grow(field, parent)


func _number(row, key, range_pair, label = ""):
	var h = _row()
	_label(h, label if label else C.word(key), 145)
	_qty(
		h,
		row.get(key, 100 if key in C.DOCTRINE else 0),
		range_pair[0],
		range_pair[1],
		func(value):
			doc.set_field(row, key, value)
			desk.refresh()
	)


func _bool(row, key, label = ""):
	var h = _row()
	_label(h, label if label else C.word(key), 165)
	var t = CheckButton.new()
	t.button_pressed = row.get(key, false)
	t.toggled.connect(
		func(value):
			doc.set_field(row, key, value)
			desk.refresh()
	)
	_grow(t, h)


func _collection(group, actions = true):
	var all = doc.data[group]
	var row = _row()
	_list(
		row,
		all.keys(),
		doc.current[group],
		func(key):
			doc.select(group, key)
			event_index = 0
			skill_index = 0
			rebuild.call_deferred(),
		all.values().map(func(o): return o.name)
	)
	if actions:
		var buttons = _row()
		_button(buttons, "新建", desk.create.bind(group, false))
		_button(buttons, "复制", desk.create.bind(group, true))
		_button(buttons, "删除", desk.ask_delete.bind(group))
	return all[doc.current[group]]


func _set_brush(brush):
	doc.brush = brush
	if brush == "unit" and doc.side < 0:
		doc.side = 0
	rebuild.call_deferred(false)


func _set_side(side):
	doc.side = side
	rebuild.call_deferred(false)


func _maps():
	var m = _collection("maps")
	_heading("画笔")
	var tools = _row()
	for key in ["terrain", "owner", "unit", "erase"]:
		_button(
			tools,
			{"terrain": "地形", "owner": "归属", "unit": "单位", "erase": "移除"}[key],
			_set_brush.bind(key),
			doc.brush == key
		)
	if doc.brush in ["terrain", "unit"]:
		var group = "terrain" if doc.brush == "terrain" else "units"
		_collection(group, false)
	if doc.brush != "erase":
		var sides = _row()
		for i in [0, 1] if doc.brush == "unit" else [-1, 0, 1]:
			_button(sides, Ink.Edition.ui(["湛蓝", "朱红", "中立"][i]), _set_side.bind(i), doc.side == i)
	_tip("左键拖动绘制，右键取样。画设施时会同时设置归属，移除只清除单位。")
	_heading("关卡设置")
	_edit(m, "name", "地图名称")
	_select(m, "weather", C.WEATHER, "初始天气")
	next_w = int(m.w)
	next_h = int(m.h)
	var dims = _row()
	_label(dims, "宽", 22)
	_qty(dims, m.w, 5, 32, func(n): next_w = n)
	_label(dims, "高", 22)
	_qty(dims, m.h, 5, 24, func(n): next_h = n)
	_button(form, "应用新尺寸", desk.resize_map)
	_edit(m, "desc", "地图说明", 180, true)


func _art(row, key, label):
	var bar = _row()
	_button(bar, ("更换" if row.has(key) else "导入") + label + " PNG", desk.load_icon.bind(key))
	if row.has(key):
		_button(bar, "恢复默认", desk.reset_icon.bind(key))


func _units():
	var u = _collection("units")
	_edit(u, "name", "兵种名称")
	_button(form, "编辑逐兵种伤害及演出  ›", desk.change_tab.bind("matchups"))
	var files = _row()
	_button(files, "导入兵种 CSV", desk.browse_matrix.bind("roster_import"))
	_button(files, "导出兵种 CSV", desk.browse_matrix.bind("roster_export"))
	_tip("本项 ID 为 " + doc.current.units + "。导入按 id 更新。新兵种需填新 id，另在 template 列指定现有兵种 ID。")
	var sprites = Ink.Edition.data.units.duplicate() if Ink.Edition.enabled else C.UNIT_ART
	if not u.sprite in sprites:
		sprites.append(u.sprite)
	_select(u, "sprite", sprites)
	_art(u, "blue_png", Ink.Edition.ui("蓝方"))
	_art(u, "red_png", Ink.Edition.ui("红方"))
	_tip("小图标可用单张正方形 PNG，或横排两帧的待机图。建议 32 × 32 或 64 × 32 像素。")
	_select(u, "domain", C.DOMAINS)
	_select(u, "armor", C.ARMOR)
	_select(u, "move_type", C.MOVES)
	for k in C.UNIT_LIMITS:
		_number(u, k, C.UNIT_LIMITS[k])
	_bool(u, "mobile")
	_bool(u, "amphibious")
	_heading("运输与潜航")
	_number(u, "berths", [0, 2])
	for flag in ["freight", "sonar", "dive"]:
		_bool(u, flag)
	_tip("可搭载相邻步兵。勾选载装甲后也能运送陆地装甲。潜航持续至己方下回合，只有带水下探测的单位能命中。")
	_heading("对各兵类的威力倍率 %")
	for key in C.ARMOR:
		_number(u.vs, key, [0, 400], "对" + C.word(key))
	_tip("未单独设对位时，倍率为 0 表示无法攻击。两栖单位能以 2 点机动消耗通过原本无法进入的水域。")


func _command_files(group, label):
	var bar = _row()
	_button(bar, "导入" + label + " CSV", desk.browse_matrix.bind(group + "_import"))
	_button(bar, "导出" + label + " CSV", desk.browse_matrix.bind(group + "_export"))


func _commanders():
	var c = _collection("commanders")
	_edit(c, "name", "指挥官姓名")
	_command_files("commanders", "指挥官")
	_tip("编号 " + doc.current.commanders + "。新增指挥官时请先导入所需技能。")
	_edit(c, "title", "称号", 30)
	if Ink.Edition.enabled:
		var source = Ink.Edition.data
		_select(
			c,
			"portrait",
			range(source.people.size()),
			"头像与立绘",
			source.people.map(func(entry): return entry[0] + "  /  " + entry[1])
		)
		_select(c, "nation", range(1, 6), "所属军团", source.factions.map(func(team): return team[0]))
		_select(
			c,
			"track",
			range(1, 48),
			"主题曲",
			source.music.values().map(func(tune): return "%02d  " % tune[4] + tune[0])
		)
		_tip("头像决定立绘与技能特写，军团决定兵种、建筑和旗帜。音乐室的个人绑定可覆盖主题曲。")
	else:
		_select(c, "portrait", range(C.PORTRAITS.size()), "头像", C.PORTRAITS)
	_art(c, "portrait_png", "头像")
	var titles = doc.data.skills.values().map(func(o): return o.name + " · " + str(int(o.cost)))
	_select(c, "skill", doc.data.skills.keys(), "普通技", titles)
	_select(c, "super_skill", [""] + doc.data.skills.keys(), "超级技", ["无"] + titles)
	_tip("两档技能分别设消耗，每回合只能选一档发动。旧角色可保留单技能。")
	_heading("常驻特长")
	_select(c, "stat", C.TRAITS, "强化项目", [], true)
	_number(c, "bonus", [-100, 200], "数值（可为负数）")
	if c.stat not in ["income", "battery"]:
		_select(c, "filter", C.FILTERS)
	_tip("威力、收入与生产优惠使用百分比。反击加倍率点数，远射只影响最小射程大于 1 的单位，越野取正值即可。")
	_heading("AI 偏好 · 仅电脑控制时生效")
	_tip("100 为标准值。调高某个权重，就会优先考虑相应行动。")
	for key in C.DOCTRINE:
		_number(
			c,
			key,
			C.DOCTRINE[key],
			{"attack": "主动作战 %", "occupy": "争夺设施 %", "caution": "规避损失 %", "support": "支援友军 %"}[key]
		)


func _skills():
	var d = _collection("skills")
	_edit(d, "name", "技能名称")
	_command_files("skills", "技能")
	_tip("编号 " + doc.current.skills + "。同一编号的多行效果整体替换该技能。")
	_number(d, "cost", [1, 100], "能量消耗")
	_heading("叠加效果")
	skill_index = clampi(skill_index, 0, d.effects.size() - 1)
	var bar = _row()
	_list(
		bar,
		range(d.effects.size()),
		skill_index,
		func(i):
			skill_index = i
			rebuild.call_deferred(false),
		range(d.effects.size()).map(func(i): return "%d · %s" % [i + 1, C.word(d.effects[i].kind)])
	)
	_button(bar, "加效果", _add_effect.bind(d))
	_button(bar, "移除", _remove_effect.bind(d))
	var e = d.effects[skill_index]
	_select(e, "kind", C.EFFECTS, "类型", [], true)
	_select(e, "target", ["self", "other"] if e.kind != "refresh" else ["self"])
	if e.kind not in ["funds", "charge"]:
		_select(e, "filter", C.FILTERS)
	_number(
		e,
		"value",
		[-99999, 99999] if e.kind == "funds" else ([1, 50] if e.kind == "refresh" else [-200, 200]),
		"数值"
	)
	_tip("修复、能量、补给金和再动立即生效。再动按编入顺序恢复指定队数，排除本回合新造和刚下船的队伍。其他效果持续至施放方下回合。")
	_edit(d, "desc", "技能说明（对战中显示）", 180, true)


func _add_effect(d):
	if d.effects.size() >= 12:
		desk.feedback("每个技能最多 12 个效果")
		return
	doc.change()
	d.effects.append({"kind": "heal", "target": "self", "value": 10, "filter": "all"})
	skill_index = d.effects.size() - 1
	rebuild.call_deferred(false)


func _remove_effect(d):
	if d.effects.size() <= 1:
		desk.feedback("至少保留一个效果")
		return
	doc.change()
	d.effects.remove_at(skill_index)
	skill_index = 0
	rebuild.call_deferred(false)


func _terrain():
	var tile = _collection("terrain")
	_edit(tile, "name", "地形名称")
	var images = C.TERRAIN_ART
	var captions = (
		images.map(func(id): return doc.data.terrain.get(id, {}).get("name", C.word(id)))
		if Ink.Edition.enabled
		else []
	)
	_select(tile, "sprite", images, "外观", captions, true)
	_art(tile, "tile_png", "地块")
	var effects = preload("res://core/field_events.gd").RULES
	if tile.sprite in effects:
		var info = effects[tile.sprite]
		_tip(info[2] + "。在对战规则中开启「特殊设施与火山」后生效。")
		var setting = _row()
		_label(setting, "影响兵力")
		_qty(
			setting,
			tile.get("pulse", info[1]),
			0,
			99,
			func(n):
				doc.set_field(tile, "pulse", n)
				desk.refresh()
		)
	_select(tile, "role", C.ROLES)
	_select(tile, "produce", ["", "land", "sea", "sky"])
	for key in C.TERRAIN_LIMITS:
		_number(tile, key, C.TERRAIN_LIMITS[key], "占领所需" if key == "capture" else C.word(key))
	_heading("各类移动消耗")
	for key in C.MOVES:
		_number(tile.cost, key, [0, 15])
	_tip("移动消耗为 0 表示不可通行。普通地形占领值为 0，设施必须大于 0。")


func _toggle_local(enable):
	local_rules = enable
	rebuild.call_deferred()


func _toggle_rule(key):
	doc.change()
	var overrides = doc.map.overrides
	if overrides.has(key):
		overrides.erase(key)
	else:
		overrides[key] = doc.data.rules.get(key, false)
	rebuild.call_deferred(false)


func _rules():
	var buttons = _row()
	_button(buttons, "全局默认", _toggle_local.bind(false), not local_rules)
	_button(buttons, "按地图覆盖", _toggle_local.bind(true), local_rules)
	if local_rules:
		_collection("maps", false)
		_tip("按 + 为当前地图设置独立数值，按 − 恢复继承全局默认。")
	else:
		_tip("地图可以单独覆盖规则。信号目标设为 0 时关闭信号胜利。")
	var d = doc.map.overrides if local_rules else doc.data.rules
	var specs = C.RULES.merged(C.COMBAT_RULES)
	for k in specs:
		if k == "hp_steps":
			_heading("交锋细则")
			_tip("十格兵力向上取整，每格发挥 10%。地形防护可随驻军剩余格数降低。关闭相邻限制时，幸存者在射程内即可反击。")
		if local_rules:
			var h = _row()
			var value = doc.data.rules.get(k, false)
			var text = str(int(value)) if not value is bool else ("开" if value else "关")
			_button(
				h,
				"−   取消单独设置" if d.has(k) else "+   " + C.RULE_LABELS[k] + "   ·   " + text,
				_toggle_rule.bind(k)
			)
			if not d.has(k):
				continue
		if specs[k].is_empty():
			_bool(d, k, C.RULE_LABELS[k])
		else:
			_number(d, k, specs[k], C.RULE_LABELS[k])


func _events():
	var m = _collection("maps", false)
	var events = m.events
	_button(form, "插入可试玩的二选一示例", _add_branch)
	var h = _row()
	_button(h, "新增事件", _new_event)
	if events.size() > 0:
		_button(h, "移除此条", _remove_event)
	else:
		_tip("当前地图没有剧情。新建事件，可按日期、占领、到达坐标等条件触发。")
		_routes(m)
		return
	event_index = clampi(event_index, 0, events.size() - 1)
	_list(
		_row(),
		range(events.size()),
		event_index,
		func(i):
			event_index = i
			rebuild.call_deferred(false),
		range(events.size()).map(
			func(i): return "%02d · %s / %s" % [i + 1, C.word(events[i].trigger), C.word(events[i].kind)]
		)
	)
	var ev = events[event_index]
	_select(ev, "trigger", C.TRIGGERS, "触发条件", [], true)
	_select(ev, "side", [0, 1], "作用阵营", [Ink.Edition.ui("湛蓝"), Ink.Edition.ui("朱红")])
	if ev.trigger == "day":
		_number(ev, "day", [1, 99], "第几天")
	if ev.trigger in ["signal", "funds"]:
		_number(ev, "threshold", [0, 99999], "条件阈值")
	_edit(ev, "needs", "前置分支标记", 24)
	_select(ev, "kind", C.EVENTS, "执行效果", [], true)
	if ev.kind == "choice":
		_edit(ev, "answer_a", "选项一", 22)
		_edit(ev, "flag_a", "分支标记一", 24)
		_edit(ev, "answer_b", "选项二", 22)
		_edit(ev, "flag_b", "分支标记二", 24)
		_tip("两项分别填写唯一标记，让其他事件用前置分支标记识别本次选择。")
	if ev.kind == "spawn":
		_select(
			ev, "unit", doc.data.units.keys(), "增援单位", doc.data.units.values().map(func(o): return o.name)
		)
	if ev.kind == "weather":
		_select(ev, "weather", C.WEATHER, "变为")
	if ev.kind in ["funds", "charge", "heal"]:
		_number(ev, "value", [-99999, 99999])
	if ev.kind == "spawn" or ev.trigger == "enter":
		_heading("点左侧地图选位置 · (%d, %d)" % [int(ev.pos) % int(m.w) + 1, int(ev.pos / m.w) + 1])
	_edit(ev, "speaker", "发言人")
	_edit(ev, "text", "通讯内容（可留空）", 320, true)
	if Ink.Edition.enabled:
		var source = Ink.Edition.data
		var scores = source.music.values().map(func(t): return "%02d  " % t[4] + t[0])
		var sounds = source.fx.values().slice(0, 64).map(func(f): return "%02d  " % f[1] + f[0])
		_select(ev, "score_track", range(48), "对白配乐", ["跟随场景"] + scores)
		_select(ev, "cue", range(65), "触发音效", ["默认"] + sounds)
		_tip("配乐在对应对白出现时播放，读完后恢复。没有对白的事件也能单独触发音效。")
	_tip("每条事件执行一次，同条件按列表顺序触发。行动方与效果方相同。增援格被占时，调到最近合法空格。")
	var sortbar = _row()
	_button(sortbar, "上移", _move_event.bind(-1))
	_button(sortbar, "下移", _move_event.bind(1))
	_routes(m)


func _routes(m):
	_heading("战后跳转")
	_tip("选择后续地图，结算时可继续下一关。每关使用各自的初始资源与单位。")
	for k in ["blue", "red", "draw"]:
		_route_field(m, k)


func _route_field(m, k):
	var h = _row()
	_label(h, Ink.Edition.ui({"blue": "蓝方获胜", "red": "红方获胜", "draw": "平局"}[k]))
	var names = ["结束"]
	for key in doc.data.maps:
		names.append(doc.data.maps[key].name)
	_list(
		h,
		[""] + doc.data.maps.keys(),
		m.get("routes", {}).get(k, ""),
		func(key):
			doc.change()
			if not m.has("routes"):
				m.routes = {}
			m.routes[k] = key
			desk.refresh(),
		names
	)


func _add_branch():
	var error = doc.branch_example()
	if error:
		desk.feedback(error)
		return
	event_index = doc.map.events.size() - 3
	desk.refresh()
	desk.feedback("已新增一个选择和两条不同的支援指令，点试玩查看", false)
	rebuild.call_deferred()


func _move_event(by):
	var list = doc.map.events
	var dest = event_index + by
	if dest < 0 or dest >= list.size():
		return
	doc.change()
	var ev = list.pop_at(event_index)
	list.insert(dest, ev)
	event_index = dest
	rebuild.call_deferred(false)


func _new_event():
	var err = doc.new_event()
	if err:
		desk.feedback(err)
	event_index = doc.map.events.size() - 1
	rebuild.call_deferred()


func _remove_event():
	doc.change()
	doc.map.events.remove_at(event_index)
	event_index = 0
	rebuild.call_deferred()


func _pack():
	_edit(doc.data, "name", "内容包名称", 32)
	_heading("本机管理")
	_button(form, "保存到本地", desk.save_pack)
	_button(form, "检查所有定义", desk.validate_pack)
	_button(form, "逐项核对价格和技能", desk.driver.show_inventory)
	_button(form, "重新打开本地副本", desk.request_load.bind("local"))
	_button(form, "从内置群岛重新开始", desk.request_load.bind("stock"))
	_heading("独立文件")
	_button(form, "导入 JSON 文件", desk.browse.bind(false))
	_button(form, "导出 JSON 副本", desk.browse.bind(true))
	_tip("导入先检查再替换编辑区，可撤销。保存后「出击准备」会增加自定义内容包。试玩始终独立运行。")


func _choose_pair_side(value, side):
	if side == 0:
		doc.select("units", value)
	else:
		desk.trial.target = value
	doc.last_edit = ""
	rebuild.call_deferred(false)


func _swap_pair():
	desk.trial.reverse(doc)
	rebuild.call_deferred(false)


func _set_page(page):
	desk.trial.tab = page
	desk.nav.index = 4 + page
	rebuild.call_deferred()


func _set_base(source, target, value, refresh_panel):
	if doc.set_matchup(source, target, value):
		desk.refresh()
		desk.feedback("已恢复兵类倍率" if value == null else "已单独设置该方向，反向不变", false)
	if refresh_panel:
		rebuild.call_deferred(false)


func _pairs():
	var t = desk.trial
	t.ensure(doc)
	var roster = doc.data.units
	var src = doc.current.units
	var dst = t.target
	var source = roster[src]
	var names = []
	for key in roster:
		names.append(roster[key].name + "  ·  " + key)
	for side in 2:
		var h = _row()
		_label(h, "先手" if side == 0 else "受击", 58, Ink.TEAMS[(t.first + side) % 2])
		_list(h, roster.keys(), src if side == 0 else dst, _choose_pair_side.bind(side), names)
	var operations = _row()
	_button(operations, "交换双方", _swap_pair)
	_button(operations, "预演  ▶", desk.preview_exchange, true)
	var tabs = _row()
	for i in 3:
		_button(tabs, ["伤害", "条件", "演出"][i], _set_page.bind(i), t.tab == i)
	match t.tab:
		0:
			var amount = C.Pairs.base(source, dst, roster[dst])
			var row = _row()
			_label(row, "基础伤害", 111)
			var qty = _qty(
				row, amount, 0, C.Pairs.MAX_BASE, func(value): _set_base(src, dst, value, false), 0.01
			)
			qty.set_meta("field_key", "base")
			qty.set_meta("pad_step", 1.0)
			var tools = _row()
			_button(tools, "禁止攻击", _set_base.bind(src, dst, 0, true))
			_button(tools, "恢复继承", _set_base.bind(src, dst, null, true))
			_tip(
				(
					"该兵类默认值 %s。手动输入数值后按 Enter 确认，0 禁用，支持两位小数。"
					% C.Pairs.label(C.Pairs.inherited(source, roster[dst]))
				)
			)
			_heading("批量编辑  /  CSV")
			var io = _row()
			_button(io, "导入", desk.browse_matrix.bind("import"))
			_button(io, "导出覆盖", desk.browse_matrix.bind("sparse"))
			_button(io, "导出全表", desk.browse_matrix.bind("full"))
			_tip("首列放先手兵种，首行放受击兵种。空白恢复继承，未列出的对位不变。全表会写出所有有效数值。")
		1:
			var team = _row()
			_label(team, "先手方", 78)
			_list(team, [0, 1], t.first, _first_side, [Ink.Edition.ui("湛蓝"), Ink.Edition.ui("朱红")])
			var distances = range(17)
			var labels = ["自动取最短射程"]
			for n in range(1, 17):
				labels.append("%d 格" % n)
			var h = _row()
			_label(h, "距离", 78)
			_list(
				h,
				distances,
				t.distance,
				func(n):
					t.distance = n
					desk.queue_redraw(),
				labels
			)
			var sky = _row()
			_label(sky, "天气", 78)
			_list(
				sky,
				C.WEATHER,
				t.weather,
				func(k):
					t.weather = k
					desk.queue_redraw()
			)
			for i in 2:
				_heading(["先手条件", "受击条件"][i])
				var points = _row()
				_label(points, "兵力", 78)
				_qty(points, t.hp[i], 1, 100, _trial_value.bind("hp", i))
				var leaders = _row()
				_label(leaders, "指挥官", 78)
				_list(
					leaders,
					doc.data.commanders.keys(),
					t.officers[i],
					_trial_value.bind("officers", i),
					doc.data.commanders.values().map(func(row): return row.name)
				)
				var land = _row()
				_label(land, "地形", 78)
				_list(
					land,
					[""] + doc.data.terrain.keys(),
					t.ground[i],
					_trial_value.bind("ground", i),
					["自动适配"] + doc.data.terrain.values().map(func(row): return row.name)
				)
			_tip("兵力、天气、距离与地形仅用于预演。沿用当前地图的交锋规则，试玩地图时保留双方指挥官。")
		2:
			_heading("先手兵种的动作")
			var styles = _row()
			_label(styles, "轨迹", 116)
			var default_style = "arc" if source.min > 1 else ("wave" if source.domain == "sky" else "pulse")
			_list(
				styles,
				C.Pairs.STYLES,
				source.get("motion", default_style),
				_style_value.bind(source, "motion"),
				["闪光", "弧线", "突进", "波纹"]
			)
			for key in C.Pairs.LIMITS:
				var h = _row()
				var labels = {"phase_ms": "时长（毫秒）", "impact_pct": "命中时点 %", "formation": "满编数量"}
				_label(h, labels[key], 121)
				var bounds = C.Pairs.LIMITS[key]
				var fallback = 5 if key == "formation" and source.armor == "soft" else C.Pairs.DEFAULTS[key]
				var field = _qty(
					h, source.get(key, fallback), bounds[0], bounds[1], _style_value.bind(source, key)
				)
				if key == "phase_ms":
					field.set_meta("pad_step", 20)
			_heading("横排帧图  /  PNG")
			_tip(Ink.Edition.ui("2–16 帧，每帧为 16–128 像素正方形。蓝方向右，红方向左。无帧图时使用内置动作。"))
			for i in C.Pairs.SHEETS.size():
				_art(source, C.Pairs.SHEETS[i], Ink.Edition.ui(["蓝方出击", "红方出击", "蓝方受击", "红方受击"][i]))


func _first_side(value):
	desk.trial.first = value
	rebuild.call_deferred(false)


func _trial_value(value, key, i):
	desk.trial.get(key)[i] = value
	desk.queue_redraw()


func _style_value(value, unit, key):
	doc.set_field(unit, key, value)
	desk.refresh()
