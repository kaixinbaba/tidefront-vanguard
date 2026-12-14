extends RefCounted
## Side-view presentation. Timing comes from the same immutable event in game and in the editor.
const Ink = preload("res://presentation/ink.gd")
const Art = preload("res://core/artwork.gd")
const GLOW = Color("fff38a")
const TINT = [Color("238af0"), Color("f9604d")]
const AREA = Rect2(40, 230, 1200, 324)
var impact = preload("res://presentation/impact_art.gd").new()
var scene = preload("res://presentation/backdrop.gd").new()
var figures = preload("res://presentation/battle_figures.gd").new()
var v
var clock
var time = 0.0
var motes = []


func paint(view, e, progress: float, preview = false):
	v = view
	clock = v.timing
	time = clampf(progress, 0, 1) * clock.end_time
	if not preview:
		# Leave the CO portraits and the turn indicator legible throughout the exchange.
		v.hitboxes.clear()
		v.box(0, 100, 1280, 700, Color("081625ed"))
	v.card(32, 132, 1216, 493, Ink.INK, Ink.EDGE, true)
	for side in 2:
		var a = clock.actors[side]
		var state = clock.body(side, time)
		_panel(side, a, state)
		_land(side, a)
		_team(side, a, state)
	v.box(637, 230, 6, 324, Color("11223eaa"))
	v.box(639, 230, 2, 324, Color("fff1c999"))
	_weather()
	for action in clock.steps:
		_action(action)
	v.tag(584, 137, clock.phase_at(time), Ink.GOLD, 112)
	var range_value = v.b.grid.distance(e.dest, e.target.pos)
	v.txt(640, 195, "%d 格" % range_value, 17, Ink.DIM, 1, 1, 75)
	if not preview:
		v.button(
			544,
			654,
			192,
			47,
			v.key_text("Enter") + "   跳过",
			"skip",
			v.act.bind("accept"),
			false,
			Ink.GOLD,
			18
		)


func _panel(side, a, state):
	var x = 52 if side == 0 else 700
	var color = Ink.TEAMS[side]
	var def = a.def
	var role = "先手" if clock.steps[0].side == side else ("反击" if a.action else "无反击")
	var right = x + 524
	if Ink.Edition.enabled:
		v.draw_texture_rect(Ink.Edition.flag(Ink.Edition.teams[side]), Rect2(right - 158, 139, 48, 48), false)
	v.tag(x, 153, role, color, 78)
	v.txt(x + 92, 166, def.name, 24, Ink.CREAM, 1, 0, 224)
	v.txt(right - 70, 166, "兵力", 17, Ink.DIM, 0, 2)
	v.txt(right, 166, state.health, 30, color, 2, 2)
	v.meter(x, 193, 524, 19, state.health / 100.0, color, 10)
	var position = a.unit.pos
	if clock.steps[0].side == side:
		position = v.fx.dest
	var tile = v.chart.tiles.get_tile(v.b.pack, v.b.map, position, int(v.b.s.owners[position]))
	v.draw_texture_rect(tile, Rect2(x, 565, 42, 42), false)
	v.txt(x + 54, 587, a.place.name, 19, Ink.CREAM, 1, 0, 130)
	var defense = v.b.ground_cover(a.unit, position)
	v.txt(x + 200, 587, "地形防护  %d" % defense, 17, Ink.DIM, 1, 0, 143)
	var lost = a.unit.hp - state.health
	v.txt(right, 587, "损失   −%d" % lost if lost else "未受损", 19, Ink.GOLD if lost else Ink.AQUA, 1, 2)


func _land(side, a):
	var x = AREA.position.x + 600 * side
	var tex = scene.plate(a.place, a.def.domain, side)
	v.draw_texture_rect(tex, Rect2(x, AREA.position.y, 600, AREA.size.y), false)
	if (
		Ink.Edition.enabled
		and a.def.domain != "sky"
		and (
			a.place.sprite
			in [
				"silo",
				"turret",
				"cannon",
				"laser",
				"ray",
				"fortress",
				"volcano",
				"pipe",
				"broken_pipe",
				"relay",
				"factory",
				"hq",
				"airport",
				"port"
			]
		)
	):
		var pos = v.fx.dest if clock.steps[0].side == side else a.unit.pos
		var facility = Ink.Edition.tile(a.place.sprite, int(v.b.s.owners[pos]))
		if facility:
			v.draw_texture_rect(
				facility, Rect2(x + (448 if side else 20), 301, 132, 132), false, Color(.80, .92, 1, .89)
			)
	if a.def.domain == "sea":
		for i in 23:
			var pos = Vector2(x + (i * 53 + int(42 * time)) % 540, 431 + (i * 23) % 114)
			v.box(pos.x, pos.y, 10 + 6 * (i % 6), 3, Color("abfff5ab"))
	if a.def.domain == "sky":
		for i in 8:
			var shift = (i * 229 + int(82 * time)) % 510
			v.box(x + (shift if side else 515 - shift), 269 + (i * 61) % 254, 69, 4, Color("fefbdfb4"))


func _anchor(side):
	var actor = clock.actors[side]
	var y = 356 if actor.def.domain == "sky" else (423 if actor.def.domain == "sea" else 422)
	return Vector2(339 + 602 * side, y)


func _seat(side, j, at, press):
	var a = clock.actors[side]
	var point = _anchor(side)
	var step = [0, 0, 192, 148, 114, 96][a.count]
	var direction = 1 - 2 * side
	var offset = (a.count - 1) * step * 0.5 - j * step
	point.x += direction * (offset + 24 * press - 27 * (1 - smoothstep(0.0, 0.17, at)))
	if a.count > 1:
		point.y += (25 if j % 2 == 0 else -22)
	match a.def.domain:
		"sky":
			point.y += 11 * sin(at * 6 + j * 1.3) - press * 13
		"sea":
			point.y += 4 * sin(at * 7 + j * 1.6)
		_:
			point.y -= roundi(press * absf(sin(at * 14 + j)) * 8)
	return point.round()


func _team(side, a, state):
	var size = [0, 216, 192, 168, 144, 132][a.count]
	var direction = 1 - 2 * side
	var pose = (1 + int(time * 14) % 3) if a.def.domain in ["sea", "sky"] else 0
	var press = 0.0
	if state.attack >= 0:
		var wave = state.attack
		press = sin(wave * PI)
		pose = [1, 2, 3, 2, 3, 1][mini(5, floori(wave * 6))]
		if a.action.style == "rush":
			press *= 2.1
	if state.react >= 0:
		pose = 4 if state.react < 0.65 else 5
		press = -0.6 * sin(state.react * PI)
	var art = ""
	var cycle = 0.0
	if state.attack >= 0 or state.react >= 0:
		art = ("blue" if side == 0 else "red") + ("_attack_png" if state.attack >= 0 else "_react_png")
		cycle = maxf(state.attack, state.react)
	var strip = Art.get_texture(a.def, art) if art else null
	var color = Color.WHITE
	if state.react >= 0:
		var blink = sin(state.react * 3 * PI) * (1 - state.react)
		color = Color(1.0 + 0.8 * blink, 0.88 - 0.4 * blink, 0.88 - 0.56 * blink)
	var sprite
	if Ink.Edition.enabled and not strip and not a.def.has("red_png" if side else "blue_png"):
		if state.react >= 0:
			sprite = Ink.Edition.figure(a.def.sprite, side, "react", clampi(int(state.react * 3), 0, 2))
			color = Color.WHITE
		elif state.attack >= 0:
			# Frame two is the first flash. Keep it at the release point even
			# when the workshop changes the impact percentage or duration.
			var release = (a.action.release - a.action.start) / a.action.duration
			var trigger = (
				2 * state.attack / release
				if state.attack < release
				else 2 + 4 * (state.attack - release) / (1.0 - release)
			)
			sprite = Ink.Edition.figure(a.def.sprite, side, "attack", clampi(floori(trigger), 0, 5))
		else:
			sprite = Ink.Edition.figure(a.def.sprite, side, "stand", int(time * 4.0) % 2)
	if not strip and not sprite:
		sprite = figures.frame(a.def, side, pose, v.chart.pieces)
	for j in [1, 3, 4, 2, 0]:
		if j >= state.size:
			continue
		var seat = _seat(side, j, time, press)
		var rect = Rect2((seat - Vector2.ONE * size / 2).round(), Vector2(size, size))
		if Ink.Edition.enabled and a.def.domain != "sea":
			var y = seat.y + size * .375 if a.def.domain == "land" else 523
			var w = size * .35 if a.def.domain == "land" else size * .24
			v.box(seat.x - w, y, 2 * w, 7, Color("071d3844"))
			v.box(seat.x - w + 11, y + 7, 2 * w - 22, 3, Color("071d3833"))
		if strip:
			var h = strip.get_height()
			var frames = int(strip.get_width() / h)
			var frame = clampi(floori(cycle * frames), 0, frames - 1)
			v.draw_texture_rect_region(strip, rect, Rect2(frame * h, 0, h, h), color)
		else:
			v.draw_texture_rect(sprite, rect, false, color)
		if press > 0.08 and a.def.domain != "sky":
			var tint = Color("e3fff1") if a.def.domain == "sea" else Color("ffe4ac")
			for n in 3:
				var dust = fmod(time * 3 + j * 0.31 + n * 0.16, 1.0)
				tint.a = (1 - dust) * 0.86
				v.box(
					seat.x - direction * (size * 0.32 + 44 * dust),
					seat.y + size * 0.29 - 26 * dust,
					15,
					8,
					tint
				)


func _action(action):
	if time < action.release:
		return
	var side = action.side
	var other = 1 - side
	var source = clock.actors[side]
	var target = clock.actors[other]
	var attackers = maxi(1, clock.visible_count(side, action.start))
	var defenders = maxi(1, clock.visible_count(other, action.start))
	var travel = (time - action.release) / (action.hit - action.release)
	if travel < 1.13:
		var advance = sin((action.release - action.start) * PI / action.duration)
		if action.style == "rush":
			advance *= 2.1
		for i in attackers:
			var begin = _seat(side, i, action.release, advance)
			begin.x += (1 - 2 * side) * (35 if source.def.armor == "soft" else 58)
			begin.y -= 18 if source.def.armor == "heavy" else 4
			var end = _seat(other, i % defenders, action.hit, 0.0)
			_trail(action, begin, end, travel - 0.026 * i, i)
	var elapsed = time - action.hit
	if elapsed < 0 or elapsed > action.reaction_time + 0.13 or target.loss <= 0:
		return
	var span = action.reaction_time + 0.13
	var u = elapsed / span
	for j in defenders:
		var local = (u - 0.041 * (j % 3)) / 0.89
		if local < 0 or local >= 1:
			continue
		var point = _seat(other, j, action.hit, 0.0)
		var lost = j >= clock.visible_count(other, clock.end_time)
		var size = 148 if lost else 108
		if target.def.domain == "sea":
			point.y += 18
		if lost:
			_sparks(point, local, j)
		var tex = impact.frame(target.def.domain, local)
		var opacity = 1.0 - smoothstep(0.72, 1.0, local)
		v.draw_texture_rect(
			tex, Rect2(point - Vector2.ONE * size / 2, Vector2(size, size)), false, Color(1, 1, 1, opacity)
		)
	var place = _anchor(other) + Vector2(0, -78 - u * 21)
	v.txt(place.x, place.y, "−%d" % target.loss, 42, Ink.CREAM, 2, 1, 143, 6)


func _trail(action, begin, end, travel, i):
	if travel < 0:
		return
	if travel < 0.29:
		var span = roundi(18 * (1 - travel / 0.29) + 2)
		var at = begin.round()
		v.box(at.x - span, at.y - 3, span * 2, 6, GLOW)
		v.box(at.x - 2, at.y - span, 4, span * 2, Ink.CREAM)
	for j in range(7, -1, -1):
		var t = travel - j * 0.018
		if t < 0 or t > 1:
			continue
		var point = begin.lerp(end, t)
		var style = action.style
		if style == "arc":
			point.y -= minf(104, minf(begin.y, end.y) - 243) * sin(t * PI)
		elif style == "wave":
			point.y += 32 * sin(t * 3 * PI + i) * sin(t * PI)
		else:
			point.y -= 14 * sin(t * PI)
		var w = 16 - j
		var h = 10 - j
		if style == "rush":
			w += 11
			h -= 2
		var tint = GLOW if j < 2 else Ink.TEAMS[action.side] if Ink.Edition.enabled else TINT[action.side]
		if (
			Ink.Edition.enabled
			and j == 0
			and (
				clock.actors[action.side].def.sprite
				in ["ranger", "meteor", "veil", "swift", "wasp", "eel", "coral"]
			)
		):
			var turn = (end - begin).angle()
			if style == "arc":
				turn = Vector2(end.x - begin.x, end.y - begin.y - 104 * PI * cos(t * PI)).angle()
			v.draw_set_transform(point, turn, Vector2.ONE)
			v.draw_texture_rect(Ink.Edition.picture("vfx/9"), Rect2(-42, -35, 70, 70), false)
			v.draw_set_transform(Vector2.ZERO)
			continue
		if j == 0:
			var glow = Rect2((point - Vector2(w, h) * 0.5).round(), Vector2(w, h))
			v.draw_rect(glow.grow(3), Color("41355fca"))
			v.draw_rect(glow.grow(1), tint)
			v.draw_rect(glow.grow(-2), Color.WHITE)
		else:
			tint.a = (8 - j) / 7.0
			v.box(roundi(point.x - w / 2.0), roundi(point.y - h / 2.0), w, h, tint)


func _sparks(point, t, index):
	for n in 9:
		var ray = Vector2.from_angle(n * TAU / 9 + index * 0.69)
		var pos = point + ray * minf(1.0, t * 1.6) * (69 if n % 2 == 0 else 83)
		pos.y += -sin(t * PI) * 30 + t * t * 18
		var edge = roundi(9 * (1 - t))
		if edge < 1 or not AREA.grow(-edge).has_point(pos):
			continue
		v.box(roundi(pos.x), roundi(pos.y), edge, edge, [Ink.GOLD, Ink.CREAM, Ink.ORANGE][n % 3])


func _weather():
	if v.b.s.weather == "clear":
		return
	var rain = v.b.s.weather == "rain"
	v.draw_rect(AREA, Color("2542693d") if rain else Color("f4fffe0e"))
	if motes.is_empty():
		var rng = RandomNumberGenerator.new()
		rng.seed = 92
		for i in 155:
			motes.append(Vector3i(rng.randi_range(0, 1120), rng.randi_range(0, 282), rng.randi_range(0, 12)))
	for i in 155 if rain else 52:
		var grain = motes[i]
		var speed = 1.0 + grain.z * 0.054
		var x = 57 + posmod(grain.x + int(time * speed * (-127 if rain else 566)), 1120)
		var y = 237 + posmod(grain.y + int(time * speed * (435 if rain else 13)), 282)
		if rain:
			v.line(x, y, x - 4 - grain.z * 0.3, y + 12 + grain.z, Color("dbf3ffb0"), 2)
		else:
			v.box(x, y, 23 + grain.z * 2, 3, Color("f8fffdab"))
