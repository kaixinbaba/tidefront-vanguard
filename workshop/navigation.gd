extends RefCounted
## Logical focus survives rebuilding an entire native form. Text boxes own their IME while editing.
const Controls = preload("res://presentation/controls.gd")
var desk
var widgets = []
var zone = "form"
var index = 0
var tool = 3
var pos = -1
var typing = false
var saved_field = ""
var generation = 0


func start_form():
	var owner = desk.get_viewport().gui_get_focus_owner()
	var previous = find_widget(owner)
	saved_field = ""
	if previous >= 0:
		index = previous
		saved_field = widgets[index].get_meta("field_key", "")
	widgets = []
	typing = false
	generation += 1


func complete_form():
	if saved_field:
		for i in widgets.size():
			if widgets[i].get_meta("field_key", "") == saved_field:
				index = i
				break
	index = clampi(index, 0, maxi(0, widgets.size() - 1))
	restore.call_deferred(generation)


func register(control):
	widgets.append(control)
	if control is LineEdit or control is TextEdit:
		control.gui_input.connect(_edit_input.bind(control))
	elif control is SpinBox:
		control.get_line_edit().gui_input.connect(_edit_input.bind(control))


func _edit_input(ev, widget):
	if ev is InputEventMouseButton and ev.pressed:
		typing = true
		zone = "form"
		index = widgets.find(widget)


func find_widget(owner):
	if owner == null:
		return -1
	for i in widgets.size():
		if widgets[i] == owner or widgets[i].is_ancestor_of(owner):
			return i
	return -1


func restore(version = -1):
	if not desk.is_visible_in_tree() or (version >= 0 and version != generation):
		return
	if widgets.is_empty() or desk.files.visible or desk.dialog.visible:
		return
	index = clampi(index, 0, widgets.size() - 1)
	if zone != "form":
		return
	var e = widgets[index]
	if e is SpinBox:
		e.get_line_edit().grab_focus()
	else:
		e.grab_focus()
	desk.inspect.scroll.ensure_control_visible(e)
	desk.queue_redraw()


func release():
	var owner = desk.get_viewport().gui_get_focus_owner()
	if owner:
		owner.release_focus()
	typing = false


func on_input(event) -> bool:
	if event is InputEventMouseButton and event.pressed:
		zone = "form"
		typing = false
		desk.queue_redraw()
		return false
	var owner = desk.get_viewport().gui_get_focus_owner()
	var found = find_widget(owner)
	if found >= 0:
		index = found
	elif not owner:
		typing = false
	var editing = owner is LineEdit or owner is TextEdit
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_LEFT_STICK:
		desk.driver.show_inventory()
		return true
	if event is InputEventKey and event.pressed:
		if (
			not typing
			and event.keycode == KEY_C
			and not (event.ctrl_pressed or event.meta_pressed or event.alt_pressed or event.echo)
		):
			desk.driver.show_inventory()
			return true
		if event.ctrl_pressed or event.meta_pressed:
			if event.keycode == KEY_S:
				release()
				desk.save_pack.call_deferred()
				restore.call_deferred()
				return true
			if event.keycode == KEY_Z and not (typing and editing):
				desk.travel(event.shift_pressed)
				return true
			if event.ctrl_pressed and event.meta_pressed and event.keycode == KEY_F:
				desk.driver.toggle_screen()
				return true
			return false
		if editing and typing:
			if (
				event.keycode == KEY_ESCAPE
				or (owner is LineEdit and event.keycode in [KEY_ENTER, KEY_KP_ENTER])
			):
				release()
				restore.call_deferred()
				return true
			return false
		if zone == "form" and not typing and event.keycode in [KEY_DELETE, KEY_BACKSPACE]:
			return true
	var cmd = desk.driver.controls.read(event)
	if cmd == "":
		if event is InputEventKey and event.pressed and editing and not typing:
			return true
		return false
	desk.pad = desk.driver.controls.pad
	if event is InputEventKey and event.shift_pressed and cmd == "next":
		cmd = "prev"
	if typing:
		if cmd == "back":
			release()
			restore.call_deferred()
			return true
		if desk.pad:
			typing = false
		else:
			return false
	act(cmd)
	return true


func act(cmd):
	desk.queue_redraw()
	if cmd == "screen":
		desk.driver.toggle_screen()
		return
	if cmd == "pause":
		if zone == "bar":
			zone = "form"
			restore()
		else:
			release()
			zone = "bar"
			tool = 3
			desk.feedback("左右选择工具，确认执行，返回键回到属性面板", false)
		return
	if cmd in ["prev", "next"]:
		var sections = desk.SECTIONS.keys()
		var next = posmod(sections.find(desk.section) + (1 if cmd == "next" else -1), sections.size())
		desk.change_tab(sections[next])
		return
	if cmd in ["fast", "end"]:
		desk.travel(cmd == "end")
		return
	if cmd == "back":
		if zone == "form":
			desk.exit_studio()
		else:
			zone = "form"
			restore()
			desk.feedback("返回属性面板", false)
		return
	if zone == "bar":
		if cmd in ["left", "up"]:
			tool = posmod(tool - 1, 6)
		elif cmd in ["right", "down"]:
			tool = (tool + 1) % 6
		elif cmd == "accept":
			zone = "form"
			match tool:
				0:
					desk.travel(false)
				1:
					desk.travel(true)
				2:
					desk.validate_pack()
				3:
					desk.save_pack()
				4:
					desk.preview()
				5:
					desk.exit_studio()
			restore.call_deferred()
		return
	if cmd == "threat":
		if desk.section == "campaigns":
			desk.routes.step()
			return
		if desk.section == "matchups":
			if zone == "matrix":
				zone = "form"
				restore()
			else:
				release()
				zone = "matrix"
				desk.feedback("方向键选对位，确认预演，返回键编辑数值", false)
			return
		if not desk.section in ["maps", "events"]:
			desk.change_tab("maps")
		if zone == "board":
			zone = "form"
			restore()
			desk.feedback("上下选择字段，左右切换数值", false)
		else:
			release()
			zone = "board"
			if pos < 0 or pos >= desk.doc.map.tiles.size():
				pos = int(desk.doc.map.tiles.size() / 2)
			desk.hover_pos = pos
			desk.feedback("方向键移动，确认绘制，返回键回到属性面板", false)
		return
	if zone == "matrix":
		if Controls.DELTAS.has(cmd):
			var delta = Controls.DELTAS[cmd]
			desk.matrix.move(desk, delta.x, delta.y)
		elif cmd in ["accept", "skill"]:
			desk.preview_exchange()
		return
	if zone == "board":
		var w = int(desk.doc.map.w)
		var h = int(desk.doc.map.h)
		pos = clampi(pos, 0, w * h - 1)
		if Controls.DELTAS.has(cmd):
			var dir = Controls.DELTAS[cmd]
			pos = clampi(pos % w + dir.x, 0, w - 1) + w * clampi(int(pos / w) + dir.y, 0, h - 1)
		elif cmd == "accept":
			desk._brush(pos, true)
		elif cmd == "skill" and desk.section == "maps":
			desk.doc.sample(pos)
			desk.inspect.rebuild(false)
			desk.feedback("已取样当前格", false)
		desk.hover_pos = pos
		return
	if cmd == "skill":
		desk.preview()
		return
	if widgets.is_empty():
		return
	if cmd in ["up", "down"]:
		index = posmod(index + (1 if cmd == "down" else -1), widgets.size())
		restore()
		return
	var node = widgets[index]
	if cmd not in ["left", "right", "accept"]:
		return
	var direction = -1 if cmd == "left" else 1
	if node is OptionButton:
		if node.item_count == 0:
			return
		var item = posmod(node.selected + direction, node.item_count)
		node.select(item)
		node.item_selected.emit(item)
	elif node is CheckButton:
		node.button_pressed = not node.button_pressed
	elif node is SpinBox and cmd != "accept":
		node.value = clampf(
			node.value + direction * node.get_meta("pad_step", node.step), node.min_value, node.max_value
		)
	elif cmd == "accept" and (node is LineEdit or node is TextEdit or node is SpinBox):
		if desk.pad:
			desk.feedback("文字请用键盘输入，数值可用左右方向键调整", false)
			return
		typing = true
		restore()
		if node is SpinBox:
			node.get_line_edit().edit()
			node.get_line_edit().select_all()
		elif node is LineEdit:
			node.edit()
			node.select_all()
		desk.feedback("正在输入，Esc 结束编辑", false)
	elif node is Button and cmd == "accept":
		node.pressed.emit()
	else:
		index = posmod(index + direction, widgets.size())
		restore()


func hint():
	if zone == "matrix":
		return "方向键选格   A 预演   B 返回" if desk.pad else "方向键选格   Enter 预演   Esc 返回"
	if typing:
		return "Esc 结束输入"
	if zone == "board":
		return "A 绘制   Y 取样   B 返回" if desk.pad else "Enter 绘制   R 取样   Esc 返回"
	if zone == "bar":
		return "左右选工具   确认执行"
	if desk.section == "campaigns":
		return "X 换章    Y 试玩    Start 工具" if desk.pad else "F 换章    R 试玩    P 工具"
	if desk.section == "matchups":
		return "X 对位表    Y 预演    Start 工具" if desk.pad else "F 对位表    R 预演    P 工具"
	return "肩键 换页   X 画布   Start 工具" if desk.pad else "Tab 换页    F 画布    P 工具"
