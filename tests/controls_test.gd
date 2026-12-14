extends SceneTree
## Dispatch real Godot input events through the viewport. No fake command shortcuts.
var app
var failed = 0
var count = 0


func _init():
	call_deferred("run")


func expect(ok, message):
	count += 1
	if not ok:
		failed += 1
		printerr("FAIL ", message)


func key(code):
	for down in [true, false]:
		var ev = InputEventKey.new()
		ev.keycode = code
		ev.pressed = down
		Input.parse_input_event(ev)
		await process_frame


func button(code):
	for down in [true, false]:
		var ev = InputEventJoypadButton.new()
		ev.button_index = code
		ev.pressed = down
		Input.parse_input_event(ev)
		await process_frame


func axis(id, direction):
	for value in [0.12 * direction, direction, 0.0]:
		var ev = InputEventJoypadMotion.new()
		ev.axis = id
		ev.axis_value = value
		Input.parse_input_event(ev)
		await process_frame


func run():
	if not "--qa" in OS.get_cmdline_user_args():
		quit(1)
		return
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	print("Attached controller count ", Input.get_connected_joypads().size())
	var f = app.front
	var v = app.play
	await key(KEY_ENTER)
	expect(f.page == "setup", "keyboard to setup")
	await key(KEY_DOWN)
	await key(KEY_RIGHT)
	expect(f.arena == 1 and f.row == 0, "keyboard changes map")
	await key(KEY_LEFT)
	await key(KEY_UP)
	await key(KEY_ENTER)
	expect(app.active == v and v.cursor == 48, "keyboard start")
	await key(KEY_ENTER)
	expect(v.state == "move" and v.paths.has(35), "choose scout")
	await key(KEY_UP)
	await key(KEY_RIGHT)
	await key(KEY_RIGHT)
	expect(v.cursor == 35, "navigate to city")
	await key(KEY_ENTER)
	expect(v.state == "orders" and v.options[0].kind == "claim", "capture offered")
	await key(KEY_ESCAPE)
	expect(v.state == "move" and v.b.unit(1).pos == 48, "cancel preview")
	await key(KEY_ENTER)
	await key(KEY_ENTER)
	expect(v.b.unit(1).progress == 10 and v.b.unit(1).done, "commit claim")
	v.remaining = 0
	await key(KEY_TAB)
	expect(not v.b.at(v.cursor).done, "next unacted unit")
	await key(KEY_F)
	expect(not v.danger.is_empty(), "threat display")
	await key(KEY_ESCAPE)
	expect(v.danger.is_empty() and v.modal == "", "cancel overlay")
	await key(KEY_E)
	expect(v.modal == "end" and v.b.s.turn == 0, "end confirmation")
	await key(KEY_ENTER)
	expect(v.b.s.turn == 1 and v.b.bot_turn(), "AI takes turn")
	for i in 70:
		if v.b.s.turn == 0:
			break
		v.advance(1.0)
	expect(v.b.s.turn == 0 and v.b.s.day == 2 and v.b.history.size() > 4, "AI returns controls")
	await button(JOY_BUTTON_START)
	expect(v.modal == "pause" and v.pad, "pause by pad")
	await button(JOY_BUTTON_B)
	expect(v.modal == "", "resume by pad")
	await button(JOY_BUTTON_DPAD_RIGHT)
	expect(v.cursor == 36, "dpad")
	await axis(JOY_AXIS_LEFT_X, -1.0)
	expect(v.cursor == 35, "stick with dead zone")
	await button(JOY_BUTTON_A)
	expect(v.state == "move", "pad select")
	await button(JOY_BUTTON_A)
	await button(JOY_BUTTON_A)
	expect(v.b.s.owners[35] == 0, "pad captures city")
	v.remaining = 0
	await button(JOY_BUTTON_RIGHT_SHOULDER)
	expect(v.cursor != 35, "pad next unit")
	await button(JOY_BUTTON_Y)
	expect(v.modal in ["skill", "ability"], "pad skill")
	await button(JOY_BUTTON_B)
	await button(JOY_BUTTON_X)
	expect(v.danger_id != -1, "pad threat")
	await axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	expect(v.ai_speed == 1, "toggle AI speed")
	await axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	expect(v.modal == "end", "pad trigger end")
	await button(JOY_BUTTON_B)
	await button(JOY_BUTTON_BACK)
	expect(app.active == app.guide, "handbook from controller")
	await button(JOY_BUTTON_B)
	expect(app.active == v, "return from handbook")
	await button(JOY_BUTTON_START)
	await button(JOY_BUTTON_DPAD_UP)
	await button(JOY_BUTTON_A)
	expect(app.active == f and f.page == "home", "controller to title")
	await button(JOY_BUTTON_A)
	await button(JOY_BUTTON_A)
	expect(app.active == v and v.b.s.turn == 0, "controller to new match")
	app.open_workshop()
	await process_frame
	var st = app.studio
	st.create("maps", false)
	await process_frame
	expect(st.doc.map.w == 13, "empty editor map")
	st.doc.current.terrain = "wood"
	st._brush(0, true)
	expect(st.doc.map.tiles[0] == "wood", "map painting")
	st.travel(false)
	await process_frame
	expect(st.doc.map.tiles[0] == "grass", "map editor undo")
	st.travel(true)
	await process_frame
	expect(st.doc.map.tiles[0] == "wood", "map editor redo")
	for tab in st.SECTIONS:
		st.change_tab(tab)
		await process_frame
		expect(st.inspect.form.get_child_count() > 1, "inspector " + tab)
	st.change_tab("matchups")
	st.preview()
	await process_frame
	expect(app.active == app.projection, "matchup tab previews a single exchange")
	await key(KEY_ESCAPE)
	expect(app.active == st, "leave the exchange without dropping map changes")
	st.change_tab("maps")
	st.preview()
	await process_frame
	expect(app.active == v and app.demo and v.b.map.w == 13, "playtest isolated map")
	await key(KEY_P)
	await key(KEY_UP)
	await key(KEY_ENTER)
	expect(app.active == st and st.doc.map.tiles[0] == "wood", "return to workshop with changes")
	expect(
		st.save_pack() and not st.dirty and app.custom.maps.size() == app.stock.maps.size() + 1,
		"save workshop changes in QA memory"
	)
	st.exit_studio()
	expect(
		app.active == f and f.custom and f.page == "setup" and f.arena == app.stock.maps.size(),
		"start setup on new map"
	)
	await button(JOY_BUTTON_A)
	expect(app.active == v and v.b.map.tiles[0] == "wood" and not app.demo, "launch custom match")
	print("INPUT checks=", count, " failures=", failed)
	quit(1 if failed else 0)
