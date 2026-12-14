extends "res://presentation/ink.gd"
## A replayable workshop view. No commands here can affect the selected scenario or save slot.
const SPEEDS = [0.25, 0.5, 1.0, 1.5, 2.0]
var driver
var gallery = false
var chart = preload("res://presentation/chart.gd").new()
var timing = preload("res://presentation/exchange_clock.gd").new()
var renderer = preload("res://presentation/skirmish.gd").new()
var b
var fx = {}
var amount = 0.0
var elapsed = 0.0
var speed_id = 2
var playing = false
var repeat_clip = false
var dragging = false
var detail = false
var report = []
var no_reply = ""
var play_on_close = false


func _ready():
	init_face()
	driver = get_parent()


func prepare(result):
	dragging = false
	detail = false
	no_reply = result.no_reply
	# A zero counter modifier can leave a diagnostic term without a playable reply.
	report = result.report.slice(0, 1) if no_reply else result.report
	b = result.battle
	fx = result.event
	amount = result.base
	timing.prepare(b, fx)
	chart.tiles.cache.clear()
	restart()


func restart():
	if Edition.enabled:
		driver.sound.play("wave")
	elapsed = 0.0
	playing = true
	queue_redraw()


func advance(delta):
	if not playing:
		return
	var old = elapsed
	elapsed = minf(timing.end_time, elapsed + delta * SPEEDS[speed_id])
	timing.play_cues(driver.sound, old, elapsed)
	if elapsed >= timing.end_time:
		if Edition.enabled:
			driver.sound.play("fx44")
		if repeat_clip:
			elapsed = 0
		else:
			playing = false
	queue_redraw()


func seek(seconds):
	playing = false
	elapsed = clampf(seconds, 0.0, timing.end_time)
	queue_redraw()


func _scrub():
	dragging = true
	drag_timeline()


func drag_timeline():
	if dragging:
		seek((pointer.x - 41) / 1198.0 * timing.end_time)


func act(cmd):
	if cmd == "fast" or (detail and cmd in ["accept", "back", "pause"]):
		detail = not detail
		if detail:
			play_on_close = playing
			playing = false
			dragging = false
		else:
			playing = play_on_close
		queue_redraw()
		return
	if detail:
		return
	match cmd:
		"back":
			playing = false
			driver.display(driver.roster if gallery else driver.studio)
		"accept", "pause":
			if elapsed >= timing.end_time:
				restart()
			else:
				playing = not playing
		"left", "right":
			seek(elapsed + (1.0 if cmd == "right" else -1.0) / 60.0)
		"prev", "next":
			var times = [0.0]
			for step in timing.steps:
				times.append(step.hit)
			times.append(timing.end_time)
			if cmd == "prev":
				times.reverse()
			for at in times:
				if (cmd == "prev" and at < elapsed - 0.001) or (cmd == "next" and at > elapsed + 0.001):
					seek(at)
					break
		"up", "down":
			speed_id = posmod(speed_id + (1 if cmd == "up" else -1), SPEEDS.size())
		"end":
			if gallery:
				driver.roster.next_preview()
			else:
				driver.studio.next_case()
		"skill":
			restart()
		"help":
			playing = false
			if gallery:
				driver.roster.demo()
			else:
				driver.studio.preview_scenario()
		"threat":
			repeat_clip = not repeat_clip
	queue_redraw()


func _draw():
	if not b:
		return
	hitboxes.clear()
	uniforms(b.leader(0), b.leader(1))
	background()
	header("交锋预演", "基础伤害  " + Catalog.Pairs.label(amount))
	txt(425, 52, b.leader(0).name + "    对    " + b.leader(1).name, 18, WHITE, 1, 0, 222)
	txt(695, 52, Catalog.word(b.s.weather), 18, AQUA, 1, 1, 78)
	button(747, 29, 135, 44, "下一组  " + key_text("E"), "example", act.bind("end"), false, AQUA, 18)
	button(
		895,
		29,
		138,
		44,
		"循环  " + ("开" if repeat_clip else "关"),
		"loop",
		act.bind("threat"),
		repeat_clip,
		AQUA,
		18
	)
	button(
		1054,
		29,
		190,
		44,
		("返回图鉴  " if gallery else "返回编辑  ") + key_text("Esc"),
		"back",
		act.bind("back"),
		false,
		GOLD,
		18
	)
	renderer.paint(self, fx, elapsed / timing.end_time, true)
	var bar_x = 41
	var bar_w = 1198
	box(bar_x, 646, bar_w, 7, EDGE)
	box(bar_x, 646, bar_w * elapsed / timing.end_time, 7, AQUA)
	for step in timing.steps:
		var at = bar_x + bar_w * step.hit / timing.end_time
		box(at - 3, 640, 6, 19, TEAMS[step.side])
	hotspot(Rect2(bar_x, 634, bar_w, 30), "timeline", _scrub)
	var cursor_x = bar_x + bar_w * elapsed / timing.end_time
	box(cursor_x - 4, 638, 8, 23, GOLD)
	var msg = "暂停" if playing else ("重播" if elapsed >= timing.end_time else "继续")
	button(39, 678, 138, 44, msg, "play", act.bind("accept"), true, GOLD, 19)
	button(189, 678, 136, 44, "上一帧", "previous", act.bind("left"), false, AQUA, 17)
	button(336, 678, 136, 44, "下一帧", "forward", act.bind("right"), false, AQUA, 17)
	button(
		489, 678, 117, 44, "× " + String.num(SPEEDS[speed_id], 2), "speed", act.bind("up"), false, AQUA, 19
	)
	button(619, 678, 133, 44, "命中时点", "moment", act.bind("next"), false, AQUA, 17)
	button(765, 678, 126, 44, "算式  " + key_text("Z"), "terms", act.bind("fast"), false, AQUA, 18)
	button(904, 678, 167, 44, "试玩地图  " + key_text("H"), "deploy", act.bind("help"), false, AQUA, 18)
	txt(1238, 699, "%.2f   /   %.2f 秒" % [elapsed, timing.end_time], 19, CREAM, 1, 2, 157)
	hints([["Enter", msg], ["← →", "逐帧"], ["↑ ↓", "变速"], ["R", "重播"], ["F", "循环"], ["Esc", "返回"]])
	if detail:
		_details()


func _details():
	hitboxes.clear()
	dim()
	card(109, 167, 1062, 471, INK, EDGE)
	txt(154, 217, "伤害怎么算", 30, CREAM, 1)
	txt(360, 218, "取整后不超过受击方的剩余兵力", 18, DIM)
	button(963, 196, 162, 42, "收起  " + key_text("Esc"), "terms_close", act.bind("back"), true, GOLD, 18)
	for i in 2:
		var y = 264 + i * 151
		card(149, y, 981, 132, PANEL, EDGE, false, 4)
		if i >= report.size():
			txt(174, y + 37, "无反击", 20, GOLD, 1)
			txt(174, y + 89, no_reply, 20, WHITE, 1)
			continue
		var part = report[i]
		var label = "反击" if i == 1 else "先手"
		var color = TEAMS[part.side]
		txt(174, y + 30, label + "  /  " + timing.actors[part.side].def.name, 21, color, 1, 0, 376)
		txt(1103, y + 30, "兵力 %d   ·   对方剩余 %d" % [part.hp, part.cap], 17, DIM, 0, 2, 395)
		var formula = (
			"基础 %s   ×   兵力 %s%%   ×   威力 %d%%   ×   穿透 %d%%"
			% [
				Catalog.Pairs.label(part.base),
				String.num(part.strength * 100, 1),
				part.boost,
				100 - part.guard
			]
		)
		if i:
			formula += "   ×   反击 %d%%" % roundi(part.mult * 100.0)
		txt(174, y + 71, formula, 20, WHITE, 1, 0, 722)
		txt(1103, y + 71, "损失   −%d" % part.amount if part.amount else "无损失", 26, GOLD, 1, 2, 176)
		var guard = (
			"防护 %d   +   地形 %d   +   加成 %d   →   总防护 %d%%"
			% [part.armor, part.cover, part.defense_bonus, part.guard]
		)
		txt(174, y + 107, guard, 16, DIM, 0, 0, 637)
		txt(1103, y + 106, "取整前   %.3f" % part.raw, 17, DIM, 1, 2)
	var flags = [
		"十格兵力" if b.rules.get("hp_steps", false) else "连续兵力",
		"地形防护随兵力下降" if b.rules.get("scaled_cover", false) else "固定地形防护",
		"反击已关闭" if b.rules.counter == 0 else ("只允许相邻反击" if b.rules.get("adjacent_reply", false) else "射程内反击")
	]
	txt(154, 590, "地图规则    /    " + "     ·     ".join(flags), 18, AQUA, 1, 0, 961)
