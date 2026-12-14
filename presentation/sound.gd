extends Node
## Music runs on the audio clock. Only fades and scene changes use the game clock.
const LocalMusic = preload("res://presentation/local_music.gd")
const Edition = preload("res://core/edition.gd")
const STANDARD_SONGS = {
	"harbor": ["雾港来信", "图鉴与主菜单", 116],
	"horizon": ["向阳航线", "湛蓝回合", 134],
	"ember": ["赤礁急行", "朱红回合", 146],
	"skyline": ["云际追风", "空中编队", 126],
	"lagoon": ["月湾小憩", "创作工坊", 94],
	"squall": ["风暴眼", "最后三天  /  pmiller", 120],
}
const STANDARD_FX = {
	"move": "移动光标",
	"ok": "确定",
	"cancel": "取消",
	"tab": "切换页面",
	"switch": "拨动开关",
	"save": "保存完成",
	"warn": "指令受限",
	"foot": "步行",
	"wheel": "车轮",
	"track": "履带",
	"air": "飞行",
	"rotor": "旋翼",
	"hull": "航行",
	"day": "湛蓝回合",
	"night": "朱红回合",
	"buy": "生产",
	"assist": "修复",
	"claim": "占领进行中",
	"capture": "占领完成",
	"board": "搭载",
	"land": "部署",
	"dive": "潜航",
	"cast": "发动技能",
	"super": "发动强技",
	"burst": "轻装出击",
	"pulse": "脉冲",
	"heavy": "重装出击",
	"wave": "波动",
	"rush": "突进",
	"arc": "抛物线",
	"surge": "海上出击",
	"soft_hit": "轻装命中",
	"heavy_hit": "装甲命中",
	"sky_hit": "空中命中",
	"sea_hit": "水面命中",
	"break": "退场",
	"win": "胜利",
	"loss": "失利",
	"draw": "平局"
}
var SONGS = Edition.data.music if Edition.enabled else STANDARD_SONGS
var EFFECTS = _fx_list()
const MUSIC_DEFAULT = 68
const FX_DEFAULT = 80
const CROSSFADE = 0.58
var enabled = false:
	set(value):
		enabled = value
		if not enabled:
			stop_effects()
		_mix()
var music = false:
	set(value):
		music = value
		_mix()
var music_level = MUSIC_DEFAULT:
	set(value):
		music_level = clampi(value, 0, 100)
		_mix()
var fx_level = FX_DEFAULT:
	set(value):
		fx_level = clampi(value, 0, 100)
		if fx_level == 0:
			stop_effects()
var lock_song = "":
	set(value):
		lock_song = value if value in SONGS else ""
		_mix()
var scene_song = "harbor"
var preview = "":
	set(value):
		preview = value if value in SONGS else ""
		_mix()
var themes = {}
var overrides = {}
var unavailable = {}
var effect_files = {}
var missing_effects = {}
var clips = {}
var songs = {}
var voices = []
var decks = []
var gains = [0.0, 0.0]
var positions = {}
var names = ["", ""]
var selected = -1
var serial = 0
var duck_left = 0.0
var duck = 1.0
var clock = 0.0
var last_move = -1.0
var draining = false


func _fx_list():
	if not Edition.enabled:
		return STANDARD_FX
	var mapping = {}
	for cue in Edition.data.fx:
		mapping[cue] = Edition.data.fx[cue][0]
	return mapping


func _ready():
	for i in 10:
		var player = AudioStreamPlayer.new()
		add_child(player)
		if i < 2:
			decks.append(player)
			player.finished.connect(_track_ended.bind(i))
		else:
			voices.append(player)
	for key in EFFECTS:
		clips[key] = load("res://assets/audio/" + key + ".wav")
	for key in SONGS:
		songs[key] = _builtin(key)


func _builtin(key):
	var resource = load("res://assets/audio/" + key + ".ogg")
	resource.loop = bool(SONGS[key][3]) if Edition.enabled else true
	resource.loop_offset = 8.0 if not Edition.enabled and key == "squall" else 0.0
	return resource


func song_title(key):
	return overrides[key].name if overrides.has(key) else SONGS[key][0]


func _replace(key, stream):
	for i in names.size():
		if names[i] == key:
			_silence(i)
			if selected == i:
				selected = -1
	positions.erase(key)
	songs[key] = stream
	_mix()


func import_song(key, path):
	if key not in SONGS:
		return "未知曲目"
	var result = LocalMusic.import_song(key, path)
	if result.error:
		return result.error
	unavailable.erase(key)
	overrides[key] = result.meta
	_replace(key, result.stream)
	return ""


func restore_song(key):
	unavailable.erase(key)
	if overrides.has(key):
		overrides.erase(key)
		_replace(key, _builtin(key))


func import_effect(key, path):
	if key not in EFFECTS:
		return "未知音效"
	var result = LocalMusic.import_song(key, path, true)
	if result.error:
		return result.error
	stop_effects()
	missing_effects.erase(key)
	effect_files[key] = result.meta
	clips[key] = result.stream
	return ""


func restore_effect(key):
	if key not in EFFECTS:
		return
	missing_effects.erase(key)
	if effect_files.erase(key):
		stop_effects()
		clips[key] = load("res://assets/audio/" + key + ".wav")


func target() -> String:
	if not preview.is_empty():
		return preview
	return lock_song if not lock_song.is_empty() else scene_song


func playing() -> String:
	return names[selected] if selected >= 0 else ""


func elapsed() -> float:
	return decks[selected].get_playback_position() if selected >= 0 else 0.0


func set_scene(key: String):
	if songs.has(key):
		scene_song = key
		_mix()


func officer_theme(id, commander) -> String:
	if themes.has(id):
		return themes[id]
	if Edition.enabled:
		return Edition.tune(int(commander.get("track", Edition.data.people[int(commander.portrait) % 19][3])))
	return "harbor"


func power_theme(commander, high: bool):
	if not Edition.enabled:
		return
	if Edition.faction(commander) == 5:
		set_scene(Edition.tune(36 if high else 35))
	else:
		set_scene(Edition.tune(29 if high else 18))


func turn_theme(b) -> String:
	if Edition.enabled:
		if b.s.winner != -1:
			if b.s.winner == 2:
				return Edition.tune(41)
			if b.s.mode == 0 and b.s.winner == 1:
				return Edition.tune(43)
			if b.course and not b.next_map():
				return Edition.tune(46)
			return Edition.tune(42)
		if b.s.messages.size():
			var note = b.s.messages[0]
			if note.get("score_track", 0) > 0:
				return Edition.tune(int(note.score_track))
			var n = Edition.faction(b.leader(note.side))
			return Edition.tune([12, 17, 23, 28, 38][n - 1])
		return officer_theme(b.s.leaders[b.s.turn], b.leader(b.s.turn))
	if b.s.winner != -1:
		return "lagoon" if b.s.mode == 0 and b.s.winner == 1 else "harbor"
	var deadline = b.mission.get("days", b.rules.days)
	if deadline > 3 and b.s.day > deadline - 3:
		return "squall"
	var id = b.s.leaders[b.s.turn]
	if themes.has(id):
		return themes[id]
	var commander = b.leader(b.s.turn)
	if commander.filter == "sky":
		return "skyline"
	return "horizon" if b.s.turn == 0 else "ember"


func preferences():
	var stored = unavailable.duplicate(true)
	stored.merge(overrides.duplicate(true), true)
	var sounds = missing_effects.duplicate(true)
	sounds.merge(effect_files.duplicate(true), true)
	return {
		"music_level": music_level,
		"fx_level": fx_level,
		"lock_song": lock_song,
		"themes": themes.duplicate(),
		"local_music": stored,
		"local_effects": sounds
	}


func apply_preferences(settings):
	var catalog = preload("res://core/catalog.gd")
	if catalog.number(settings.get("music_level"), 0, 100):
		music_level = int(settings.music_level)
	if catalog.number(settings.get("fx_level"), 0, 100):
		fx_level = int(settings.fx_level)
	if settings.get("themes") is Dictionary:
		for id in settings.themes:
			var selection = settings.themes[id]
			if (
				id is String
				and id.length() <= 48
				and id.is_valid_ascii_identifier()
				and selection is String
				and selection in SONGS
			):
				themes[id] = selection
	if settings.get("local_music") is Dictionary:
		for key in SONGS:
			if key not in settings.local_music:
				continue
			var meta = LocalMusic.metadata(settings.local_music[key])
			if meta.is_empty():
				continue
			var stream = LocalMusic.recall(key, meta)
			if stream:
				unavailable.erase(key)
				overrides[key] = meta
				_replace(key, stream)
			else:
				restore_song(key)
				unavailable[key] = meta
	if settings.get("local_effects") is Dictionary:
		for key in EFFECTS:
			if key not in settings.local_effects:
				continue
			var meta = LocalMusic.metadata(settings.local_effects[key], true)
			if not meta:
				continue
			var stream = LocalMusic.recall(key, meta, true)
			if stream:
				missing_effects.erase(key)
				effect_files[key] = meta
				clips[key] = stream
			else:
				restore_effect(key)
				missing_effects[key] = meta
	if settings.get("lock_song") is String and settings.lock_song in SONGS:
		lock_song = settings.lock_song
	_mix()


func _silence(index):
	if names[index] and decks[index].stream.loop:
		positions[names[index]] = decks[index].get_playback_position()
	decks[index].stop()
	decks[index].stream = null
	names[index] = ""
	gains[index] = 0.0


func _track_ended(index):
	if draining or not names[index] or decks[index].playing:
		return
	var ended = names[index]
	_silence(index)
	if selected != index:
		return
	selected = -1
	if preview:
		return
	if not lock_song and scene_song == ended:
		scene_song = Edition.tune(41) if ended == "track43" else "harbor"
	_mix()


func _mix():
	if decks.size() < 2 or draining:
		return
	if not (enabled and music and music_level > 0):
		for i in 2:
			if names[i]:
				_silence(i)
		selected = -1
		return
	var next = target()
	if next == playing() or next not in songs:
		return
	if next in names:
		selected = names.find(next)
		return
	var i = 0 if selected == -1 else 1 - selected
	if names[i]:
		_silence(i)
	selected = i
	names[i] = next
	var player = decks[i]
	player.stream = songs[next]
	player.volume_db = -80
	var start = float(positions.get(next, 0.0))
	if start >= songs[next].get_length() or start < 0.0:
		start = songs[next].loop_offset
	player.play(start)


func _process(delta):
	clock += delta
	duck_left = maxf(0, duck_left - delta)
	duck = move_toward(duck, .46 if duck_left > 0 else 1.0, delta * (9.0 if duck_left > 0 else 1.9))
	if selected == -1:
		return
	for i in 2:
		if names[i].is_empty():
			continue
		gains[i] = move_toward(gains[i], 1.0 if i == selected else 0.0, delta / CROSSFADE)
		if i != selected and gains[i] == 0.0:
			_silence(i)
			continue
		var gain = sin(gains[i] * PI * .5) * duck * .68 * music_level * .01
		decks[i].volume_db = linear_to_db(maxf(.0001, gain))


func play(key: String, pitch = 1.0):
	if not enabled or fx_level <= 0 or not clips.has(key) or draining:
		return
	if key == "move":
		if clock - last_move < .058:
			return
		last_move = clock
	var weight = 1.0
	if key in ["move", "tab", "ok", "cancel", "switch"]:
		weight = .37 if key == "move" else .62
	elif key in ["fx12", "fx13"]:
		weight = .31
	elif key in ["fx17", "fx20", "wheel", "track", "foot", "rotor", "hull", "air"]:
		weight = .66
	elif key in ["win", "loss", "draw", "cast", "super", "day", "night", "capture"]:
		duck_left = maxf(duck_left, clips[key].get_length() * .83)
	elif key.ends_with("_hit") or key in ["break", "burst", "pulse", "heavy", "wave", "rush", "arc", "surge"]:
		duck_left = maxf(duck_left, .39)
	var index = serial % voices.size()
	serial += 1
	var voice = voices[index]
	voice.stream = clips[key]
	voice.volume_db = linear_to_db(.63 * weight * fx_level * .01)
	voice.pitch_scale = pitch
	voice.play()


func stop_effects():
	for voice in voices:
		voice.stop()
		voice.stream = null
	duck_left = 0.0


func movement(row):
	var cue = "rotor" if row.sprite == "wasp" else row.move_type
	if Edition.enabled:
		cue = {"ranger": "fx17", "sol": "fx20", "ram": "fx20", "lift": "rotor"}.get(row.sprite, cue)
	play(cue, .94 + minf(12, row.speed) * .012)


func strike(row, style):
	if Edition.enabled:
		return (
			{
				"scout": "burst",
				"ranger": "rush",
				"rover": "burst",
				"prism": "burst",
				"wasp": "burst",
				"bastion": "heavy",
				"lobber": "heavy",
				"ram": "pulse",
				"sol": "pulse",
				"meteor": "arc",
				"veil": "fx50",
				"swift": "fx50",
				"manta": "fx51",
				"whale": "surge",
				"eel": "fx53",
				"coral": "fx53"
			}
			. get(row.sprite, "burst")
		)
	if style in ["arc", "rush"]:
		return style
	if row.domain == "sea":
		return "surge"
	if row.domain == "sky":
		return "wave"
	if row.armor == "soft":
		return "burst"
	return "heavy" if row.move_type == "track" else style


func exchange(cue, step, actors):
	if cue == "launch":
		var attacker = actors[step.side].def
		play(strike(attacker, step.style), 1.0 if step.side == 0 else .954)
	else:
		var target_actor = actors[1 - step.side]
		play(target_actor.def.armor + "_hit")
		if target_actor.loss >= target_actor.unit.hp:
			play("break")


func shutdown():
	if draining:
		return
	enabled = false
	draining = true
	clips.clear()
	songs.clear()


func _exit_tree():
	shutdown()
