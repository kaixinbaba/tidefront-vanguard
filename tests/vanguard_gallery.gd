extends SceneTree
## GPU proof sheets for the external media edition. No saves or personal settings.
var app
var folder


func _init():
	call_deferred("run")


func run():
	var args = OS.get_cmdline_user_args()
	if args.size() < 2 or args[0] != "--qa" or not args[1].is_absolute_path():
		quit(1)
		return
	# The gallery drives its own selections, even when another application has focus.
	DisplayServer.window_set_input_event_callback(Callable())
	folder = args[1]
	DirAccess.make_dir_recursive_absolute(folder)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if not app.stock.get("edition") == "vanguard":
		quit(1)
		return
	await snap("title")
	app.dispatch("accept")
	await snap("setup")
	app.show_roster()
	var r = app.roster
	r.pick(4)
	await snap("army")
	r.inspect_team(4)
	await snap("green")
	r.inspect_team(1)
	r.toggle_prices()
	await snap("prices")
	r.toggle_prices()
	r.switch(1)
	r.pick(0)
	await snap("crew")
	r.toggle_art()
	await snap("full")
	r.toggle_art()
	r.pick(18)
	await snap("last")
	r.pick(9)
	r.rehearse(true)
	r.show_time = 1.25
	await snap("power")
	r.act("back")
	r.pick(18)
	r.rehearse(false)
	r.show_time = 1.25
	await snap("meteor")
	r.act("back")
	r.switch(0)
	for key in ["bastion", "swift", "whale"]:
		r.pick(r.ids[0].find(key))
		if not r.preview():
			printerr("FAIL preview ", key)
			quit(1)
			return
		var p = app.projection
		p.playing = false
		p.elapsed = p.timing.steps[0].release + .08
		await snap(key)
		p.elapsed = p.timing.steps[0].hit + .15
		await snap(key + "-hit")
		app.display(r)
	app.display(app.front)
	app.front.go_back()
	app.show_campaigns()
	await snap("tour")
	app.display(app.front)
	app.show_mixer()
	await snap("sound")
	app.mixer.listen(6)
	await snap("themes")
	if app.mixer.tracks.size() > 46:
		app.mixer.listen(46)
		app.mixer.sample_effect(63)
		await snap("sound-final")
	app.mixer.finish()
	for key in ["strait", "fleet", "caldera"]:
		app.start_match(
			app.stock, key, ["lan", "bai"] if key == "strait" else ["fin", "xi"], 1, 1, true
		)
		app.play.banner = 0
		await snap(key)
	app.start_match(app.stock, "caldera", ["xi", "bai"], 1, 1, true)
	var play = app.play
	play.banner = 0
	if not play._commit({"kind": "cast"}):
		printerr("FAIL meteor")
		quit(1)
		return
	play.remaining = .82
	await snap("impact")
	play.act("accept")
	play._commit({"kind": "end"})
	play._commit({"kind": "super"})
	play.act("accept")
	play.banner = 0
	await snap("snow")
	app.start_match(app.stock, "dawn", ["ye", "bo"], 1, 1, true)
	await snap("radio")
	var practice = app.stock.duplicate(true)
	practice.maps.caldera.units[6].pos = 79
	app.start_match(practice, "caldera", ["lan", "bai"], 1, 1, true)
	for j in 4:
		play._commit({"kind": "end"})
	play.banner = 0
	await snap("hazard")
	for j in 2:
		play._commit({"kind": "end"})
	if not play.fx.has("pulses"):
		printerr("FAIL special terrain")
		quit(1)
		return
	play.remaining = .47
	await snap("volcano")
	app.display(app.front)
	app.open_workshop()
	await snap("studio")
	for section in ["units", "commanders", "terrain", "matchups", "skills"]:
		app.studio.change_tab(section)
		await snap("studio-" + section)
	app.studio.doc.select("maps", "dawn")
	app.studio.change_tab("events")
	await snap("studio-events")
	print("EDITION GALLERY OK")
	app.request_quit()


func snap(label):
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var image = root.get_texture().get_image()
	if image.save_png(folder.path_join(label + ".png")) != OK:
		printerr("FAIL capture ", label)
		quit(1)
	print("FRAME ", label)
