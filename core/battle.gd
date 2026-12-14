extends RefCounted
## Deterministic two-side simulation. No nodes, timers, input, rendering, or AI here.
const Catalog = preload("res://core/catalog.gd")
const Grid = preload("res://core/grid.gd")
const Campaign = preload("res://core/campaign.gd")
const Assignment = preload("res://core/assignment.gd")
const Events = preload("res://core/events.gd")
const TEAMS = ["湛蓝", "朱红"]
var pack: Dictionary
var map: Dictionary
var rules: Dictionary
var grid
var s: Dictionary
var occupied = {}
var by_id = {}
var last = {}
var history = []
var course = {}
var stage = {}
var mission = {}
var beacon = -1
var _paths = {}
var field = preload("res://core/field_events.gd").new()
# Rebuilt during replay. Newly built and disembarking squads cannot be refreshed.
var _spent = {}


func _configure(content: Dictionary, map_key: String):
	pack = content
	if has_meta("saved_content"):
		remove_meta("saved_content")
	map = pack.maps[map_key]
	rules = pack.rules.duplicate()
	rules.merge(map.overrides, true)
	grid = Grid.new(int(map.w), int(map.h))
	field.configure(self)
	occupied.clear()
	by_id.clear()
	_paths.clear()
	_spent.clear()
	last = {}
	history.clear()


func begin(content: Dictionary, map_key: String, commanders: Array, mode = 0, difficulty = 1, run = {}):
	_configure(content, map_key)
	course = run.duplicate(true)
	stage = pack.campaigns[course.id].stages[map_key] if course else {}
	mission = stage.get("mission", {})
	beacon = Assignment.target(mission, map)
	s = {
		"arena": map_key,
		"leaders": commanders.duplicate(),
		"mode": mode,
		"difficulty": difficulty,
		"turn": 0,
		"day": 1,
		"next_id": 1,
		"winner": -1,
		"reason": "",
		"weather": map.weather,
		"money": [int(rules.start), int(rules.start)],
		"energy": [int(rules.charge), int(rules.charge)],
		"score": [0, 0],
		"kills": [0, 0],
		"built": [0, 0],
		"captured": [0, 0],
		"used": [0, 0],
		"units": [],
		"owners": map.owners.map(func(n): return int(n)),
		"fired": [],
		"flags": [],
		"messages": [],
		"log": [],
		"buffs": [],
		"cast": false,
		"actions": 0
	}
	for u in map.units:
		spawn(u.type, int(u.side), int(u.pos), false)
	if course:
		Campaign.briefing(self)
	Events.dispatch(self, "start", 0)
	_start_turn()


func bot_turn() -> bool:
	return cpu_side(s.turn)


func cpu_side(team: int) -> bool:
	return s.mode == 2 or (s.mode == 0 and team == 1)


func tile(p: int) -> Dictionary:
	return pack.terrain[map.tiles[p]]


func at(p: int) -> Dictionary:
	return occupied.get(p, {})


func unit(uid: int) -> Dictionary:
	return by_id.get(uid, {})


func definition(u: Dictionary) -> Dictionary:
	return pack.units[u.type]


func team_name(side: int) -> String:
	if pack.get("edition") != "vanguard" or not Catalog.Edition.enabled:
		return TEAMS[side]
	var nations = Catalog.Edition.pair(leader(0), leader(1))
	return Catalog.Edition.label(nations[side], true)


func leader(team: int) -> Dictionary:
	return pack.commanders[s.leaders[team]]


func skill(team: int, upper = false) -> Dictionary:
	var c = leader(team)
	return pack.skills.get(c.get("super_skill", "") if upper else c.skill, {})


func count(side: int) -> int:
	var total = 0
	for u in s.units:
		if u.side == side:
			total += 1 + u.get("cargo", []).size()
	return total


func ready(side: int) -> Array:
	return s.units.filter(func(u): return u.side == side and not u.done)


func spawn(type: String, side: int, p: int, done: bool) -> Dictionary:
	var u = {"id": s.next_id, "type": type, "pos": p, "side": side, "hp": 100, "done": done, "progress": 0}
	s.next_id += 1
	s.units.append(u)
	occupied[p] = u
	by_id[u.id] = u
	_paths.clear()
	return u


func cost(type: String, p: int) -> int:
	return Catalog.walk_cost(pack.units[type], tile(p))


func _step_cost(p: int, u: Dictionary) -> int:
	if occupied.has(p) and at(p).side != u.side:
		return 0
	return move_cost(u.type, u.side, p)


func move_cost(type: String, team: int, p: int) -> int:
	var n = cost(type, p)
	if n > 1 and bonus(team, "march", pack.units[type].armor) > 0:
		return 1
	return n


func bonus(team: int, stat: String, armor: String) -> int:
	var n = 0
	var officer = leader(team)
	if (
		officer.stat == stat
		and (stat in ["income", "battery"] or officer.filter == "all" or officer.filter == armor)
	):
		n += int(officer.bonus)
	for mod in s.buffs:
		if mod.side == team and mod.kind == stat and (mod.filter == "all" or mod.filter == armor):
			n += int(mod.value)
	return n


func speed(u: Dictionary) -> int:
	var d = definition(u)
	var weather = climate()
	var weather_loss = (weather == "rain" and d.domain == "land") or (weather == "wind" and d.domain == "sky")
	return clampi(int(d.speed) + bonus(u.side, "speed", d.armor) - int(weather_loss), 1, 24)


func reach(u: Dictionary) -> int:
	var d = definition(u)
	return int(d.max) if d.min <= 1 else clampi(d.max + bonus(u.side, "reach", d.armor), d.min, 16)


func product_domain(p: int) -> String:
	var site = tile(p)
	if s.owners[p] == s.turn and site.sprite == "city" and bonus(s.turn, "market", "all") > 0:
		return "land"
	return site.produce


func climate() -> String:
	for i in range(s.buffs.size() - 1, -1, -1):
		if s.buffs[i].kind == "snow":
			return "snow"
		if s.buffs[i].kind == "rainfall":
			return "rain"
	return s.weather


func price(type: String, team: int) -> int:
	var d = pack.units[type]
	var discount = clampi(bonus(team, "rebate", d.armor), -100, 90)
	return maxi(1, roundi(d.price * (100 - discount) * 0.01))


func paths(u: Dictionary) -> Dictionary:
	if not _paths.has(u.id):
		_paths[u.id] = grid.explore(u.pos, speed(u), _step_cost.bind(u), occupied)
	return _paths[u.id]


func income(team: int) -> int:
	var n = 0
	for p in s.owners.size():
		if s.owners[p] == team:
			n += int(tile(p).income)
	return maxi(0, roundi(n * float(rules.income) / 100.0 * (100 + bonus(team, "income", "all")) / 100.0))


func facilities(team: int, role = "") -> int:
	var n = 0
	for p in s.owners.size():
		if s.owners[p] == team and (role == "" or tile(p).role == role):
			n += 1
	return n


func base_damage(source_type: String, target_type: String) -> float:
	return Catalog.Pairs.base(pack.units[source_type], target_type, pack.units[target_type])


func armed(source_type: String) -> bool:
	for target_type in pack.units:
		if base_damage(source_type, target_type) > 0:
			return true
	return false


func can_hit(u: Dictionary, origin: int, target: Dictionary, target_pos: int) -> bool:
	var d = definition(u)
	var dist = grid.distance(origin, target_pos)
	return (
		u.side != target.side
		and base_damage(u.type, target.type) > 0
		and dist >= d.min
		and dist <= reach(u)
		and (
			not target.get("submerged", false) or d.get("sonar", false) or bonus(u.side, "sonar", d.armor) > 0
		)
		and (origin == u.pos or d.mobile)
	)


func ground_cover(target: Dictionary, spot: int) -> int:
	if definition(target).domain == "sky":
		return 0
	var cover = int(tile(spot).defense)
	if rules.get("scaled_cover", false):
		cover = roundi(cover * ceili(target.hp / 10.0) / 10.0)
	return cover


## Deterministic for an order, including a move before the strike.
## Preview, computer decisions and a saved journal all resolve the same roll.
func _tactical_power(a, target, source_pos, counter):
	var row = definition(a)
	var power = bonus(a.side, "power", row.armor)
	var luck = bonus(a.side, "luck", row.armor)
	if luck > 0:
		var roll = (
			(s.day * 7187 + int(a.get("id", 0)) * 1567 + int(target.get("id", 0)) * 347 + int(counter) * 13)
			% 65521
		)
		power += posmod(roll * roll + 53 * roll, luck + 1)
	var factor = bonus(a.side, "cover", row.armor)
	if factor != 0 and row.domain != "sky":
		var from = source_pos if source_pos >= 0 else a.pos
		power += int(tile(from).defense) * factor
	return power


func damage(
	a: Dictionary, b: Dictionary, hp: int, spot: int, counter = false, report = null, source_pos = -1
) -> int:
	var src = definition(a)
	var dst = definition(b)
	var base = base_damage(a.type, b.type)
	if base <= 0 or hp <= 0 or b.hp <= 0:
		return 0
	var boost = clampi(100 + _tactical_power(a, b, source_pos, counter), 0, 400)
	var cover = ground_cover(b, spot)
	var guard = clampi(int(dst.defense) + cover + bonus(b.side, "defense", dst.armor), -80, 90)
	var mult = (
		clampi(int(rules.counter) + bonus(a.side, "reply", src.armor), 0, 400) / 100.0
		if counter and rules.counter > 0
		else (0.0 if counter else 1.0)
	)
	var strength = ceili(hp / 10.0) * 0.1 if rules.get("hp_steps", false) else (0.4 + 0.006 * hp)
	var raw = base * strength * boost * 0.01 * (100 - guard) * 0.01 * mult
	var amount = 0 if mult <= 0 or boost <= 0 else clampi(roundi(raw), 1, int(b.hp))
	if report is Array:
		report.append(
			{
				"side": a.side,
				"base": base,
				"hp": hp,
				"strength": strength,
				"boost": boost,
				"armor": int(dst.defense),
				"cover": cover,
				"defense_bonus": bonus(b.side, "defense", dst.armor),
				"guard": guard,
				"mult": mult,
				"raw": raw,
				"amount": amount,
				"cap": b.hp
			}
		)
	return amount


func forecast(a: Dictionary, dest: int, b: Dictionary, report = null) -> Dictionary:
	if not can_hit(a, dest, b, b.pos):
		return {"hit": 0, "back": 0}
	var hit = damage(a, b, a.hp, b.pos, false, report, dest)
	var back = 0
	var allow_reply = not rules.get("adjacent_reply", false) or grid.distance(dest, b.pos) == 1
	if hit < b.hp and allow_reply and can_hit(b, b.pos, a, dest):
		back = damage(b, a, b.hp - hit, dest, true, report, b.pos)
	return {"hit": hit, "back": back}


func capture_points(u: Dictionary) -> int:
	var d = definition(u)
	if d.capture <= 0:
		return 0
	var boost = bonus(u.side, "capture", d.armor)
	if pack.get("edition") == "vanguard" and boost >= 200:
		return 100
	return maxi(0, ceili((d.capture + boost) * float(u.hp) / 100.0))


func can_claim(u: Dictionary, p: int) -> bool:
	return tile(p).capture > 0 and s.owners[p] != u.side and capture_points(u) > 0


func can_cast(upper = false) -> bool:
	var power = skill(s.turn, upper)
	return not power.is_empty() and not s.cast and s.energy[s.turn] >= power.cost and s.winner == -1


func can_refresh(u: Dictionary, filter: String) -> bool:
	return u.done and _spent.has(u.id) and (filter == "all" or definition(u).armor == filter)


func product_list(p: int, affordable = false) -> Array:
	var list = []
	if (
		p < 0
		or p >= map.tiles.size()
		or s.winner != -1
		or s.owners[p] != s.turn
		or occupied.has(p)
		or not rules.recruit
		or count(s.turn) >= rules.unit_cap
	):
		return list
	var category = product_domain(p)
	var pool = stage.get(Campaign.POOLS[s.turn], [])
	for key in pack.units:
		if pool and not key in pool:
			continue
		var d = pack.units[key]
		if (
			d.domain == category
			and cost(key, p) > 0
			and (not affordable or price(key, s.turn) <= s.money[s.turn])
		):
			list.append(key)
	list.sort_custom(func(a, b): return price(a, s.turn) < price(b, s.turn))
	return list


## Enumerate legal unit orders for a tentative destination. No mutation until execute().
func orders(u: Dictionary, p: int) -> Array:
	var result = []
	if s.winner != -1 or u.is_empty() or u.done or u.side != s.turn or not paths(u).has(p):
		return result
	if can_claim(u, p):
		result.append({"kind": "claim", "id": u.id, "dest": p})
	var d = definition(u)
	# For close-range orders only neighbouring occupants can be affected.
	var candidates = s.units
	if reach(u) == 1 or (not d.mobile and p != u.pos):
		candidates = []
		if d.heal > 0 or d.mobile or p == u.pos:
			for q in grid.adjacent[p]:
				if occupied.has(q):
					candidates.append(occupied[q])
			if candidates.size() > 1:
				candidates.sort_custom(func(a, b): return a.id < b.id)
	for t in candidates:
		if can_hit(u, p, t, t.pos):
			result.append({"kind": "strike", "id": u.id, "dest": p, "target": t.id})
		elif t.side == u.side and u.id != t.id and d.heal > 0 and t.hp < 100 and grid.distance(t.pos, p) == 1:
			result.append({"kind": "assist", "id": u.id, "dest": p, "target": t.id})
	if d.get("berths", 0) > 0:
		_transport_orders(u, p, result)
	if d.get("dive", false) and tile(p).cost.hull > 0:
		result.append({"kind": "dive", "id": u.id, "dest": p})
	result.append({"kind": "hold", "id": u.id, "dest": p})
	return result


## Only carriers act. A loaded squad is absent from board occupancy, not from the force limit.
func can_carry(carrier: Dictionary, passenger: Dictionary) -> bool:
	if passenger.is_empty() or passenger.side != carrier.side or passenger.id == carrier.id:
		return false
	var c = definition(carrier)
	var t = definition(passenger)
	return (
		carrier.get("cargo", []).size() < c.get("berths", 0)
		and t.domain == "land"
		and t.get("berths", 0) == 0
		and (t.armor == "soft" or (t.armor == "heavy" and c.get("freight", false)))
	)


func _transport_orders(u: Dictionary, p: int, result: Array):
	var cargo = u.get("cargo", [])
	for q in grid.adjacent[p]:
		var neighbour = at(q)
		if can_carry(u, neighbour):
			result.append({"kind": "board", "id": u.id, "dest": p, "target": neighbour.id})
		if neighbour and q != u.pos:
			continue
		for man in cargo:
			if cost(man.type, q) > 0:
				result.append({"kind": "land", "id": u.id, "dest": p, "target": man.id, "drop": q})


func _transport(u: Dictionary, cmd: Dictionary, event: Dictionary):
	if cmd.kind == "board":
		var passenger = unit(cmd.target)
		occupied.erase(passenger.pos)
		by_id.erase(passenger.id)
		s.units.erase(passenger)
		_spent.erase(passenger.id)
		passenger.progress = 0
		passenger.done = true
		passenger.erase("submerged")
		event.target = passenger.duplicate()
		if not u.has("cargo"):
			u.cargo = []
		passenger.pos = -1
		u.cargo.append(passenger)
		event.effect = "搭载 " + definition(passenger).name
	else:
		for i in u.cargo.size():
			if u.cargo[i].id != cmd.target:
				continue
			var passenger = u.cargo.pop_at(i)
			passenger.pos = cmd.drop
			passenger.done = true
			occupied[passenger.pos] = passenger
			by_id[passenger.id] = passenger
			s.units.append(passenger)
			event.target = passenger.duplicate()
			event.effect = "部署 " + definition(passenger).name
			if u.cargo.is_empty():
				u.erase("cargo")
			Events.dispatch(self, "enter", passenger.side, passenger.pos)
			break
	log_line(team_name(u.side) + " · " + event.effect)


func log_line(line: String):
	s.log.append(line)
	if s.log.size() > 40:
		s.log.pop_front()


func next_map() -> String:
	if s.winner < 0:
		return ""
	if course:
		return Campaign.destination(stage, s.winner, s.flags)
	return map.get("routes", {}).get(["blue", "red", "draw"][s.winner], "")


func answer(index: int) -> bool:
	if s.messages.is_empty() or not s.messages[0].has("choices") or index not in [0, 1]:
		return false
	var note = s.messages.pop_front()
	var token = note.flags[index]
	s.flags.append(token)
	log_line("选择 · " + note.choices[index])
	history.append({"kind": "choice", "target": index})
	Events.dispatch(self, "decision", int(note.side), token)
	return true


func execute(cmd: Dictionary) -> bool:
	if s.winner != -1 or not s.messages.is_empty():
		return false
	var team = s.turn
	var kind = cmd.get("kind", "")
	var event = {"kind": kind, "side": team, "dest": -1, "route": [], "effect": "", "delta": 0, "back": 0}
	match kind:
		"end":
			field.end_turn(self, event)
			_finish_turn()
		"cast", "super":
			if not can_cast(kind == "super"):
				return false
			_cast(team, kind == "super")
			if s.has("impact"):
				event.impact = s.impact
			event.effect = skill(team, kind == "super").name
		"build":
			if (
				not Catalog.number(cmd.get("dest"), 0, map.tiles.size() - 1)
				or not cmd.get("type") in product_list(int(cmd.dest), true)
			):
				return false
			var d = pack.units[cmd.type]
			s.money[team] -= price(cmd.type, team)
			spawn(cmd.type, team, int(cmd.dest), true)
			s.built[team] += 1
			event.dest = int(cmd.dest)
			event.effect = "增编 " + d.name
			log_line(team_name(team) + " · " + event.effect)
		"hold", "claim", "assist", "strike", "board", "land", "dive":
			if (
				not Catalog.number(cmd.get("id"), 1, s.next_id - 1)
				or not Catalog.number(cmd.get("dest"), 0, map.tiles.size() - 1)
			):
				return false
			var u = unit(int(cmd.id))
			var p = int(cmd.dest)
			if not cmd in orders(u, p):
				return false
			event.dest = p
			event.route = paths(u)[p].duplicate()
			event.actor = u.duplicate(true)
			if u.pos != p:
				occupied.erase(u.pos)
				u.progress = 0
				u.pos = p
				occupied[p] = u
			u.done = true
			_spent[u.id] = true
			match kind:
				"board", "land":
					_transport(u, cmd, event)
				"dive":
					u.submerged = true
					event.effect = "潜航"
					log_line(team_name(team) + " · " + definition(u).name + " 潜航")
				"claim":
					_claim(u, event)
				"assist":
					var ally = unit(cmd.target)
					var recovered = mini(int(definition(u).heal), 100 - ally.hp)
					ally.hp += recovered
					event.target = ally.duplicate()
					event.delta = recovered
					event.effect = "修复 +%s" % recovered
					log_line(team_name(team) + " · " + event.effect)
				"strike":
					_resolve_strike(u, unit(cmd.target), event)
				"hold":
					event.effect = "待命"
			if by_id.has(u.id) and event.route.size() > 1:
				Events.dispatch(self, "enter", team, p)
			_check_rout()
			if mission:
				Assignment.after_order(self, cmd)
		_:
			return false
	last = event
	history.append(cmd.duplicate())
	s.actions += 1
	_paths.clear()
	return true


func _claim(u: Dictionary, event: Dictionary):
	var p = u.pos
	var tile_here = tile(p)
	u.progress += capture_points(u)
	var left = int(tile_here.capture) - u.progress
	if left > 0:
		event.effect = "占领还需 %d" % left
	else:
		var old = s.owners[p]
		s.owners[p] = u.side
		u.progress = 0
		s.captured[u.side] += 1
		field.capture(self, event, p, u.side)
		event.effect = "夺取 " + tile_here.name
		if tile_here.role == "hq" and rules.hq and old == 1 - u.side:
			finish(u.side, "夺取对方总部" if pack.get("edition") == "vanguard" else "夺取对方主灯塔")
		Events.dispatch(self, "capture", u.side, p)
	log_line(team_name(u.side) + " · " + event.effect)


func _resolve_strike(a: Dictionary, b: Dictionary, event: Dictionary):
	var f = forecast(a, a.pos, b)
	event.target = b.duplicate()
	event.delta = -f.hit
	event.back = f.back
	event.effect = "−%s" % f.hit
	b.hp -= f.hit
	a.hp -= f.back
	for side in 2:
		var dealt = f.hit if side == a.side else f.back
		var lost = f.back if side == a.side else f.hit
		apply_effect(side, "charge", ceili(dealt * 0.13 + lost * 0.19), "all")
	log_line(
		"%s %s → %s   −%d / −%d" % [team_name(a.side), definition(a).name, definition(b).name, f.hit, f.back]
	)
	for fallen in [a, b]:
		if fallen.hp <= 0:
			s.units.erase(fallen)
			by_id.erase(fallen.id)
			occupied.erase(fallen.pos)
			s.kills[1 - fallen.side] += 1 + fallen.get("cargo", []).size()
			Events.dispatch(self, "destroy", 1 - fallen.side, fallen.pos)


func _muster(team, value):
	var type = "scout" if value == 1 else "ranger"
	var pool = stage.get(Campaign.POOLS[team], [])
	if not type in pack.units or (pool and not type in pool):
		return
	for p in s.owners.size():
		if count(team) >= rules.unit_cap:
			return
		if s.owners[p] != team or tile(p).sprite != "city" or occupied.has(p) or cost(type, p) <= 0:
			continue
		var reserve = spawn(type, team, p, true)
		reserve.hp = 90


func _meteor(team, value):
	# Compare economic value in a radius of two. Ties always use the first cell.
	var weights = {}
	for u in s.units:
		if u.side != team:
			continue
		var worth = int(definition(u).price) * mini(value, u.hp - 1)
		for y in range(maxi(0, int(u.pos / grid.w) - 2), mini(grid.h, int(u.pos / grid.w) + 3)):
			for x in range(maxi(0, u.pos % grid.w - 2), mini(grid.w, u.pos % grid.w + 3)):
				var p = y * grid.w + x
				if grid.distance(p, u.pos) <= 2:
					weights[p] = weights.get(p, 0) + worth
	var center = -1
	for p in weights:
		if center < 0 or weights[p] > weights[center] or (weights[p] == weights[center] and p < center):
			center = p
	if center < 0:
		return
	for u in s.units:
		if u.side == team and grid.distance(center, u.pos) <= 2:
			u.hp = maxi(1, u.hp - value)
	s.impact = center


func apply_effect(team: int, kind: String, value: int, filter: String):
	match kind:
		"muster":
			_muster(team, value)
		"meteor_blast":
			_meteor(team, value)
		"interest":
			s.money[team] = clampi(s.money[team] + roundi(s.money[team] * value * 0.01), 0, 99999999)
		"savings":
			var increase = clampi(int(s.money[team] / 1000) * value, 0, 100)
			s.buffs.append(
				{"caster": s.turn, "side": team, "kind": "power", "value": increase, "filter": filter}
			)
		"refresh":
			var chosen = s.units.filter(func(u): return u.side == team and can_refresh(u, filter))
			chosen.sort_custom(func(a, b): return a.id < b.id)
			for u in chosen.slice(0, value):
				u.done = false
				u.erase("submerged")
				_spent.erase(u.id)
		"heal":
			for carrier in s.units:
				if carrier.side != team:
					continue
				for u in [carrier] + carrier.get("cargo", []):
					if filter == "all" or definition(u).armor == filter:
						u.hp = clampi(u.hp + value, 1, 100)
		"charge":
			s.energy[team] = clampi(s.energy[team] + value, 0, 100)
		"funds":
			s.money[team] = clampi(s.money[team] + value, 0, 99999999)
		_:
			s.buffs.append({"caster": s.turn, "side": team, "kind": kind, "value": value, "filter": filter})
	_paths.clear()


func _cast(team: int, upper: bool):
	var power = skill(team, upper)
	s.energy[team] -= int(power.cost)
	s.cast = true
	s.used[team] += 1
	for effect in power.effects:
		var target = team if effect.target == "self" else 1 - team
		apply_effect(target, effect.kind, int(effect.value), effect.filter)
	log_line(leader(team).name + " · " + power.name)
	Events.dispatch(self, "funds", team)


func _check_rout():
	if not rules.rout:
		return
	for side in 2:
		if count(side) == 0:
			finish(1 - side, "对方单位全部退场")


func _start_turn():
	if s.winner != -1:
		return
	var team = s.turn
	field.forecast(self)
	s.cast = false
	_spent.clear()
	s.erase("impact")
	# A one-turn bonus lasts until the caster is active again, including enemy response.
	s.buffs = s.buffs.filter(func(b): return b.caster != team)
	if s.day > 1:
		apply_effect(team, "funds", income(team), "all")
		apply_effect(team, "charge", maxi(0, int(rules.per_turn) + bonus(team, "battery", "all")), "all")
	for u in s.units:
		if u.side != team:
			continue
		u.done = false
		u.erase("submerged")
		if s.owners[u.pos] == team:
			u.hp = mini(100, u.hp + maxi(0, int(rules.repair) + bonus(team, "repair", definition(u).armor)))
	log_line("第 %d 天 · %s行动" % [s.day, team_name(team)])
	Events.dispatch(self, "day", team)
	Events.dispatch(self, "funds", team)
	_paths.clear()


func _finish_turn():
	var team = s.turn
	s.score[team] += facilities(team, "relay")
	Events.dispatch(self, "signal", team)
	if rules.goal > 0 and s.score[team] >= rules.goal:
		finish(team, "信号目标达成")
	if s.winner != -1:
		return
	if team == 1 and mission:
		Assignment.close_day(self)
		if s.winner != -1:
			return
	if team == 1 and s.day >= rules.days:
		var a = value(0)
		var b = value(1)
		finish(2 if a == b else int(b > a), "到达天数上限 · %d 比 %d" % [a, b])
		return
	s.turn = 1 - team
	if s.turn == 0:
		s.day += 1
	_start_turn()


func value(side: int) -> int:
	var total = facilities(side) * 1500 + s.score[side] * 800
	for u in s.units:
		if u.side == side:
			total += roundi(definition(u).price * u.hp / 100.0)
			for passenger in u.get("cargo", []):
				total += roundi(definition(passenger).price * passenger.hp / 100.0)
	return total


func finish(side: int, why: String):
	if s.winner != -1:
		return
	s.winner = side
	s.reason = why
	log_line(why)
