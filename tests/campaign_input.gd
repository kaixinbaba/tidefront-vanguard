extends SceneTree
## Exercise the actual front end. Only runs in the non-writing QA mode.
const Routes = preload("res://core/campaign.gd")
const Book = preload("res://workshop/campaign_book.gd")
var app
var studio
var out = ""
var checks = 0
var failures = 0


func _init():
	call_deferred("run")


func check(ok, note):
	checks += 1
	if not ok:
		printerr("FAIL ", note)
		failures += 1
	return ok


func settle(label = ""):
	for i in 4:
		await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		if label and out:
			var img = root.get_texture().get_image()
			check(img.save_png(out.path_join(label + ".png")) == OK, "capture " + label)


func tap(point):
	var motion = InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	for state in [true, false]:
		var ev = InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = state
		ev.position = point
		ev.global_position = point
		root.push_input(ev, true)
	await settle()


func button(text):
	for w in studio.inspect.form.find_children("*", "Button", true, false):
		if w.text == text or (text.begins_with("＋") and w.text.begins_with("＋")):
			studio.inspect.scroll.ensure_control_visible(w)
			await settle()
			await tap(w.get_global_rect().get_center())
			return
	check(false, "button missing " + text)


func press(code, pad = false):
	for state in [true, false]:
		var ev = InputEventJoypadButton.new() if pad else InputEventKey.new()
		ev.pressed = state
		if pad:
			ev.button_index = code
		else:
			ev.keycode = code
		root.push_input(ev, true)
		await process_frame
	await settle()


func run():
	var args = OS.get_cmdline_user_args()
	if not "--qa" in args:
		quit(1)
		return
	if args.size() > 1:
		out = args[1]
		DirAccess.make_dir_recursive_absolute(out)
	# Synthetic events enter the viewport directly. Ignore concurrent user input.
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_input_event_callback(Callable())
	app = preload("res://main.tscn").instantiate()
	root.add_child(app)
	await settle("home")
	await press(KEY_F)
	var room = app.campaigns
	if not check(app.active == room, "F opens campaign room"):
		quit(1)
		return
	await settle("campaigns")
	await press(KEY_H)
	check(room.atlas and room.sea.points.size() == 7, "graph covers all seven maps")
	await settle("chart")
	await press(JOY_BUTTON_RIGHT_SHOULDER, true)
	check(room.chapter == "strait", "select a branch with pad")
	await press(JOY_BUTTON_X, true)
	check(app.active == app.play and app.rehearsal and app.demo, "practice from selected chapter")
	check(app.play.b.s.arena == "strait" and app.play.b.beacon >= 0, "objective in practice")
	await press(KEY_ENTER)
	app.play.banner = 0
	app.clear_notice()
	await settle("objective")
	await press(KEY_P)
	await tap(Vector2(613, 593))
	check(
		app.active == room and room.atlas and not app.demo and not app.rehearsal,
		"rehearsal goes back to chart"
	)
	await tap(room.sea.points.shoal)
	check(room.chapter == "shoal", "select stage with mouse")
	await press(KEY_ENTER)
	check(not room.atlas, "details return to preview")
	await press(JOY_BUTTON_RIGHT_SHOULDER, true)
	check(room.chapter != "shoal", "shoulder changes chapter preview")
	await press(KEY_Q)
	check(room.chapter == "shoal", "previous preview")
	await tap(Vector2(289, 667))
	check(room.chapter == "ferry", "visit alternate link")
	await press(JOY_BUTTON_Y, true)
	studio = app.studio
	if not check(studio and app.active == studio and studio.section == "campaigns", "Y opens editor"):
		quit(1)
		return
	var doc = studio.doc
	var base_maps = doc.data.maps.size()
	var base_skills = doc.data.skills.size()
	await settle("editor")
	await button("三关样板")
	if not check(doc.campaign_key == "tour_1" and doc.data.maps.size() == base_maps + 3, "starter created"):
		quit(1)
		return
	var id = doc.campaign_key
	var hero = doc.current.commanders
	var unit = doc.current.units
	var stages = Book.current(doc).stages
	var first = doc.map_id
	var last = stages[first].detour
	check(studio.dirty and doc.map.units[0].type == unit, "new unit in first chapter")
	await settle("starter")
	await tap(Vector2(545, 49))
	check(not studio.dirty and not doc.data.campaigns.has(id), "single undo rolls back starter")
	await tap(Vector2(646, 49))
	stages = Book.current(doc).stages
	check(doc.campaign_key == id and doc.map_id == first, "redo selects draft")
	await press(KEY_F)
	check(doc.map_id != first, "editor chapter key")
	await tap(Vector2(775, 257))
	check(doc.map_id == first, "jump to entry")
	await button("任务")
	studio.routes._task("secure")
	await settle()
	var target_map = studio.routes.panel.chart
	var goal = 5 + 4 * int(doc.map.w)
	await tap(target_map.cell(goal).get_center())
	check(stages[first].mission.x == 6 and stages[first].mission.y == 5, "place mission target with mouse")
	await settle("mission")
	studio.routes._coordinate(1, "x")
	check(studio.error_state and not studio.validate_pack(), "typed target gets immediate feedback")
	studio.routes._coordinate(6, "x")
	check(not studio.error_state and studio.validate_pack(), "correction restores valid objective")
	studio.routes._task("")
	await settle()
	await button("阵容")
	await settle("lineup")
	await button("二方" if doc.data.get("edition") == "vanguard" else "红方")
	await button("复制此人及技能，设为本章指挥官")
	check(
		stages[first].rival == doc.current.commanders and doc.data.skills.size() == base_skills + 4,
		"new rival bound"
	)
	await button("＋")
	check(stages[first].red_pool.size() == 1 and not stages[first].blue_pool, "side restriction")
	await button("清空限制，允许全部兵种")
	check(not stages[first].red_pool, "reset restriction")
	await button("一方" if doc.data.get("edition") == "vanguard" else "蓝方")
	await button("改首支部队的兵种")
	check(studio.section == "units" and doc.current.units == unit, "edit deployed unit")
	await tap(Vector2(88, 713))
	await button("改技能")
	check(
		studio.section == "skills" and doc.current.skills == doc.data.commanders[hero].skill,
		"edit private power"
	)
	await tap(Vector2(88, 713))
	await button("故事")
	for control in studio.nav.widgets:
		if control.get_meta("field_key", "") == "name":
			control.text = "蓝湾三部曲"
			control.text_changed.emit(control.text)
	check(Book.current(doc).name == "蓝湾三部曲", "renamed with native text input")
	await settle("story")
	await tap(Vector2(1034, 51))
	var p = app.play
	if not check(app.active == p and app.demo and p.b.s.leaders[0] == hero, "trial uses new captain"):
		quit(1)
		return
	app.clear_notice()
	await settle("choice")
	await press(KEY_RIGHT)
	await press(KEY_ENTER)
	check(Routes.FORK in p.b.s.flags, "choice applied")
	while p.b.s.messages:
		app.dispatch("accept")
	p.b.finish(0, "演练结束")
	await settle("result")
	check(p.next_arena() == last and p.outcome == 2, "fork shown on result")
	await press(JOY_BUTTON_A, true)
	check(p.b.s.arena == last and p.b.course.step == 2 and app.demo, "carry trial to next chapter")
	p._restart()
	check(p.b.course.step == 2 and p.b.s.arena == last, "retry stays in chapter")
	await press(KEY_P)
	await tap(Vector2(600, 596))
	check(app.active == studio and studio.section == "campaigns", "return to editor")
	await tap(Vector2(893, 51))
	check(not studio.dirty and app.custom.campaigns[id].name == "蓝湾三部曲", "save edited campaign")
	await tap(Vector2(1166, 52))
	check(
		app.active == room and room.tours[room.index].key == id and room.tours[room.index].local,
		"return to local campaign"
	)
	await tap(Vector2(1193, 509))
	check(room.slot == 1, "independent slot controls")
	room.slots[1] = "保留旧局"
	await press(JOY_BUTTON_START, true)
	await settle("overwrite")
	check(room.warning and not room.confirm, "overwrite defaults to no")
	await press(KEY_ENTER)
	check(app.active == room and not room.warning, "overwrite cancelled")
	room.slots[1] = ""
	await tap(Vector2(1193, 255))
	await tap(Vector2(1193, 255))
	check(room.mode == 2, "AI versus AI selected")
	await tap(Vector2(807, 659))
	check(
		app.active == p and not app.demo and p.b.course.slot == 1 and p.b.s.arena == first,
		"real campaign from entry"
	)
	app.exchanges = false
	for i in 7000:
		p.advance(5.0)
		if p.b.s.winner >= 0 and not p.b.s.messages and not p.remaining:
			break
	await settle("autoplay")
	check(p.b.s.winner >= 0 and p.b.history.size() > 4, "AI finished a stage via Play.advance")
	var next = p.next_arena()
	if next:
		await press(KEY_ENTER)
		check(p.b.s.arena == next and p.b.course.step == 2 and p.b.s.mode == 2, "real stage transition")
	app.leave_match()
	await press(KEY_ESCAPE)
	check(app.active == app.front, "room exits to main menu")
	await tap(Vector2(1006, 249) if app.stock.get("edition") == "vanguard" else Vector2(653, 657))
	check(app.active == room, "home button")
	await press(KEY_V)
	check(app.active == app.mixer, "music room on top of lobby")
	app.mixer.sample_effect(app.mixer.effects.find("hull") - app.mixer.effect)
	await settle("effects")
	await press(KEY_H)
	check(
		app.mixer.files.visible and app.mixer.choosing_effect and app.mixer.file_key == "hull",
		"fx file chooser"
	)
	app.mixer.files.hide()
	await press(KEY_ESCAPE)
	check(app.active == room, "return to room from music")
	print("CAMPAIGN INPUT checks=", checks, " failures=", failures)
	quit(1 if failures else 0)
