extends RefCounted


## Declarative scenario interpreter. Never evaluate scripts or arbitrary file paths.
static func dispatch(b, trigger: String, side: int, pos: Variant = -1):
	if b.s.winner != -1:
		return
	for i in b.map.events.size():
		var ev = b.map.events[i]
		if ev.trigger != trigger or b.s.fired.has(i):
			continue
		var team = int(ev.side)
		if trigger not in ["start", "decision"] and team != side:
			continue
		if ev.get("needs", "") and ev.needs not in b.s.flags:
			continue
		if trigger == "decision" and ev.needs != pos:
			continue
		if trigger == "day" and b.s.day != ev.day:
			continue
		if trigger == "enter" and pos != ev.pos:
			continue
		if trigger == "funds" and b.s.money[side] < ev.get("threshold", 0):
			continue
		if trigger == "signal" and b.s.score[side] < ev.get("threshold", 0):
			continue
		b.s.fired.append(i)
		match ev.kind:
			"spawn":
				var spot = nearest_slot(b, int(ev.pos), ev.unit)
				if spot == -1 or b.count(team) >= b.rules.unit_cap:
					b.log_line("增援未能抵达 · 无合法空位或已满编")
				else:
					b.spawn(ev.unit, team, spot, false)
			"weather":
				b.s.weather = ev.weather
			"win":
				b.finish(team, "事件目标达成")
			"funds", "heal", "charge":
				b.apply_effect(team, ev.kind, int(ev.value), "all")
		if not ev.text.is_empty():
			var note = {"side": team, "speaker": ev.speaker, "text": ev.text}
			for key in ["score_track", "cue"]:
				if ev.get(key, 0) > 0:
					note[key] = int(ev[key])
			if ev.kind == "choice":
				note.choices = [ev.answer_a, ev.answer_b]
				note.flags = [ev.flag_a, ev.flag_b]
			b.s.messages.append(note)
		if b.s.winner != -1:
			break


static func nearest_slot(b, pos: int, type: String) -> int:
	var best = -1
	var value = 100000
	for p in b.map.tiles.size():
		if b.at(p) or b.cost(type, p) == 0:
			continue
		var d = b.grid.distance(pos, p)
		if d < value:
			best = p
			value = d
		if d == 0:
			break
	return best
