extends SceneTree
## Play every slot on real Godot streams with the dummy driver. Check routing,
## previews, endings and rush changes without touching the player's preferences.
const E = preload("res://core/edition.gd")
const S = preload("res://presentation/sound.gd")
var app
var audio
var checks = 0
var failures = 0


func _init():
	call_deferred("run")


func check(ok, task):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", task)


func tap(key, pad = false):
	for down in [true, false]:
		var event = InputEventJoypadButton.new() if pad else InputEventKey.new()
		if pad:
			event.button_index = key
		else:
			event.keycode = key
		event.pressed = down
		root.push_input(event, true)
		await process_frame
	await process_frame


func run():
	if not E.enabled or not "--qa" in OS.get_cmdline_user_args():
		quit(1)
		return
	app = preload("res://main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	audio = app.sound
	check(not audio.enabled, "silent by default")
	check(audio.songs.size() == 47 and audio.clips.size() == 67, "complete pack")
	audio.enabled = true
	audio.music = true
	check(audio.playing() == E.tune(1), "intro")
	var loops = 0
	var m = app.mixer
	app.show_mixer()
	for i in 47:
		var key = E.tune(i + 1)
		var clip = audio.songs[key]
		check(
			(
				clip != null
				and clip is AudioStreamOggVorbis
				and clip.get_length() > 1
				and clip.loop == E.data.music[key][3]
			),
			"music " + key
		)
		loops += int(clip.loop)
		m.listen(i)
		await process_frame
		check(
			(
				m.tracks[m.song] == key
				and audio.playing() == key
				and audio.decks[audio.selected].playing
			),
			"audition " + key
		)
	check(loops == 40, "loop flags")
	m.listen(0)
	await tap(KEY_Q)
	check(m.song == 6 and audio.playing() == E.tune(7), "next page")
	await tap(JOY_BUTTON_LEFT_SHOULDER, true)
	check(m.song == 12, "left shoulder pages")
	await tap(JOY_BUTTON_RIGHT_SHOULDER, true)
	check(m.row == 47, "right shoulder jumps to music level")
	await tap(JOY_BUTTON_DPAD_LEFT, true)
	check(audio.music_level == S.MUSIC_DEFAULT - 5, "level")
	await tap(JOY_BUTTON_DPAD_DOWN, true)
	await tap(JOY_BUTTON_DPAD_DOWN, true)
	check(m.row == 49, "effects section")
	for i in m.effects.size():
		var cue = m.effects[i]
		var sound = audio.clips[cue]
		check(sound and sound.get_length() > .01 and sound.get_length() < 8, "clip " + cue)
		audio._process(.08)
		var serial = audio.serial
		m.sample_effect(i - m.effect)
		var player = audio.voices[serial % audio.voices.size()]
		check(
			audio.serial == serial + 1 and player.playing and player.stream == sound,
			"sound graph " + cue
		)
		await process_frame
	m.listen(46)
	await tap(KEY_R)
	await tap(KEY_ESCAPE)
	check(app.active == app.front and audio.playing() == E.tune(47), "pinned")
	audio.lock_song = ""
	app.show_roster(1)
	var r = app.roster
	for i in 19:
		r.pick(i)
		var key = r.selected()
		var hero = app.stock.commanders[key]
		var score = E.tune(hero.track)
		check(audio.playing() == score, "theme " + key)
		r.rehearse(false)
		var power = E.tune(36 if key == "xi" else 35 if hero.nation == 5 else 18)
		check(audio.playing() == power, "ability theme " + key)
		r.act("back")
		check(audio.playing() == score, "return to theme " + key)
		await process_frame
	r.pick(0)
	app.show_mixer()
	m.listen(2)
	m.assign()
	m.finish()
	check(audio.playing() == E.tune(3), "player assignment")
	audio.themes.clear()
	app.start_match(app.stock, "caldera", ["xi", "fin"], 1, 1, true)
	var p = app.play
	check(audio.playing() == E.tune(37), "field theme")
	check(p._commit({"kind": "cast"}) and audio.playing() == E.tune(36), "single ultimate")
	p.act("accept")
	check(audio.playing() == E.tune(37), "abort animation")
	p._commit({"kind": "end"})
	check(audio.playing() == E.tune(25), "second turn")
	audio.set_scene(E.tune(1))
	await finish_stream()
	check(audio.playing() == "harbor", "intro flows into menu")
	audio.set_scene(E.tune(43))
	await finish_stream()
	check(audio.playing() == E.tune(41), "short loss cue ends on score")
	app.show_mixer()
	m.listen(0)
	await finish_stream()
	check(not audio.playing(), "one-shot audition stops")
	m.listen(0)
	check(audio.playing() == E.tune(1) and audio.elapsed() < 1, "re-audition one-shot")
	m.finish()
	audio.music_level = 0
	check(audio.selected == -1 and not audio.playing(), "mute")
	app.sound.shutdown()
	app.set_process(false)
	var until = Time.get_ticks_msec() + 225
	while Time.get_ticks_msec() < until:
		await process_frame
	print(
		(
			"VANGUARD AUDIO songs=47 loops=%d cues=64 variants=3 checks=%d failures=%d"
			% [loops, checks, failures]
		)
	)
	quit(1 if failures else 0)


func finish_stream():
	var key = audio.playing()
	var p = audio.decks[audio.selected]
	p.seek(p.stream.get_length() - .08)
	var until = Time.get_ticks_msec() + 1300
	while audio.playing() == key and Time.get_ticks_msec() < until:
		await process_frame
