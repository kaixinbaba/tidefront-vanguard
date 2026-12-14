extends Control
const Routes = preload("res://core/campaign.gd")
const Catalog = preload("res://core/catalog.gd")
const Record = preload("res://core/recording.gd")
const Battle = preload("res://core/battle.gd")
const Front = preload("res://presentation/front.gd")
const Guide = preload("res://presentation/guide.gd")
const Controls = preload("res://presentation/controls.gd")
const Sound = preload("res://presentation/sound.gd")
const Play = preload("res://presentation/play.gd")
const Workshop = preload("res://workshop/studio.gd")
var stock = {}
var custom = {}
var active
var previous
var front
var campaigns
var play
var guide
var notices
var roster
var roster_demo = false
var projection
var studio
var controls = Controls.new()
var sound = Sound.new()
var has_save = false
var demo = false
var rehearsal = false
var qa = false
var quit_dialog = ConfirmationDialog.new()
var audio = 2
var mixer
var mixer_origin
var inventory
var exchanges = true
var elapsed = 0.0
var notice: Label
var notice_left = 0.0
var toast_style = StyleBoxFlat.new()


func _ready():
	qa = "--qa" in OS.get_cmdline_user_args()
	stock = Catalog.stock()
	var error = Catalog.validate(stock)
	if error:
		push_error(error)
		return
	const CJK = "res://assets/fonts/NotoSansSC.ttf"
	if ResourceLoader.exists(CJK):
		theme = Theme.new()
		theme.default_font = load(CJK)
	if not OS.has_feature("web") and not OS.has_feature("mobile"):
		get_window().min_size = Vector2i(896, 560)
	get_tree().auto_accept_quit = false
	quit_dialog.title = "退出" + ProjectSettings.get_setting("application/config/name", "群岛战棋")
	quit_dialog.dialog_text = "工坊中有未保存的修改。保存后再退出？"
	quit_dialog.ok_button_text = "保存并退出"
	quit_dialog.cancel_button_text = "取消"
	quit_dialog.add_button("放弃修改并退出", true, "discard")
	quit_dialog.confirmed.connect(_save_and_quit)
	quit_dialog.custom_action.connect(
		func(action):
			if action == "discard":
				_finish_quit()
	)
	add_child(quit_dialog)
	add_child(sound)
	if not qa:
		custom = Record.custom()
		has_save = FileAccess.file_exists(Record.SAVE) or FileAccess.file_exists(Record.SAVE + ".bak")
		var prefs = Catalog.load_json("user://settings.json")
		if Catalog.number(prefs.get("audio"), 0, 2):
			audio = int(prefs.audio)
		exchanges = prefs.get("exchanges", true) == true
		sound.apply_preferences(prefs)
	sound.enabled = (audio != 0 and not qa)
	sound.music = audio == 2
	front = Front.new()
	campaigns = preload("res://presentation/campaign_room.gd").new()
	play = Play.new()
	guide = Guide.new()
	notices = preload("res://presentation/notices.gd").new()
	roster = preload("res://presentation/roster.gd").new()
	projection = preload("res://presentation/projection.gd").new()
	mixer = preload("res://presentation/music_room.gd").new()
	inventory = preload("res://presentation/inventory.gd").new()
	for page in [front, play, guide, projection, roster, mixer, inventory, campaigns, notices]:
		add_child(page)
		page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		page.hide()
		page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notice = Label.new()
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notice.add_theme_font_override("font", front.bold)
	notice.add_theme_font_size_override("font_size", 19)
	notice.add_theme_color_override("font_color", Color("fff2b8"))
	toast_style.bg_color = Color("0b2136f5")
	toast_style.set_corner_radius_all(8)
	toast_style.border_color = Color("f8c766")
	toast_style.set_border_width_all(2)
	notice.add_theme_stylebox_override("normal", toast_style)
	notice.position = Vector2(325, 670)
	notice.size = Vector2(630, 51)
	notice.z_index = 20
	add_child(notice)
	notice.hide()
	display(front)
	if Sound.Edition.enabled:
		sound.set_scene(Sound.Edition.tune(1))
		sound.play("fx01")
	if has_save and "--resume" in OS.get_cmdline_user_args():
		resume_match()
	elif "--campaign" in OS.get_cmdline_user_args():
		show_campaigns()
	elif "--roster" in OS.get_cmdline_user_args():
		show_roster()
	elif "--duel" in OS.get_cmdline_user_args() or (OS.has_feature("workshop_preview") and not qa):
		open_workshop()
		if studio.doc.data.units.has("bastion"):
			studio.doc.select("units", "bastion")
		studio.change_tab("matchups")
		if OS.has_feature("workshop_preview") and not qa and not custom:
			studio.preview_exchange()
	if sound.unavailable or sound.missing_effects:
		toast("本地音频不可用，已回退至内置配乐 %d 首、音效 %d 个" % [sound.unavailable.size(), sound.missing_effects.size()])
	if not qa and custom.is_empty() and FileAccess.file_exists(Record.CUSTOM):
		toast("本地内容包校验失败，已使用内置群岛")
	if "--check-window" in OS.get_cmdline_user_args():
		_check_window()


## The packaging check exercises the same close notification as the window button.
## Engine-level --quit-after alone skips normal shutdown of audio playback.
func _check_window():
	for frame in 16:
		await get_tree().process_frame
	var scene = "resume" if active == play else "campaign" if active == campaigns else "start"
	print("WINDOW CHECK ", scene, " music=", sound.playing())
	notification(NOTIFICATION_WM_CLOSE_REQUEST)


func display(page):
	if active:
		active.hide()
	active = page
	if notice:
		notice.position.y = 743 if page in [play, mixer, campaigns] else 670
	if Sound.Edition.enabled and page == campaigns:
		sound.set_scene(Sound.Edition.tune(4))
	elif Sound.Edition.enabled and page == front and front.page == "setup":
		sound.set_scene(Sound.Edition.tune(2))
	elif Sound.Edition.enabled and page == roster:
		roster.score()
	elif page == front or page == roster or page == campaigns:
		sound.set_scene("harbor")
	elif page == studio:
		sound.set_scene("lagoon")
	elif page == projection:
		sound.set_scene(
			(
				sound.officer_theme(
					projection.b.s.leaders[projection.fx.side], projection.b.leader(projection.fx.side)
				)
				if Sound.Edition.enabled
				else "skyline"
			)
		)
	elif page == play:
		sound.set_scene(sound.turn_theme(play.b))
	active.show()
	controls.held.clear()
	if page != studio:
		active.pad = controls.pad
		active.hot = ""
		active.hitboxes.clear()
	else:
		studio.pad = controls.pad
		studio.nav.restore.call_deferred()
	active.queue_redraw()


func show_inventory():
	if active == studio:
		if not studio.validate_pack():
			return
		studio.nav.release()
		var group = studio.section if studio.section in inventory.Manifest.GROUPS else "units"
		inventory.open(studio.doc, true, group, studio.doc.current[group])
	elif active == roster and not roster.showcase:
		inventory.open(roster.doc, false, "units" if not roster.tab else "commanders", roster.selected())
	else:
		return
	display(inventory)


func show_mixer():
	if active == mixer:
		mixer.finish()
		return
	if active == studio:
		return
	mixer_origin = active
	projection.dragging = false
	clear_notice()
	mixer.open()
	display(mixer)


func audio_name():
	return ["静音", "音效", "音乐 + 音效"][audio]


func cycle_audio():
	set_audio((audio + 1) % 3)
	if active != mixer:
		toast("声音 · " + audio_name())


func set_audio(mode):
	audio = mode
	sound.music = audio == 2
	sound.enabled = audio != 0 and not qa
	save_settings()


func toggle_exchange():
	exchanges = not exchanges
	save_settings()


func save_settings():
	if not qa:
		var prefs = sound.preferences()
		prefs.merge({"audio": audio, "exchanges": exchanges})
		var error = Catalog.save_json("user://settings.json", prefs)
		if error:
			toast("声音与演出设置未保存 · " + error)


func clear_notice():
	notice_left = 0
	notice.hide()


func toast(message):
	notice_left = 2.4
	notice.text = message
	notice.show()


func show_roster(tab = 0, side = 0):
	roster.open(tab, side)
	display(roster)


func show_notices():
	if not notices.available():
		return
	display(notices)
	notices.open(0)


func show_guide():
	previous = active
	guide.pack = play.b.pack if active == play else front.pack
	display(guide)


func hide_guide():
	display(previous)


func show_campaigns(id = "", local = false):
	campaigns.open(id, local)
	display(campaigns)


func edit_campaigns(id = ""):
	open_workshop()
	studio.open_campaign(id)


func begin_chapter(pack, run, mode, difficulty, preview = false):
	var key = run.trail.back()
	var stage = pack.campaigns[run.id].stages[key]
	start_match(pack, key, Routes.leaders(stage, run.picks), mode, difficulty, preview, run)


func resume_campaign(slot: int):
	var b = Record.read(Routes.path(slot), slot)
	if not b:
		toast(Record.load_message)
		return
	if Record.load_message:
		toast(Record.load_message)
	demo = false
	roster_demo = false
	play.load_match(b)
	display(play)


func start_match(pack, arena, leaders, mode, difficulty, preview = false, run = {}):
	var b = Battle.new()
	b.begin(pack, arena, leaders, mode, difficulty, run)
	demo = preview
	play.load_match(b)
	display(play)
	checkpoint()


func resume_match():
	if not has_save:
		toast("还没有存档，请从「出击准备」开始")
		return
	var b = Record.read()
	if not b:
		toast(Record.load_message)
		return
	if Record.load_message:
		toast(Record.load_message)
	demo = false
	play.load_match(b)
	display(play)


func checkpoint():
	if qa or demo or not play.b:
		return
	var run = play.b.course
	var error = Record.write(play.b, Routes.path(run.slot) if run else Record.SAVE)
	if error:
		toast("自动保存失败 · " + error)
	elif not run:
		has_save = true


func leave_match():
	if demo and rehearsal:
		demo = false
		rehearsal = false
		clear_notice()
		display(campaigns)
		return
	if demo and roster_demo:
		if play.price_trial:
			clear_notice()
		demo = false
		roster_demo = false
		display(roster)
		return
	if demo and studio:
		demo = false
		display(studio)
		return
	if play.b and play.b.course:
		var run = play.b.course
		campaigns.slot = run.slot
		campaigns.picks = run.picks.duplicate()
		campaigns.mode = play.b.s.mode
		campaigns.difficulty = play.b.s.difficulty
		var local = run.get("local", (custom and play.b.pack == custom) or run.id not in stock.get("campaigns", {}))
		show_campaigns(run.id, local)
		return
	front.page = "home"
	front.selection = 1 if has_save else 0
	display(front)


func open_workshop():
	if not studio:
		studio = Workshop.new()
		add_child(studio)
		studio.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		studio.open((custom if custom else stock).duplicate(true))
	display(studio)


func show_exchange(result, gallery = false):
	projection.gallery = gallery
	projection.prepare(result)
	display(projection)


func close_workshop(use_key = ""):
	display(front)
	if use_key:
		front.setup_for(use_key)
	else:
		front.page = "home"


func _input(event):
	if (
		not active
		or active == studio
		or quit_dialog.visible
		or inventory.files.visible
		or mixer.files.visible
	):
		return
	if (
		event is InputEventKey
		and event.pressed
		and not event.echo
		and event.ctrl_pressed
		and event.meta_pressed
		and event.keycode == KEY_F
	):
		toggle_screen()
		get_viewport().set_input_as_handled()
		return
	if (
		active == front
		and front.page == "home"
		and not front.warning
		and event is InputEventKey
		and event.pressed
		and not event.echo
		and not event.ctrl_pressed
		and not event.meta_pressed
		and not event.alt_pressed
		and event.keycode == KEY_L
		and notices.available()
	):
		show_notices()
		get_viewport().set_input_as_handled()
		return
	if active == notices and event is InputEventMouse:
		if notices.on_text(make_input_local(event).position):
			return
	if event is InputEventMouseMotion:
		active.pointer = make_input_local(event).position
		active.hover(active.pointer)
		if active == play:
			play.point(active.pointer)
		elif active == mixer and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			mixer.drag()
		elif active == projection and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			projection.drag_timeline()
		return
	if event is InputEventMouseButton and not event.pressed:
		projection.dragging = false
		mixer.dragging = -1
	if event is InputEventMouseButton and event.pressed:
		controls.pad = false
		active.pad = false
		var pos = make_input_local(event).position
		active.pointer = pos
		if event.button_index == MOUSE_BUTTON_LEFT:
			var serial = sound.serial
			var source = active
			var old_hot = active.hot
			if active.click(pos):
				if source != mixer and serial == sound.serial:
					sound.play("cancel" if old_hot in ["cancel", "back"] else "ok")
			elif active == play:
				play.pick(pos)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			dispatch("back")
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			dispatch("up")
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dispatch("down")
		get_viewport().set_input_as_handled()
		return
	var action = controls.read(event)
	if action:
		dispatch(action)
		get_viewport().set_input_as_handled()


func dispatch(cmd):
	if not active or active == studio:
		return
	active.pad = controls.pad
	active.hot = ""
	match cmd:
		"sound":
			cycle_audio()
		"screen":
			toggle_screen()
		"mixer":
			show_mixer()
		"audit":
			if active == inventory:
				inventory.close()
			else:
				show_inventory()
		_:
			var serial = sound.serial
			var source = active
			active.act(cmd)
			if source != mixer and serial == sound.serial:
				match cmd:
					"accept":
						sound.play("ok")
					"back":
						sound.play("cancel")
					"next", "prev", "pause", "help":
						sound.play("tab")
					_:
						sound.play("move")
	active.queue_redraw()


func request_quit():
	if quit_dialog.visible:
		return
	if mixer and mixer.files.visible:
		mixer.files.hide()
	if inventory and inventory.files.visible:
		inventory.files.hide()
	if studio and (studio.dialog.visible or studio.files.visible):
		studio.dialog.hide()
		studio.files.hide()
	if studio and studio.doc.dirty():
		controls.held.clear()
		quit_dialog.popup_centered(Vector2i(525, 163))
		return
	_finish_quit()


func _finish_quit():
	if sound.draining:
		return
	if active == mixer:
		save_settings()
	sound.shutdown()
	set_process(false)
	set_process_input(false)
	# The audio thread runs on wall time. Movie capture also needs enough
	# rendered frames to drain the recorded mix when PNG encoding is slow.
	var until := Time.get_ticks_msec() + 135
	var frames := 10 if "--check-window" in OS.get_cmdline_user_args() else 0
	while Time.get_ticks_msec() < until or frames > 0:
		await get_tree().process_frame
		frames -= 1
	get_tree().quit()


func _save_and_quit():
	if studio.save_pack():
		_finish_quit()
	else:
		display(studio)
		toast("未能保存，请检查工坊底部提示")


func toggle_screen():
	var full = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN
	)


func mobile_back():
	if not active or quit_dialog.visible:
		return
	if active == studio:
		if studio.files.visible:
			studio.files.hide()
		elif studio.dialog.visible:
			studio.dialog.hide()
		else:
			studio.exit_studio()
	elif mixer.files.visible:
		mixer.files.hide()
	elif inventory.files.visible:
		inventory.files.hide()
	elif active == front and front.page == "home":
		request_quit()
	else:
		dispatch("back")


func _notification(what):
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		mobile_back.call_deferred()
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_inside_tree():
		request_quit.call_deferred()
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if controls:
			controls.held.clear()
		if projection:
			projection.dragging = false
		if mixer:
			mixer.dragging = -1


func _process(delta):
	if quit_dialog.visible:
		return
	if notice_left > 0:
		notice_left -= delta
		if notice_left <= 0:
			notice.hide()
	if not active or active == studio or inventory.files.visible or mixer.files.visible:
		return
	var repeating = controls.repeat(delta)
	if repeating:
		dispatch(repeating)
	if active == studio:
		return
	active.tick += delta
	if active == play:
		play.advance(delta)
	elif active == projection:
		projection.advance(delta)
	elif active == roster:
		roster.advance(delta)
	elapsed += delta
	if elapsed >= 0.033 and active != studio:
		elapsed = 0
		active.queue_redraw()
