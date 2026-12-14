extends SceneTree
## Exercise real profile files across three launches. Refuse to run in a live profile.
const C = preload("res://core/catalog.gd")
const Record = preload("res://core/recording.gd")
const Routes = preload("res://core/campaign.gd")
const Book = preload("res://workshop/campaign_book.gd")
var app
var checks = 0
var failures = 0


func _init():
	call_deferred("run")


func check(ok, message):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", message)
	return ok


func run():
	var args = OS.get_cmdline_user_args()
	var home = OS.get_environment("HOME").simplify_path()
	if (args.size() != 1 or not args[0] in ["create", "continue", "repair"]
		or not home.is_absolute_path() or not home.get_file().begins_with("tidefront-profile.")
		or not OS.get_user_data_dir().simplify_path().begins_with(home + "/")):
		printerr("FAIL requires a disposable campaign profile")
		quit(1)
		return
	if args[0] == "create":
		for path in [Record.SAVE, Record.CUSTOM, Routes.path(0), Routes.path(1), Routes.path(2), "user://settings.json"]:
			if FileAccess.file_exists(path):
				printerr("FAIL test profile is not fresh")
				quit(1)
				return
	app = preload("res://main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.exchanges = false
	match args[0]:
		"create":
			_create()
		"continue":
			_continue()
		"repair":
			_repair()
	app.set_process(false)
	app.sound.shutdown()
	# Dummy audio retires its queued playbacks in wall time, independent of --fixed-fps.
	var until = Time.get_ticks_msec() + 155
	while Time.get_ticks_msec() < until:
		await process_frame
	print("CAMPAIGN PROFILE ", args[0], " checks=", checks, " failures=", failures)
	quit(1 if failures else 0)


func _slot_hashes():
	var stamps = []
	for path in [Record.SAVE, Routes.path(0), Routes.path(1), Routes.path(2)]:
		stamps.append(FileAccess.get_sha256(path))
		stamps.append(FileAccess.get_sha256(path + ".content.json"))
	return stamps


func _create():
	check(not app.custom and not app.has_save and not app.qa, "fresh real application")
	app.start_match(app.stock, "radio", ["lan", "bai"], 0, 1)
	var solo = FileAccess.get_sha256(Record.SAVE)
	app.leave_match()
	app.edit_campaigns()
	var doc = app.studio.doc
	app.studio.routes.starter()
	var stages = Book.current(doc).stages
	var node = stages[doc.map_id]
	var officer = doc.current.commanders
	var unit = doc.current.units
	doc.data.commanders[officer].name = "灯塔守望者"
	doc.data.skills[doc.current.skills].name = "晨光微风"
	doc.data.units[unit].price = 1850
	doc.data.units[unit].name = "灯塔小队"
	# One short stage produces a real terminal journal. Its saved branch leads to a second map.
	node.mission = {"kind": "survive", "days": 1}
	node.blue_pool = [unit]
	if not check(app.studio.save_pack(), "write custom campaign"):
		return
	app.studio.exit_studio()
	var room = app.campaigns
	check(app.active == room and room.tours[room.index].key == doc.campaign_key, "saved campaign opens")
	room.mode = 1
	room._adjust(3, 2)
	room._adjust(4, 3)
	var picks = room.picks.duplicate()
	room._new_game()
	var p = app.play
	check(p.b.course.slot == 0 and p.b.s.messages[0].has("choices"), "slot one choice")
	p._ack(1)
	while p.b.s.messages:
		p._ack()
	check(p._commit({"kind": "end"}) and p._commit({"kind": "end"}), "play one full day")
	check(p.b.s.winner == 0 and p.next_arena() == node.detour, "complete into fork")
	check(Record.slot_summary(0).contains("待转场"), "summary indicates pending travel")
	app.leave_match()
	check(room.picks == picks and room.mode == 1, "restore fallback picks when leaving a campaign")
	for slot in [1, 2]:
		room._adjust(5, 1)
		room._adjust(0, 1)
		room.mode = 0
		room._new_game()
		check(p.b.course.slot == slot and p.b.course.id == "letters", "real slot " + str(slot))
		p._ack(slot - 1)
		app.leave_match()
	check(Record.read(Routes.path(1), 1).s.flags == [Routes.MAIN], "second slot chose main")
	check(Record.read(Routes.path(2), 2).s.flags == [Routes.FORK], "third slot chose alternate")
	check(not Record.read(Routes.path(1), 1).course.local and Record.read(Routes.path(2), 2).course.local, "same ID remembers stock or local")
	check(not Record.read(Routes.path(2), 1), "refuse wrong slot")
	check(FileAccess.get_sha256(Record.SAVE) == solo and Record.read().s.arena == "radio", "solo untouched")
	var before = _slot_hashes()
	room.toggle_map()
	room.practice()
	p._ack()
	app.checkpoint()
	app.leave_match()
	check(app.active == room and room.atlas and _slot_hashes() == before, "practice cannot overwrite saves")
	room.toggle_map()
	room._edit()
	app.studio.preview()
	app.checkpoint()
	app.leave_match()
	check(app.active == app.studio and _slot_hashes() == before, "workshop trial cannot overwrite saves")
	_effects()


func _effects():
	var sound = app.sound
	var sample = "res://tests/radio_sample.mp3"
	var clip = "res://assets/audio/assist.wav"
	for key in sound.EFFECTS:
		var old = sound.clips[key]
		check(not sound.import_effect(key, clip) and sound.clips[key] is AudioStreamWAV, "PCM import " + key)
		check(sound.clips[key].loop_mode == AudioStreamWAV.LOOP_DISABLED, "one shot " + key)
		sound.restore_effect(key)
		check(not key in sound.effect_files and sound.clips[key] == old, "restore " + key)
	check(sound.import_effect("../settings", sample) != "", "invalid slot")
	check(sound.import_effect("cast", "res://assets/audio/horizon.ogg") != "", "music too long")
	check(sound.import_effect("cast", "res://project.godot") != "", "refuse non-audio")
	check(not sound.import_effect("cast", sample) and not sound.clips.cast.loop, "mp3 once")
	check(not sound.import_effect("day", clip), "install PCM")
	var hash = FileAccess.get_sha256("user://radio/day.effect")
	var corrupt = FileAccess.open("user://truncated.wav", FileAccess.WRITE)
	corrupt.store_buffer(FileAccess.get_file_as_bytes(clip).slice(0, 168))
	corrupt.close()
	check(sound.import_effect("day","user://truncated.wav") != "" and hash == FileAccess.get_sha256("user://radio/day.effect"), "truncated input preserves current clip")
	sound.play("day")
	check(sound.voices.any(func(v): return v.playing and v.stream == sound.clips.day), "replacement plays")
	app.save_settings()
	var settings = FileAccess.get_file_as_string("user://settings.json")
	check(not settings.contains("res://") and not settings.contains("user://") and not settings.contains(OS.get_environment("HOME")), "no local paths in metadata")
	check(not FileAccess.get_file_as_string(Record.CUSTOM).contains("local_effects"), "profile-only audio")


func _continue():
	var sound = app.sound
	check(sound.clips.cast is AudioStreamMP3 and not sound.clips.cast.loop and sound.effect_files.size() == 2, "two local effects reopened")
	check(sound.clips.day is AudioStreamWAV and sound.effect_files.day.name == "assist", "PCM label survives")
	var untouched = _slot_hashes()
	app.show_campaigns("tour_1", true)
	var room = app.campaigns
	check(room.row == 7 and room._visited().size() == 1, "continue selected for slot one")
	# Continue a different campaign than the one currently selected in the catalog.
	room._adjust(0,1)
	app.dispatch("threat")
	var p = app.play
	if not check(app.active == p and p.b.s.winner == 0 and p.outcome == 2, "rehydrate pending transfer"):
		return
	var old = p.b
	var goal = p.next_arena()
	check(old.leader(0).name == "灯塔守望者" and old.skill(0).name == "晨光微风", "private skill and captain")
	check(old.pack.units[old.stage.blue_pool[0]].price == 1850, "custom unit price")
	app.dispatch("accept")
	check(p.b.s.arena == goal and p.b.course.step == 2 and p.b.s.mode == 1, "first cross-launch transfer")
	app.leave_match()
	check(room.tours[room.index].key == "tour_1" and room.tours[room.index].local, "return to resumed campaign")
	check(room._visited() == [old.s.arena, goal] and room.chapter == goal, "trail and progress on lobby")
	room.toggle_map()
	check(room.sea.visited == [old.s.arena, goal], "progress reaches chart")
	room.toggle_map()
	var changed = _slot_hashes()
	check(untouched[2] != changed[2] and untouched[0] == changed[0] and untouched.slice(3) == changed.slice(3), "only the selected journal changed")
	room._new_game()
	room.act("accept")
	check(app.active == room and changed == _slot_hashes(), "default response protects current slot")
	var scratch = app.custom.duplicate(true)
	scratch.campaigns.tour_1.name = "更改后的名称"
	check(not C.save_json(Record.CUSTOM, scratch), "update pack outside running journal")
	app.resume_campaign(0)
	check(p.b.pack.campaigns.tour_1.name != scratch.campaigns.tour_1.name, "resume retains immutable revision")
	app.checkpoint()
	check(not C.store_payload(Routes.path(0), '{"unreadable":true}'), "plant invalid journal in disposable profile")
	var damaged = FileAccess.open("user://radio/cast.effect", FileAccess.WRITE)
	damaged.store_string("invalid".repeat(60))
	damaged.close()


func _repair():
	check(app.sound.missing_effects.has("cast") and app.sound.clips.cast is AudioStreamWAV, "damaged FX falls back")
	check(app.sound.effect_files.has("day") and not app.sound.effect_files.has("cast"), "other local effect survives")
	app.sound.restore_effect("cast")
	app.sound.restore_effect("day")
	app.save_settings()
	check(not app.sound.preferences().local_effects, "clear links")
	app.show_campaigns()
	check(app.campaigns.slots[0].contains("备份"), "backup visible in the lobby")
	app.resume_campaign(0)
	check(app.active == app.play and app.play.b.course.step == 2 and Record.load_message.contains("备份"), "recover transfer")
	check(app.play.b.pack.campaigns.tour_1.name != app.custom.campaigns.tour_1.name, "snapshot independent after restart")
	app.checkpoint()
	check(Record.read(Routes.path(0),0).course.step == 2 and not Record.load_message, "next checkpoint repairs journal")
	for i in [1, 2]:
		var b = Record.read(Routes.path(i), i)
		check(b and b.s.flags == [Routes.MAIN if i == 1 else Routes.FORK], "remaining branches preserve decision " + str(i))
	check(Record.read().s.arena == "radio", "solo still loadable")
	app.resume_campaign(2)
	app.leave_match()
	check(app.campaigns.tours[app.campaigns.index].local and not app.campaigns._visited(), "same ID selects user pack and distinguishes older revision")
