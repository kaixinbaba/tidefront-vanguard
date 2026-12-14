extends "res://presentation/ink.gd"
## Opens above the caller. Auditioning changes no pack, history or save slot.
const TINT = [GOLD, BLUE, RED, Color("b795f0"), AQUA, Color("fc925d")]
const LEFT = 780
const SPAN = 368
var driver
var audio
var tracks
var effects
var song = 0
var effect = 0
var row = 0
var dragging = -1
var touched = false
var files = FileDialog.new()
var officer = ""
var officer_name = ""
var file_key = ""
var choosing_effect = false


func _ready():
	driver = get_parent()
	audio = driver.sound
	tracks = audio.SONGS.keys()
	effects = audio.EFFECTS.keys()
	files.access = FileDialog.ACCESS_FILESYSTEM
	files.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	files.filters = PackedStringArray(["*.mp3, *.ogg ; MP3 / Ogg Vorbis"])
	files.file_selected.connect(_file_selected)
	files.visibility_changed.connect(func(): driver.controls.held.clear())
	add_child(files)
	init_face()


func open():
	dragging = -1
	song = maxi(0, tracks.find(audio.target()))
	row = song
	touched = false
	officer = ""
	officer_name = ""
	if driver.mixer_origin == driver.roster and driver.roster.tab == 1:
		officer = driver.roster.selected()
		officer_name = driver.roster.doc.data.commanders[officer].name
	elif driver.mixer_origin == driver.play:
		var b = driver.play.b
		officer = b.s.leaders[b.s.turn]
		officer_name = b.leader(b.s.turn).name


func _effects_selected():
	return row == tracks.size() + 2


func browse():
	choosing_effect = _effects_selected()
	if choosing_effect:
		file_key = effects[effect]
		files.filters = PackedStringArray(["*.wav, *.mp3, *.ogg ; PCM WAV / MP3 / Ogg Vorbis"])
		files.title = "替换「%s」· WAV / MP3 / Ogg · 最长 8 秒 · 上限 2 MiB" % audio.EFFECTS[file_key]
	else:
		file_key = tracks[song]
		files.filters = PackedStringArray(["*.mp3, *.ogg ; MP3 / Ogg Vorbis"])
		files.title = "替换「%s」· MP3 / Ogg Vorbis · 上限 8 MiB" % audio.song_title(file_key)
	files.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_MUSIC)
	files.current_file = ""
	files.popup_centered_ratio(.74)


func _file_selected(path):
	if choosing_effect:
		var fx_error = audio.import_effect(file_key, path)
		if fx_error:
			driver.toast(fx_error)
			return
		driver.save_settings()
		effect = effects.find(file_key)
		sample_effect()
		driver.toast("已替换「%s」，按 %s 可恢复内置音效" % [audio.EFFECTS[file_key], key_text("Z")])
		return
	var error = audio.import_song(file_key, path)
	if error:
		driver.toast(error)
		return
	driver.save_settings()
	listen(tracks.find(file_key))
	driver.toast("已替换本机配乐，按 " + key_text("Z") + " 可恢复内置曲目")


func restore():
	if _effects_selected():
		var cue = effects[effect]
		if cue in audio.effect_files or cue in audio.missing_effects:
			audio.restore_effect(cue)
			driver.save_settings()
			sample_effect()
			driver.toast("已恢复内置音效 · " + audio.EFFECTS[cue])
		return
	var key = tracks[song]
	if not audio.overrides.has(key) and not audio.unavailable.has(key):
		return
	audio.restore_song(key)
	driver.save_settings()
	listen(song)
	driver.toast("已恢复 · " + audio.song_title(key))


func assign():
	if not officer:
		return
	var key = tracks[song]
	if audio.themes.get(officer) == key:
		audio.themes.erase(officer)
		driver.toast(officer_name + " 已改回场景配乐")
	else:
		audio.themes[officer] = key
		driver.toast(
			officer_name + " · " + audio.song_title(key).left(15) + ("，取消固定后生效" if audio.lock_song else "")
		)
	touched = true
	audio.play("switch")


func finish():
	dragging = -1
	audio.preview = ""
	driver.notice.hide()
	if touched:
		driver.save_settings()
	driver.display(driver.mixer_origin)
	audio.play("cancel")


func jump_page(direction):
	var index = row if row < tracks.size() else song
	var page = posmod(int(index / 6) + direction, ceili(tracks.size() / 6.0))
	listen(mini(page * 6 + index % 6, tracks.size() - 1))


func listen(index):
	row = index
	song = index
	if audio.preview == tracks[song] and audio.playing() == tracks[song]:
		audio.decks[audio.selected].seek(0)
	audio.preview = tracks[song]
	if not audio.music or audio.music_level == 0:
		driver.toast("音乐已关闭，可在右侧打开声音并提高音乐音量")


func pin():
	if audio.lock_song == tracks[song]:
		audio.lock_song = ""
		audio.preview = ""
		song = tracks.find(audio.scene_song)
		if row < tracks.size():
			row = song
	else:
		audio.lock_song = tracks[song]
		audio.preview = ""
	touched = true
	audio.play("switch")


func mode():
	driver.cycle_audio()
	audio.play("switch")


func adjust(i, value, sample = true):
	if i == 0:
		audio.music_level = value
	else:
		audio.fx_level = value
		if sample:
			audio.play("ok")
	touched = true


func start_drag(i):
	dragging = i
	row = tracks.size() + i
	drag()
	if i:
		audio.play("ok")


func drag():
	if dragging >= 0:
		adjust(dragging, roundi(100.0 * (pointer.x - LEFT) / SPAN), false)


func sample_effect(delta = 0):
	row = tracks.size() + 2
	effect = posmod(effect + delta, effects.size())
	if driver.audio == 0 or audio.fx_level == 0:
		driver.toast("音效已关闭，请先打开音效并调高音量")
		return
	audio.stop_effects()
	audio.play(effects[effect])


func act(cmd):
	var n = tracks.size()
	var idx = row - n
	match cmd:
		"back", "pause":
			finish()
		"skill":
			pin()
		"help":
			browse()
		"fast":
			restore()
		"end":
			assign()
		"threat":
			mode()
		"up", "down":
			row = posmod(row + (1 if cmd == "down" else -1), n + 3)
			audio.play("move")
		"prev", "next":
			if Edition.enabled and cmd == "prev" and row < n:
				jump_page(1)
			else:
				row = n if row < n else song
			audio.play("tab")
		"left", "right":
			var inc = 1 if cmd == "right" else -1
			if idx < 0:
				listen(posmod(row + inc, n))
			elif idx < 2:
				adjust(idx, (audio.music_level if idx == 0 else audio.fx_level) + 5 * inc)
			else:
				sample_effect(inc)
		"accept":
			if idx < 0:
				listen(row)
			elif idx < 2:
				mode()
			else:
				sample_effect()


func stamp(seconds):
	return "%02d:%02d" % [int(seconds) / 60, int(seconds) % 60]


func _vinyl(cx, cy, spin, color):
	var center = Vector2(cx, cy)
	draw_circle(center + Vector2(2, 5), 86, SHADOW)
	draw_circle(center, 85, Color("071425"))
	for i in range(37, 84, 5):
		draw_arc(center, i, 0, TAU, 70, Color("142c46"), 2)
	for i in 2:
		var angle = spin + i * PI
		for r in range(38, 82, 5):
			draw_arc(center, r, angle, angle + .63, 16, Color("365572"), 1.5)
	draw_circle(center, 36, color)
	draw_circle(center, 30, INK)
	draw_texture_rect(CREST, Rect2(cx - 23, cy - 23, 46, 46), false)
	var arm = center + Vector2(95, -58)
	draw_line(arm, arm + Vector2(-31, 75), INK, 10)
	draw_line(arm, arm + Vector2(-31, 75), CREAM, 5)
	draw_circle(arm, 11, EDGE)
	draw_circle(arm, 6, CREAM)
	draw_line(arm + Vector2(-30, 71), arm + Vector2(-38, 85), color, 11)


func _draw():
	hitboxes.clear()
	background()
	header("音乐室", "")
	if officer:
		var action = "解除绑定" if audio.themes.get(officer) == tracks[song] else "绑定当前曲目"
		button(
			247,
			28,
			284,
			46,
			officer_name + "  ·  " + action + "  " + key_text("E"),
			"assign",
			assign,
			false,
			AQUA,
			17
		)
	else:
		txt(248, 51, "在指挥官图鉴中打开，可指定回合配乐", 16, DIM, 0, 0, 290)
	var fx = _effects_selected()
	var cue = effects[effect]
	var changed = cue in audio.effect_files or cue in audio.missing_effects
	var can_reset = changed if fx else (tracks[song] in audio.overrides or tracks[song] in audio.unavailable)
	button(
		550,
		28,
		134,
		46,
		("替换音效  " if fx else "本机换曲  ") + key_text("H"),
		"import",
		browse,
		fx,
		AQUA if fx else BLUE,
		16
	)
	button(
		695,
		28,
		134,
		46,
		("恢复音效  " if fx else "恢复原曲  ") + key_text("Z"),
		"restore",
		restore,
		false,
		BLUE,
		16,
		can_reset
	)
	button(
		840,
		28,
		235,
		46,
		("固定当前曲目" if audio.lock_song != tracks[song] else "取消固定") + "   " + key_text("R"),
		"pin",
		pin,
		false,
		AQUA,
		17
	)
	button(1094, 28, 148, 46, "返回   " + key_text("Esc"), "back", finish, false, GOLD, 18)
	card(35, 114, 602, 595, PANEL, EDGE)
	var page = int((row if row < tracks.size() else song) / 6)
	txt(57, 153, "前线唱片" if Edition.enabled else "群岛唱片", 23, CREAM, 1)
	if Edition.enabled:
		var info = "收录 %02d 首" % tracks.size()
		if officer and audio.themes.has(officer):
			info = "绑定  " + audio.song_title(audio.themes[officer])
		elif audio.lock_song:
			info = "固定  " + audio.song_title(audio.lock_song)
		txt(176, 153, info, 16, AQUA, 1, 0, 236)
		button(424, 133, 50, 38, "‹", "prevPage", jump_page.bind(-1), false, GOLD, 23)
		txt(521, 153, "%d / %d" % [page + 1, ceili(tracks.size() / 6.0)], 18, CREAM, 2, 1)
		button(569, 133, 49, 38, "›", "nextPage", jump_page.bind(1), false, GOLD, 23)
	elif officer and audio.themes.has(officer):
		txt(205, 153, "已绑定  ·  " + audio.song_title(audio.themes[officer]), 16, AQUA, 1, 0, 322)
	else:
		txt(
			205,
			153,
			"试听后返回，恢复场景配乐" if not audio.lock_song else "已固定  ·  " + audio.song_title(audio.lock_song),
			16,
			DIM,
			0,
			0,
			322
		)
	if not Edition.enabled:
		txt(608, 153, "曲长", 16, DIM, 1, 2)
	line(59, 182, 612, 182)
	for i in range(page * 6, mini((page + 1) * 6, tracks.size())):
		var key = tracks[i]
		var y = 198 + i % 6 * 83
		var focus = row == i
		var id = "song" + str(i)
		var tint = TINT[i % 6]
		var now = song == i
		card(53, y, 566, 71, LIFT if focus or id == hot else BASE, tint if focus else EDGE, false, 6)
		box(56, y + 7, 4, 57, tint)
		if now and audio.playing():
			for j in 5:
				var h = 7 + int(25 * (.5 + .5 * sin(8 * tick + j * 1.9)))
				box(79 + j * 6, y + 50 - h, 4, h, tint)
		else:
			txt(94, y + 36, "%02d" % (i + 1), 24, tint, 2, 1)
		txt(
			123 if Edition.enabled else 132,
			y + 36,
			audio.song_title(key),
			20 if Edition.enabled else 22,
			WHITE,
			1,
			0,
			205 if Edition.enabled else 137
		)
		txt(
			344 if Edition.enabled else 282,
			y + 36,
			(
				audio.SONGS[key][1].split("  /")[0] + "  · 本地"
				if audio.overrides.has(key)
				else audio.SONGS[key][1]
			),
			16,
			DIM,
			0,
			0,
			108 if Edition.enabled else 172
		)
		if audio.unavailable.has(key):
			tag(461, y + 22, "缺失", RED, 56)
		elif key == audio.lock_song:
			tag(461, y + 22, "固定", AQUA, 56)
		elif now:
			tag(461, y + 22, "试听" if audio.preview else "当前", tint, 56)
		txt(599, y + 36, stamp(roundi(audio.songs[key].get_length())), 19, CREAM, 2, 2)
		hotspot(Rect2(53, y, 566, 71), id, listen.bind(i))
	var key = tracks[song]
	var tint = TINT[song % 6]
	var progress = audio.elapsed()
	var total = audio.songs[key].get_length()
	card(658, 114, 586, 226, INK, EDGE)
	var sleeve = -1
	if Edition.enabled:
		for n in Edition.data.people.size():
			if Edition.data.people[n][3] == song + 1:
				sleeve = n
	if sleeve >= 0 and not audio.overrides.has(key):
		face(692, 139, 174, sleeve, tint)
		draw_texture_rect(Edition.flag(Edition.data.people[sleeve][2]), Rect2(825, 270, 55, 55), false)
	else:
		_vinyl(778, 226, progress * 2.43, tint)
	var status = (
		"正在播放" if audio.playing() else "音乐已关闭" if not audio.music or not audio.music_level else "播放结束"
	)
	if Edition.enabled:
		status += "   ·   " + ("循环" if audio.songs[key].loop else "单次")
	txt(913, 157, status, 16, tint, 1, 0, 291)
	txt(912, 203, audio.song_title(key), 34, CREAM, 1, 0, 301)
	txt(
		914,
		244,
		(
			"LOCAL    /    " + audio.overrides[key].format.to_upper()
			if audio.overrides.has(key)
			else (
				"FRONTLINE   /   %02d   /   %s BPM" % [song + 1, audio.SONGS[key][2]]
				if Edition.enabled
				else (
					"CHIPTUNE BATTLE MUSIC"
					if key == "squall"
					else "ISLAND RADIO    /    %s BPM" % audio.SONGS[key][2]
				)
			)
		),
		16,
		DIM,
		2
	)
	meter(914, 274, 300, 8, clampf(progress / total, 0, 1), tint)
	txt(914, 304, stamp(progress), 15, DIM, 2)
	txt(1214, 304, stamp(roundi(total)), 15, DIM, 2, 2)
	card(658, 359, 586, 350, PANEL, EDGE)
	txt(688, 399, "混音", 22, CREAM, 1)
	button(
		1004,
		377,
		211,
		42,
		driver.audio_name() + "    " + ("X" if pad else "M"),
		"audio",
		mode,
		false,
		AQUA,
		17
	)
	for i in 2:
		var value = audio.music_level if not i else audio.fx_level
		var y = 466 + 62 * i
		var id = "volume" + str(i)
		var active = row == tracks.size() + i or hot == id
		var accent = GOLD if active else BLUE if not i else AQUA
		txt(690, y, "音乐" if not i else "音效", 19, accent if active else WHITE, 1)
		meter(LEFT, y - 6, SPAN, 12, value * .01, accent, 20)
		var knob = LEFT + SPAN * value * .01
		card(knob - 6, y - 14, 12, 28, accent, CREAM if active else INK, false, 3)
		txt(1216, y, "%d%%" % value, 18, accent, 2, 2)
		hotspot(Rect2(LEFT - 8, y - 23, SPAN + 16, 46), id, start_drag.bind(i))
	line(684, 575, 1216, 575)
	txt(690, 605, "音效试听", 18, AQUA if fx else CREAM, 1)
	var hint = "选中下方音效可替换" if not fx else key_text("H") + " 替换  ·  WAV / Ogg / MP3"
	if cue in audio.effect_files:
		hint = "本机  ·  " + audio.effect_files[cue].name
	elif cue in audio.missing_effects:
		hint = "本机文件失效，使用内置音效"
	txt(789, 605, hint, 16, AQUA if changed else DIM, 0, 0, 306)
	var count = "%02d / %02d" % [effect + 1, effects.size()]
	if Edition.enabled:
		count = "%02d / 64" % (effect + 1) if effect < 64 else "附加  %d / 3" % (effect - 63)
	txt(1216, 605, count, 17, DIM, 2, 2)
	button(687, 631, 65, 49, "‹", "fxprev", sample_effect.bind(-1), false, AQUA, 25)
	button(
		765,
		631,
		368,
		49,
		"播放   ·   " + audio.EFFECTS[effects[effect]],
		"sample",
		sample_effect,
		row == tracks.size() + 2,
		GOLD,
		18
	)
	button(1146, 631, 69, 49, "›", "fxnext", sample_effect.bind(1), false, AQUA, 25)
	hints(
		[
			["↑ ↓", "选择"],
			["Q", "翻页"] if Edition.enabled else ["← →", "调节"],
			["Enter", "试听 / 开关"],
			["Tab", "切换区域"],
			["R", "固定 / 跟随"],
			["Esc", "返回"]
		]
	)
