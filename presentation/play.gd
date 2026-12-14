extends "res://presentation/ink.gd"
const Chart = preload("res://presentation/chart.gd")
const Captain = preload("res://ai/captain.gd")
const Controls = preload("res://presentation/controls.gd")
const HUD = preload("res://presentation/combat_hud.gd")
const SPEEDS = [1.0, 2.5, 6.0]
const SPEED_LABELS = ["正常", "快速", "极速"]
var driver
var b
var chart = Chart.new()
var planner = Captain.new()
var hud = HUD.new()
var state = "browse"
var price_trial = false
var modal = ""
var upper = false
var cursor = 0
var selected = -1
var index = 0
var choice = 0
var options = []
var paths = {}
var danger = {}
var danger_id = -1
var ai_speed = 0
var delay = 0.0
var fx = {}
var duration = 0.0
var cut_time = 0.0
var arrival_cue = ""
var arrival_after = 0.0
var motion_next = 0.0
var timing = preload("res://presentation/exchange_clock.gd").new()
var remaining = 0.0
var banner = 0.0
var paused_index = 0
var outcome = 0
var communications = 0
var result_sound = false
var page_number = 0
var speech_time = 0.0
var speak_cache = ""
var text_pages = []
var event_index = 0
var score_delay = 0.0


func _ready():
	init_face()
	driver = get_parent()
	hud.attach(self)


func load_match(battle):
	price_trial = false
	b = battle
	chart.tiles.cache.clear()
	chart.fit(b.map, Rect2(26, 123, 919, 584))
	_clear()
	modal = ""
	fx = {}
	remaining = 0
	cut_time = 0
	arrival_cue = ""
	arrival_after = 0
	duration = 0
	result_sound = false
	score_delay = 0.0
	choice = 0
	page_number = 0
	speech_time = 0
	event_index = b.s.fired.size() if b.s.actions else 0
	_scene_cues()
	outcome = 0
	if b.course and b.s.winner >= 0:
		outcome = 2 if next_arena() else 1
	_turn()


## The caller has checked this site against the trial battle's real production list.
func focus_purchase(site, key):
	price_trial = true
	banner = 0
	cursor = site
	_select()
	index = options.find(key)


func _clear():
	selected = -1
	state = "browse"
	paths = {}
	danger = {}
	danger_id = -1
	options = []
	index = 0


func _scene_cues():
	if not Edition.enabled:
		return
	while event_index < b.s.fired.size():
		var ev = b.map.events[b.s.fired[event_index]]
		event_index += 1
		if not ev.text and ev.get("cue", 0):
			driver.sound.play(Edition.data.fx.keys()[int(ev.cue) - 1])


func _turn():
	_clear()
	banner = 0.88
	delay = 0.91
	var units = b.ready(b.s.turn)
	if units.is_empty():
		cursor = 0
	else:
		cursor = units[0].pos
	if b.s.winner == -1:
		driver.sound.set_scene(driver.sound.turn_theme(b))
		driver.sound.play("day" if b.s.turn == 0 else "night")


func advance(delta):
	if modal or not b:
		return
	if score_delay > 0:
		score_delay = maxf(0, score_delay - delta)
		if score_delay <= 0:
			driver.sound.play("fx64")
	if b.s.winner != -1 and remaining <= 0 and not result_sound:
		result_sound = true
		score_delay = 1.02 if Edition.enabled else 0.0
		if b.course:
			outcome = 2 if next_arena() else 1
		driver.sound.set_scene(driver.sound.turn_theme(b))
		driver.sound.play(
			"draw" if b.s.winner == 2 else "loss" if b.s.mode == 0 and b.s.winner == 1 else "win"
		)
	if not b.s.messages.is_empty() and remaining <= 0:
		if Edition.enabled and speech_time == 0:
			driver.sound.set_scene(driver.sound.turn_theme(b))
			var cue = int(b.s.messages[0].get("cue", 0))
			driver.sound.play(Edition.data.fx.keys()[cue - 1] if cue > 0 else "fx11")
		if Edition.enabled and speech_time < .28 and speech_time + delta >= .28:
			driver.sound.play("fx13" if Edition.faction(b.leader(b.s.messages[0].side)) == 5 else "fx12")
		speech_time += delta
		var note = b.s.messages[0]
		if note.has("choices") and b.cpu_side(note.side):
			choice = planner.choose_reply(b)
		if (b.s.mode == 2 or (note.has("choices") and b.cpu_side(note.side))) and speech_time > 2.8:
			_ack()
		return
	var scale = SPEEDS[ai_speed] if b.bot_turn() else 1.0
	banner = maxf(0, banner - delta * scale)
	if remaining > 0:
		var prior = remaining
		remaining = maxf(0, remaining - delta * scale)
		if arrival_after > 0:
			arrival_after = maxf(0, arrival_after - delta * scale)
			motion_next -= delta * scale
			if arrival_after > .055 and motion_next <= 0:
				driver.sound.movement(b.definition(fx.actor))
				motion_next = .218
			if arrival_after <= 0 and arrival_cue:
				driver.sound.play(arrival_cue)
				arrival_cue = ""
		if cut_time > 0 and remaining < cut_time:
			if Edition.enabled and prior >= cut_time:
				driver.sound.play("wave")
			timing.play_cues(driver.sound, cut_time - prior, cut_time - remaining)
		if Edition.enabled:
			if fx.has("pulses") and prior > duration * .53 and remaining <= duration * .53:
				var played = []
				for pulse in fx.pulses:
					var sound = (
						{
							"silo": "fx59",
							"turret": "fx60",
							"cannon": "fx60",
							"laser": "fx61",
							"ray": "fx61",
							"volcano": "fx62"
						}
						. get(pulse.kind, "heavy_hit")
					)
					if sound not in played:
						driver.sound.play(sound)
						played.append(sound)
			if fx.has("impact") and prior > duration * .175 and remaining <= duration * .175:
				driver.sound.play("fx42")
			if remaining <= 0:
				_finish_scene()
		return
	if b.s.winner != -1 or not b.bot_turn():
		return
	delay -= delta * scale
	if delay > 0:
		return
	var cmd = planner.plan_step(b)
	if cmd == null:
		return
	if cmd.is_empty() or not _commit(cmd):
		push_error("AI proposed an illegal order: " + str(cmd))
		_open("pause")
		driver.toast("AI 行动异常，已暂停")


func _finish_scene():
	if not Edition.enabled or not fx:
		return
	if fx.kind in ["cast", "super"]:
		driver.sound.set_scene(driver.sound.turn_theme(b))
	elif fx.kind == "strike" and cut_time > 0:
		driver.sound.play("fx44")


func _commit(cmd) -> bool:
	var before = b.s.energy.duplicate()
	var recover = false
	var surface = false
	if Edition.enabled and cmd.kind == "end":
		for u in b.s.units:
			if u.side == b.s.turn:
				continue
			if u.get("submerged", false):
				surface = true
			if (
				u.hp < 100
				and b.s.owners[u.pos] == u.side
				and b.rules.repair + b.bonus(u.side, "repair", b.definition(u).armor) > 0
			):
				recover = true
	if not b.execute(cmd):
		driver.sound.play("warn")
		driver.toast("指令已失效，请重新选择")
		_clear()
		return false
	_clear()
	driver.checkpoint()
	fx = b.last
	_scene_cues()
	if Edition.enabled:
		if surface:
			driver.sound.play("fx32")
		if recover:
			driver.sound.play("fx27")
		for n in 2:
			if b.s.energy[n] > before[n]:
				var crossed = false
				for high in [false, true]:
					var skill = b.skill(n, high)
					if skill and before[n] < skill.cost and b.s.energy[n] >= skill.cost:
						crossed = true
				if crossed:
					driver.sound.play("fx39")
				elif cmd.kind == "strike" and n == fx.side:
					driver.sound.play("fx38")
	if cmd.kind == "end":
		remaining = 0.0
		cut_time = 0.0
		arrival_after = 0.0
		arrival_cue = ""
		_turn()
		if fx.has("pulses"):
			duration = 1.14
			remaining = duration
		return true
	if fx.dest >= 0:
		cursor = fx.dest
	duration = clampf((fx.route.size() - 1) * 0.068, 0, 0.45)
	arrival_cue = ""
	arrival_after = duration
	motion_next = .218
	if duration > 0:
		driver.sound.movement(b.definition(fx.actor))
	cut_time = 0.0
	if cmd.kind in ["cast", "super"]:
		duration = 1.65 if driver.exchanges else 0.68
		if Edition.enabled and driver.exchanges:
			duration = 3.18 if fx.has("impact") else 2.14
	elif cmd.kind == "strike":
		if driver.exchanges:
			timing.prepare(b, fx)
			cut_time = timing.end_time
		duration += cut_time if cut_time > 0 else 0.66
	elif cmd.kind == "hold":
		duration += 0.13
	else:
		duration += 0.4
	if fx.has("pulses"):
		duration += 1.1
		driver.sound.play("fx58")
	remaining = duration
	delay = 0.19
	match cmd.kind:
		"hold":
			if Edition.enabled:
				driver.sound.play("fx05")
		"strike":
			if cut_time == 0:
				arrival_cue = b.definition(fx.target).armor + "_hit"
		"cast", "super":
			var co = b.leader(fx.side)
			var high = cmd.kind == "super" or Edition.ultimate(co)
			if Edition.enabled:
				for effect in b.skill(fx.side, cmd.kind == "super").effects:
					if effect.kind == "sonar":
						driver.sound.play("fx33")
					elif effect.kind == "muster":
						driver.sound.play("fx28")
			driver.sound.power_theme(co, high)
			driver.sound.play("super" if high else "cast")
		"claim":
			arrival_cue = "capture" if b.s.owners[fx.dest] == fx.side else "claim"
		"assist", "board", "land", "dive":
			arrival_cue = (
				"fx32"
				if Edition.enabled and cmd.kind == "dive" and fx.actor.get("submerged", false)
				else cmd.kind
			)
		"build":
			driver.sound.play("buy")
	if arrival_cue and arrival_after <= 0:
		driver.sound.play(arrival_cue)
		arrival_cue = ""
	return true


func locked():
	return (
		not b
		or modal != ""
		or remaining > 0
		or not b.s.messages.is_empty()
		or b.s.winner != -1
		or b.bot_turn()
	)


func point(where):
	if locked() or state not in ["browse", "move"]:
		return
	var target = chart.find(where)
	if target >= 0:
		cursor = target


func pick(where):
	if locked():
		return
	var p = chart.find(where)
	if p < 0:
		return
	if state == "orders":
		for i in options.size():
			var cmd = options[i]
			if cmd.has("target") and (cmd.drop if cmd.has("drop") else b.unit(cmd.target).pos) == p:
				index = i
				return
		state = "move"
	if state == "shop":
		_clear()
	cursor = p
	act("accept")


func pick_power(high: bool):
	if high and not b.skill(b.s.turn, true):
		return
	upper = high
	modal = "skill" if b.can_cast(upper) else "ability"


func _open(kind):
	modal = kind
	choice = 0
	communications = 0
	if kind == "pause":
		paused_index = 0


func _close():
	modal = ""


func prepare_text():
	if b.s.messages.is_empty():
		return
	var text = b.s.messages[0].text
	if speak_cache == text and text_pages:
		return
	speak_cache = text
	text_pages = []
	var rows = []
	var line_text = ""
	for ch in text:
		if ch == "\n" or regular.get_string_size(line_text + ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x > 860:
			rows.append(line_text)
			line_text = ""
			if rows.size() == 5:
				text_pages.append(rows)
				rows = []
			if ch == "\n":
				continue
		line_text += ch
	if line_text or not rows:
		rows.append(line_text)
	text_pages.append(rows)


func _ack(answer = -1):
	if b.s.messages.is_empty():
		return
	prepare_text()
	if Edition.enabled:
		driver.sound.play("fx14")
	speech_time = 0.0
	if page_number + 1 < text_pages.size():
		page_number += 1
		return
	if b.s.messages[0].has("choices"):
		if b.cpu_side(b.s.messages[0].side):
			b.answer(planner.choose_reply(b))
		else:
			b.answer(choice if answer < 0 else answer)
	else:
		b.s.messages.pop_front()
	choice = 0
	page_number = 0
	if Edition.enabled:
		_scene_cues()
		driver.sound.set_scene(driver.sound.turn_theme(b))
	driver.checkpoint()


func _restart():
	if price_trial:
		# Use the original side, officer and product, including red's opening turn.
		driver.roster.try_purchase()
		return
	driver.start_match(b.pack, b.s.arena, b.s.leaders.duplicate(), b.s.mode, b.s.difficulty, driver.demo, b.course)


func _finish_ask(yes: bool):
	var old = modal
	_close()
	if not yes:
		return
	match old:
		"end":
			_commit({"kind": "end"})
		"skill":
			_commit({"kind": "super" if upper else "cast"})
		"restart":
			_restart()


func _pause_select(i: int):
	match i:
		0:
			_close()
		1:
			_open("log")
		2:
			driver.show_guide()
		3:
			driver.cycle_audio()
		4:
			driver.toggle_exchange()
		5:
			_open("restart")
		6:
			_close()
			driver.checkpoint()
			driver.leave_match()


func _dialog(cmd):
	if modal == "pause":
		match cmd:
			"back", "pause":
				_close()
			"up", "prev":
				paused_index = posmod(paused_index - 1, 7)
			"down", "next":
				paused_index = (paused_index + 1) % 7
			"accept":
				_pause_select(paused_index)
	elif modal == "log":
		match cmd:
			"back", "pause", "accept":
				_open("pause")
			"up", "prev":
				communications = mini(communications + 1, maxi(0, b.s.log.size() - 10))
			"down", "next":
				communications = maxi(0, communications - 1)
	elif modal in ["skill", "ability"]:
		if cmd in ["left", "prev", "up", "right", "next", "down"]:
			if b.skill(b.s.turn, true):
				pick_power(not upper)
		elif cmd in ["back", "pause"]:
			_close()
		elif cmd in ["skill", "accept"]:
			if b.can_cast(upper):
				_finish_ask(true)
			else:
				_close()
	else:
		if cmd in ["back", "pause"]:
			_close()
		elif cmd in ["accept", "end", "skill"] and (cmd == "accept" or cmd == modal):
			_finish_ask(true)


func next_arena():
	return "" if price_trial else b.next_map()


func _win_select(i):
	if i == 0:
		_restart()
	elif i == 2 and next_arena():
		if b.course:
			var run = b.Campaign.advance(b.course, next_arena())
			driver.begin_chapter(b.pack, run, b.s.mode, b.s.difficulty, driver.demo)
			return
		driver.start_match(
			b.pack, next_arena(), b.s.leaders.duplicate(), b.s.mode, b.s.difficulty, driver.demo
		)
	else:
		driver.leave_match()


func act(cmd):
	if not b:
		return
	if modal:
		_dialog(cmd)
		return
	if cmd == "fast":
		ai_speed = (ai_speed + 1) % 3
		driver.toast("AI 行动速度 · " + SPEED_LABELS[ai_speed])
		return
	if cmd == "help":
		driver.show_guide()
		return
	if cmd == "pause":
		if price_trial:
			driver.leave_match()
			return
		_open("pause")
		return
	if remaining > 0:
		if cmd == "accept":
			remaining = 0
			_finish_scene()
		return
	if not b.s.messages.is_empty():
		if cmd in ["left", "right", "up", "down"]:
			choice = 1 - choice
		if cmd == "accept" or (cmd == "back" and not b.s.messages[0].has("choices")):
			_ack()
		return
	if b.s.winner != -1:
		match cmd:
			"left", "up":
				outcome = posmod(outcome - 1, 3 if next_arena() else 2)
			"right", "down":
				outcome = posmod(outcome + 1, 3 if next_arena() else 2)
			"accept":
				_win_select(outcome)
			"back":
				driver.leave_match()
		return
	banner = 0
	if b.bot_turn():
		if cmd == "back":
			_open("pause")
		return
	if cmd == "back":
		match state:
			"orders":
				state = "move"
				index = 0
			"move":
				cursor = b.unit(selected).pos
				_clear()
			"shop":
				_clear()
			_:
				if danger_id != -1:
					_clear()
				else:
					_open("pause")
		return
	if state in ["orders", "shop"]:
		match cmd:
			"up", "left", "prev":
				index = posmod(index - 1, options.size())
			"down", "right", "next":
				index = (index + 1) % options.size()
			"accept":
				choose(index)
		return
	if Controls.DELTAS.has(cmd):
		cursor = b.grid.step(cursor, Controls.DELTAS[cmd])
		return
	match cmd:
		"prev", "next":
			cycle(1 if cmd == "next" else -1)
		"threat":
			_threat()
		"end":
			_open("end")
		"skill":
			pick_power(not b.can_cast() and b.can_cast(true))
		"accept":
			if state == "move":
				_destination()
			else:
				_select()


func choose(i: int):
	if locked() or i < 0 or i >= options.size():
		return
	index = i
	if state == "shop":
		var key = options[index]
		var cost = b.price(key, b.s.turn)
		var budget = b.s.money[b.s.turn]
		if cost > budget:
			driver.sound.play("warn")
			driver.toast("补给金不足，还差 %d 金" % (cost - budget))
			return
		if _commit({"kind": "build", "dest": cursor, "type": key}) and price_trial:
			driver.toast(
				"试购成功    %s    %d − %d = %d 金" % [b.pack.units[key].name, budget, cost, b.s.money[b.s.turn]]
			)
	elif state == "orders":
		_commit(options[index])


func cycle(by: int):
	var list = b.ready(b.s.turn)
	if list.is_empty():
		driver.toast("所有队伍均已行动，可以生产或结束回合")
		return
	var i = list.find(b.at(cursor))
	_clear()
	cursor = list[posmod(i + by, list.size()) if i >= 0 else (0 if by > 0 else -1)].pos


func _select():
	var u = b.at(cursor)
	if not u.is_empty():
		if u.side != b.s.turn:
			if Edition.enabled:
				driver.sound.play("fx34")
			_threat()
			return
		if u.done:
			driver.toast("该队已行动，按 " + key_text("Tab") + " 切换下一队")
			return
		selected = u.id
		state = "move"
		paths = b.paths(u)
		return
	options = b.product_list(cursor)
	if options:
		state = "shop"
		index = 0
		return
	if b.product_domain(cursor) != "" and b.s.owners[cursor] == b.s.turn:
		driver.toast("已满编或本关不允许生产")
	elif b.tile(cursor).capture > 0 and b.s.owners[cursor] != b.s.turn:
		driver.toast("派有占领力的单位前往此格，然后选择占领")
	else:
		driver.toast("请选择己方单位，或在己方空闲设施上生产")


func _destination():
	var u = b.unit(selected)
	if not paths.has(cursor):
		var target = b.at(cursor)
		if target.is_empty() or target.side == u.side:
			driver.toast("请选择蓝色行动格")
			return
		var best = -INF
		var destination = -1
		for p in paths:
			if not b.can_hit(u, p, target, cursor):
				continue
			var f = b.forecast(u, p, target)
			var value = f.hit - f.back + b.tile(p).defense * 0.2 - paths[p].size() * 0.1
			if value > best:
				destination = p
				best = value
		if destination == -1:
			driver.toast("目标不在本回合攻击范围")
			return
		cursor = destination
		options = b.orders(u, cursor)
		index = 0
		for i in options.size():
			if options[i].get("target") == target.id:
				index = i
	else:
		options = b.orders(u, cursor)
		index = 0
	state = "orders"


func _threat():
	var u = b.at(cursor)
	if danger_id != -1 and (u.is_empty() or u.id == danger_id or u.side == b.s.turn):
		danger_id = -1
		danger = {}
		return
	if u.is_empty() or u.side == b.s.turn:
		var best = 10000
		for target in b.s.units:
			if target.side != b.s.turn and b.grid.distance(target.pos, cursor) < best:
				best = b.grid.distance(target.pos, cursor)
				u = target
	if u.is_empty() or u.side == b.s.turn:
		return
	danger_id = u.id
	danger = {}
	if not b.armed(u.type):
		return
	var d = b.definition(u)
	for p in b.paths(u):
		if not d.mobile and p != u.pos:
			continue
		for q in b.map.tiles.size():
			var dist = b.grid.distance(p, q)
			if dist >= d.min and dist <= b.reach(u):
				var target = b.at(q)
				if target and target.side != u.side and not b.can_hit(u, p, target, q):
					continue
				danger[q] = true


func _draw():
	hitboxes.clear()
	if b:
		uniforms(b.leader(0), b.leader(1))
		hud.paint()
