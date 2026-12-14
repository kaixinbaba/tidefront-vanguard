extends SceneTree
## Use the game input handlers. Keep test files and player saves separate.
var failures := 0
var checks := 0
var app


func _initialize():
	check_public.call_deferred()


func expect(ok, subject):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", subject)


func key(code):
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		app._input(event)
		await process_frame


func check_public():
	if "--qa" not in OS.get_cmdline_user_args():
		printerr("Use -- --qa to avoid touching a player profile")
		quit(2)
		return
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	expect(app.qa and app.front == app.active, "clean launch")
	expect(app.stock.get("edition") == "vanguard", "release pack")
	expect(app.stock.units.size() == 19 and app.stock.commanders.size() == 19, "roster")
	expect(app.stock.skills.size() == 37 and app.stock.maps.size() == 8, "content")
	expect(app.theme != null and app.theme.default_font.has_char(0x68cb), "bundled CJK")
	expect(not app.sound.unavailable and not app.sound.missing_effects, "audio catalog")
	var packed = "--main-pack" in OS.get_cmdline_args() or "--packed" in OS.get_cmdline_user_args()
	var product = "TidefrontRoster" if packed else "TidefrontVanguardEditor"
	expect(OS.has_feature("roster_preview") == packed, "desktop export flag")
	expect(OS.get_user_data_dir().get_file() == product, "profile separation")
	var book = app.notices
	expect(book.available(), "local credits")
	await key(KEY_L)
	expect(app.active == book and book.page == 0, "credits shortcut")
	for index in book.FILES.size():
		var name = book.FILES[index]
		expect(book.page == index and book.paper.text.length() > 100, name)
		await key(KEY_RIGHT)
	expect(book.page == 0, "cycle credits")
	await key(KEY_LEFT)
	expect(book.page == book.FILES.size() - 1, "cycle backwards")
	app.mobile_back()
	expect(app.front == app.active, "mobile back from credits")
	var axis := InputEventJoypadMotion.new()
	axis.axis = JOY_AXIS_TRIGGER_LEFT
	axis.axis_value = 1.0
	app._input(axis)
	axis.axis_value = 0.0
	app._input(axis)
	expect(app.active == book, "pad credits")
	await key(KEY_ESCAPE)
	await key(KEY_F)
	expect(app.active == app.campaigns, "campaign room")
	app.mobile_back()
	expect(app.front == app.active, "mobile back from campaigns")
	await key(KEY_ENTER)
	expect(app.front.page == "setup", "setup")
	await key(KEY_ENTER)
	expect(app.active == app.play, "start battle")
	if failures == 0:
		print(
			"PUBLIC BUILD OK checks=",
			checks,
			" version=",
			ProjectSettings.get_setting("application/config/version")
		)
	app.sound.shutdown()
	for step in 12:
		await process_frame
	quit(1 if failures else 0)
