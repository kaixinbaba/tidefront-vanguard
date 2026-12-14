extends SceneTree
## Three separate engine processes in one fresh, isolated HOME. Exercise the real save paths.
const Catalog = preload("res://core/catalog.gd")
const Record = preload("res://core/recording.gd")
var app
var checks = 0
var failures = 0


func _init():
	call_deferred("run")


func check(ok, label):
	checks += 1
	if not ok:
		printerr("FAIL ", label)
		failures += 1
	return ok


func pad(button):
	for down in [true, false]:
		var ev = InputEventJoypadButton.new()
		ev.pressed = down
		ev.button_index = button
		Input.parse_input_event(ev)
		await process_frame
	await process_frame


func run():
	var args = OS.get_cmdline_user_args()
	var home = OS.get_environment("HOME").simplify_path()
	if (
		args.size() != 1
		or not args[0] in ["write", "restart", "--resume", "protect"]
		or not home.is_absolute_path()
		or not home.get_file().begins_with("tidefront-profile.")
		or not OS.get_user_data_dir().simplify_path().begins_with(home + "/")
	):
		printerr("FAIL profile test requires tools/test.sh and its isolated HOME")
		quit(1)
		return
	if args[0] == "write":
		if FileAccess.file_exists(Record.CUSTOM) or FileAccess.file_exists(Record.SAVE):
			quit(1)
			return
		check(Catalog.save_json("user://settings.json", {"audio": 0}) == "", "preferences")
	app = preload("res://main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	check(not app.qa and app.audio == 0 and not app.sound.enabled, "normal startup reads preferences")
	if args[0] == "write":
		check(app.sound.music_level == 68 and app.sound.fx_level == 80, "old settings still load")
		app.sound.music_level = 53
		app.sound.fx_level = 25
		_local_audio()
		app.sound.lock_song = "skyline"
		app.sound.themes = {"lan": "ember"}
		var old_stream = app.sound.songs.horizon
		var error = app.sound.import_song("horizon", "res://assets/audio/harbor.ogg")
		check(
			error == "" and app.sound.songs.horizon != old_stream and app.sound.songs.horizon.loop,
			"local title imported"
		)
		check(
			(
				app.sound.import_song("horizon", "res://project.godot") != ""
				and app.sound.overrides.has("horizon")
			),
			"invalid format keeps audio"
		)
		check(app.sound.import_song("../settings", "res://assets/audio/harbor.ogg") != "", "only named slots")
		app.save_settings()
		check(
			not FileAccess.get_file_as_string("user://settings.json").contains("res://"),
			"no source path in preferences"
		)
	else:
		check(
			app.sound.music_level == 53 and app.sound.fx_level == 25 and app.sound.lock_song == "skyline",
			"volumes and fixed track survive restart"
		)
		check(
			(
				app.sound.overrides.has("horizon")
				and app.sound.song_title("horizon") == "harbor"
				and app.sound.themes.get("lan") == "ember"
			),
			"local audio survives restart"
		)
		check(
			is_equal_approx(app.sound.songs.horizon.get_length(), app.sound.songs.harbor.get_length()),
			"imported stream recalled"
		)
		app.sound.restore_song("horizon")
		check(
			(
				not app.sound.overrides
				and (
					app.sound.song_title("horizon")
					== ("斯帕克扳手颂歌" if app.stock.get("edition") == "vanguard" else "向阳航线")
				)
			),
			"restore original"
		)
	match args[0]:
		"write":
			await edit_and_close()
		"restart":
			await restart_and_play()
		"protect":
			await protect_stored_game()
		"--resume":
			if check(app.active == app.play, "resume enters battle"):
				var b = app.play.b
				check(
					b.s.arena == "strait" and b.pack.maps.size() == app.stock.maps.size() + 1,
					"resume uses saved content"
				)
				check(
					b.base_damage("scout", "ranger") == 37.25 and b.rules.hp_steps,
					"resume retains combat settings"
				)
				check(b.unit(1).pos == 35 and b.unit(1).progress == 10, "restored partial capture")
	print("PROFILE ", args[0], " checks=", checks, " failures=", failures)
	quit(1 if failures else 0)


func edit_and_close():
	for i in range(4 if app.stock.get("edition") == "vanguard" else 2):
		await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	var studio = app.studio
	if not check(studio and app.active == studio, "pad opens workshop"):
		return
	for key in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_A, JOY_BUTTON_START, JOY_BUTTON_A]:
		await pad(key)
	var saved = Record.custom()
	if not check(saved.has("maps") and saved.maps.has("island_1"), "toolbar save writes a new map"):
		return
	check(saved.maps.island_1.tiles[58] == "relay", "initial version stored")
	for key in [JOY_BUTTON_X, JOY_BUTTON_A, JOY_BUTTON_B]:
		await pad(key)
	check(studio.doc.dirty() and studio.doc.map.tiles[58] == "grass", "unsaved change")
	studio.doc.set_matchup("scout", "ranger", 37.25)
	studio.doc.set_field(studio.doc.data.units.scout, "phase_ms", 1250)
	studio.doc.set_field(studio.doc.data.rules, "hp_steps", true)
	studio.refresh()
	app.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	await process_frame
	if not check(app.quit_dialog.visible, "window close asks to save"):
		return
	app.quit_dialog.confirmed.emit()
	check(not studio.doc.dirty(), "save and quit committed the edit")


func restart_and_play():
	if not check(app.front.custom and app.custom.maps.has("island_1"), "reopen workshop pack"):
		return
	check(app.custom.maps.island_1.tiles[58] == "grass", "close-time save on disk")
	check(
		app.custom.units.scout.matchups.ranger == 37.25 and app.custom.units.scout.phase_ms == 1250,
		"custom matchup and animation persisted"
	)
	check(app.custom.rules.hp_steps, "combat switch persisted")
	var backup = Catalog.load_json(Record.CUSTOM + ".bak")
	check(backup.has("maps") and backup.maps.island_1.tiles[58] == "relay", "previous revision on disk")
	check(not app.has_save, "editing created no match")
	for key in [
		JOY_BUTTON_A,
		JOY_BUTTON_A,
		JOY_BUTTON_A,
		JOY_BUTTON_DPAD_UP,
		JOY_BUTTON_DPAD_RIGHT,
		JOY_BUTTON_DPAD_RIGHT,
		JOY_BUTTON_A,
		JOY_BUTTON_A
	]:
		await pad(key)
	if check(app.has_save and app.active == app.play, "pad starts match and writes a journal"):
		var restored = Record.read()
		check(restored and restored.unit(1).progress == 10, "pad action is on disk")


func _fingerprints():
	var result = {}
	for root_path in [Record.SAVE, Record.SAVE + ".content.json", Record.CUSTOM, "user://settings.json"]:
		for path in [root_path, root_path + ".bak"]:
			if FileAccess.file_exists(path):
				result[path] = FileAccess.get_sha256(path)
	return result


func protect_stored_game():
	var before = _fingerprints()
	if not check(
		app.has_save and before.has(Record.SAVE) and before.has(Record.CUSTOM),
		"real profile has game and custom data"
	):
		return
	app.show_roster()
	app.dispatch("pause")
	var roster = app.roster
	if not check(roster.rates and roster.rates.exact == 19, "live profile reaches pricing"):
		return
	roster.price_select("whale")
	app.dispatch("accept")
	if not check(
		app.active == app.play and app.demo and app.play.price_trial, "trial opens before real checkpoint"
	):
		return
	app.dispatch("accept")
	check(
		app.play.b.last.kind == "build" and app.play.b.at(app.play.b.last.dest).get("type", "") == "whale",
		"buys ship without QA bypass"
	)
	for cmd in ["accept", "back", "up", "up", "accept", "accept"]:
		app.dispatch(cmd)
	check(
		(
			app.active == app.play
			and app.demo
			and app.play.price_trial
			and app.play.state == "shop"
			and app.play.options[app.play.index] == "whale"
			and before == _fingerprints()
		),
		"restart keeps a non-saving trial with the same product"
	)
	app.dispatch("accept")
	app.dispatch("pause")
	check(
		app.active == roster and roster.rates and before == _fingerprints(),
		"repeated purchase keeps profile, backup and custom content"
	)
	app.dispatch("back")
	app.show_roster(1)
	app.roster.pick(17)
	app.dispatch("fast")
	check(app.roster.showcase and app.roster.showcase.last.kind == "super", "rehearse in non-QA profile")
	app.dispatch("back")
	app.dispatch("help")
	check(app.active == app.play and app.roster_demo and app.demo, "roster play session")
	app.dispatch("skill")
	app.dispatch("right")
	app.dispatch("accept")
	check(app.play.b.last.kind == "super", "power cast from gallery")
	app.leave_match()
	check(app.active == app.roster and before == _fingerprints(), "gallery retains saves and custom hashes")
	app.dispatch("back")
	app.open_workshop()
	var desk = app.studio
	desk.doc.select("maps", "strait")
	desk.trial.load_case(desk.doc, 0)
	desk.change_tab("matchups")
	desk.doc.set_matchup("bastion", "ranger", 80)
	desk.preview_exchange()
	if not check(
		app.active == app.projection and app.projection.amount == 80, "preview using dirty document"
	):
		return
	app.dispatch("end")
	app.dispatch("skill")
	app.dispatch("help")
	if not check(app.active == app.play and app.demo, "temporary match without QA shortcut"):
		return
	var play = app.play
	play.banner = 0
	check(play._commit({"kind": "hold", "id": 1, "dest": 48}), "commit in isolated game")
	play.remaining = 0
	check(play._commit({"kind": "end"}), "finish temporary turn")
	for i in 180:
		await process_frame
		if play.b.s.actions >= 3:
			break
	check(play.b.s.actions >= 3, "computer responds in isolated game")
	app.leave_match()
	await process_frame
	check(app.active == desk and desk.doc.dirty(), "back with uncommitted changes")
	check(before == _fingerprints(), "preview, play and AI leave all save and backup hashes unchanged")
	app.resume_match()
	check(
		app.active == play and app.play.b.unit(1).pos == 35 and app.play.b.unit(1).progress == 10,
		"original game still resumes"
	)


## These files are confined to the isolated HOME verified by run().
func _local_audio():
	var player = app.sound
	var sample = "res://tests/radio_sample.mp3"
	for key in player.SONGS:
		var error = player.import_song(key, sample)
		check(
			error == "" and player.songs[key] is AudioStreamMP3 and player.songs[key].loop,
			"accept MP3 " + key
		)
		check(player.songs[key].get_length() >= 2 and player.songs[key].get_length() < 3, "decoded duration")
		player.restore_song(key)
		check(player.songs[key] is AudioStreamOggVorbis and not player.overrides.has(key), "restore " + key)
	var slot = "user://radio/ember.music"
	var big = "user://too-large.mp3"
	var bytes = FileAccess.open(big, FileAccess.WRITE)
	check(bytes.resize(player.LocalMusic.LIMIT + 1) == OK, "write test limit")
	bytes.close()
	var digest = FileAccess.get_sha256(slot)
	check(
		player.import_song("ember", big) != "" and FileAccess.get_sha256(slot) == digest,
		"reject oversize before replacing"
	)
	check(player.import_song("ember", sample) == "", "known good copy")
	var saved = player.preferences()
	var bad = FileAccess.open(slot, FileAccess.WRITE)
	bad.store_string("X".repeat(256))
	bad.close()
	player.apply_preferences(saved)
	check(
		(
			player.unavailable.has("ember")
			and not player.overrides.has("ember")
			and player.songs.ember is AudioStreamOggVorbis
		),
		"bad copy falls back"
	)
	check(player.preferences().local_music == saved.local_music, "fallback retains the known metadata")
	var restored = FileAccess.open(slot, FileAccess.WRITE)
	restored.store_buffer(FileAccess.get_file_as_bytes(sample))
	restored.close()
	player.apply_preferences(player.preferences())
	check(player.songs.ember is AudioStreamMP3 and not player.unavailable, "recover after replacement")
	player.restore_song("ember")
	check(player.preferences().local_music.is_empty(), "reset discards the association")
	saved.local_music.ember.name = "../not-a-song"
	player.apply_preferences(saved)
	check(player.preferences().local_music.is_empty(), "path-like label ignored")
