extends RefCounted
## Planner is side-effect free. It can only return orders accepted by Battle.execute.
## The three profiles differ in planning, never in resources or combat rules.
var fields = {}
var threats = {}
var targets = []
var sites = []
var b
var side: int
var level: int
var attack_weight = 1.0
var occupy_weight = 1.0
var caution_weight = 1.0
var support_weight = 1.0

var _active = []
var _threat_index = -1
var _unit_index = 0
var _best_score = -INF
var _best_order = {}
var _action_number = -1


func choose(battle) -> Dictionary:
	# Synchronous simulation runs exactly the same planner with no time slicing.
	_action_number = -1
	return plan_step(battle, 0)


func _configure(battle):
	b = battle
	side = b.s.turn
	level = b.s.difficulty
	var officer = b.leader(side)
	attack_weight = officer.get("attack", 100) / 100.0
	occupy_weight = officer.get("occupy", 100) / 100.0
	caution_weight = officer.get("caution", 100) / 100.0
	support_weight = officer.get("support", 100) / 100.0


## Null means more planning is needed. Ties are independent of the frame budget.
func plan_step(battle, budget_us = 5000):
	var started = Time.get_ticks_usec()
	if battle.s.winner != -1 or not battle.s.messages.is_empty():
		return {}
	if b != battle or _action_number != battle.s.actions:
		_configure(battle)
		_active = b.ready(side)
		var cast = _power_order()
		if cast:
			return cast
		if _active.is_empty():
			return _recruit()
		_prepare()
		_action_number = b.s.actions
		_threat_index = 0
		_unit_index = 0
		_best_order = {}
		_best_score = -INF
	while _threat_index < targets.size():
		if level > 0:
			_project_threat(targets[_threat_index])
		_threat_index += 1
		if budget_us > 0 and Time.get_ticks_usec() - started >= budget_us:
			return null
	while _unit_index < _active.size():
		var choice = _unit_choice(_active[_unit_index])
		_unit_index += 1
		if choice.score > _best_score:
			_best_score = choice.score
			_best_order = choice.order
		if budget_us > 0 and Time.get_ticks_usec() - started >= budget_us:
			return null
	_action_number = -1
	return _best_order if _best_order else _recruit()


func choose_reply(battle) -> int:
	if battle.s.messages.is_empty() or not battle.s.messages[0].has("choices"):
		return -1
	var event = battle.s.messages[0]
	var team = event.side
	var desire = [0.0, 0.0]
	var officer = battle.leader(team)
	for ev in battle.map.events:
		if ev.trigger != "decision" or ev.get("needs", "") not in event.flags:
			continue
		var option = event.flags.find(ev.needs)
		var sign_value = 1 if ev.side == team else -1
		var points = 0.0
		match ev.kind:
			"win":
				points = 1000000
			"funds":
				points = ev.value
			"spawn":
				points = battle.pack.units[ev.unit].price
			"heal":
				for u in battle.s.units:
					if u.side == ev.side:
						points += minf(100 - u.hp, ev.value) * officer.get("support", 100) * 0.06
			"charge":
				var available = battle.s.energy[int(ev.side)]
				var cost = battle.skill(int(ev.side)).cost
				points = (clampf(available + ev.value, 0, 100) - available) * 24
				if available < cost and available + ev.value >= cost:
					points += 1200 * officer.get("attack", 100) / 100.0
		desire[option] += points * sign_value
	if desire[0] == desire[1]:
		return (battle.s.day + battle.s.fired.size() + team) % 2
	return int(desire[1] > desire[0])


## Save for the upper tier when it is close. Refresh powers wait until someone has acted.
func _power_order() -> Dictionary:
	if b.s.cast:
		return {}
	if level == 0 and b.s.day % 2 != 0 and b.s.energy[side] < 100:
		return {}
	var high = b.skill(side, true)
	if high and b.can_cast(true):
		if _useful(high):
			return {"kind": "super"}
		for e in high.effects:
			if (
				e.kind == "refresh"
				and _active.any(func(u): return e.filter == "all" or b.definition(u).armor == e.filter)
			):
				return {}
	if not b.can_cast() or not _useful(b.skill(side)):
		return {}
	if high and not b.can_cast(true) and b.s.day < b.rules.days:
		var gap = high.cost - b.s.energy[side]
		if gap <= b.rules.per_turn + level * 12 or (level == 2 and b.s.day % 2 == 1):
			return {}
	return {"kind": "cast"}


func _useful(power: Dictionary) -> bool:
	var benefit = false
	for e in power.effects:
		var team = side if e.target == "self" else 1 - side
		if e.kind == "refresh":
			var eligible = (
				b.s.units.filter(func(u): return u.side == side and b.can_refresh(u, e.filter)).size()
			)
			if (
				eligible < e.value
				and _active.any(func(u): return e.filter == "all" or b.definition(u).armor == e.filter)
			):
				return false
			benefit = benefit or eligible > 0
		elif e.kind == "funds" or e.kind == "rebate":
			benefit = benefit or b.rules.recruit
		elif e.kind == "charge":
			benefit = benefit or e.value > 0 or b.s.energy[team] > 0
		else:
			for u in b.s.units:
				if u.side != team or (e.filter != "all" and e.filter != b.definition(u).armor):
					continue
				if e.kind == "heal" and e.value > 0 and u.hp > 85:
					continue
				if e.kind == "reach" and b.definition(u).min == 1:
					continue
				if e.kind == "capture" and b.definition(u).capture == 0:
					continue
				if e.kind in ["speed", "march", "power"] and team == side and u.done:
					continue
				benefit = true
				break
	return benefit


func _prepare():
	fields.clear()
	threats.clear()
	targets.clear()
	sites.clear()
	for p in b.s.owners.size():
		if b.s.owners[p] != side and b.tile(p).capture > 0:
			sites.append(p)
	for u in b.s.units:
		if u.side == side:
			continue
		targets.append(u)


func _project_threat(u):
	var d = b.definition(u)
	# Threat projection respects movement cost, occupied routes and stationary range.
	var reach = b.reach(u)
	var from = b.paths(u).keys() if level == 2 and d.mobile else [u.pos]
	var seen = {}
	for origin in from:
		for dy in range(-reach, reach + 1):
			var y = int(origin / b.grid.w) + dy
			if y < 0 or y >= b.grid.h:
				continue
			var span = reach - absi(dy)
			for dx in range(-span, span + 1):
				var x = origin % b.grid.w + dx
				if x < 0 or x >= b.grid.w or absi(dx) + absi(dy) < d.min:
					continue
				var p = x + y * b.grid.w
				if seen.has(p):
					continue
				seen[p] = true
				if not threats.has(p):
					threats[p] = []
				threats[p].append(u)


func _tax(p: int, type: String) -> int:
	return b.move_cost(type, side, p)


func _goals(u: Dictionary) -> Array:
	var def = b.definition(u)
	var reach = b.reach(u)
	var key = u.type if not u.has("cargo") else u.id
	if fields.has(key):
		return fields[key]
	var goals = []
	var hq = []
	var signals = []
	var places = []
	var enemies = []
	var friends = []
	if b.beacon >= 0 and b.cost(u.type, b.beacon) > 0:
		if side == 1 or b.mission.kind == "reach" or def.capture > 0:
			goals.append([[b.beacon], 64.0 if side == 0 else 41.0])
	if def.capture > 0:
		for p in sites:
			if b.cost(u.type, p) == 0:
				continue
			if b.tile(p).role == "hq" and b.s.owners[p] != -1 and b.rules.hq:
				hq.append(p)
			elif b.tile(p).role == "relay" and b.rules.goal > 0:
				signals.append(p)
			else:
				places.append(p)
	if hq:
		goals.append([hq, 22.0])
	if signals:
		goals.append([signals, 18.0])
	if places:
		goals.append([places, 6.0])
	if u.has("cargo"):
		# Work backwards from landable squares. On a coast the carrier cannot enter the goal itself.
		var landings = []
		for g in sites:
			if b.cost(u.cargo[0].type, g) <= 0:
				continue
			for q in b.grid.adjacent[g]:
				if b.cost(u.type, q) > 0:
					landings.append(q)
		if not landings and (sites or targets):
			var near = 1000
			for p in b.s.owners.size():
				if b.cost(u.type, p) == 0:
					continue
				for q in b.grid.adjacent[p]:
					if b.cost(u.cargo[0].type, q) == 0:
						continue
					var dist = _landing_distance(q)
					if dist < near:
						near = dist
						landings.clear()
					if dist == near:
						landings.append(p)
		if landings:
			goals.append([landings, 45.0])
	for t in targets:
		if (
			(
				t.get("submerged", false)
				and not def.get("sonar", false)
				and b.bonus(u.side, "sonar", def.armor) <= 0
			)
			or b.base_damage(u.type, t.type) <= 0
		):
			continue
		var occupied_goal = b.tile(t.pos).role == "hq" and b.s.owners[t.pos] == side
		var options = []
		for dy in range(-reach, reach + 1):
			var y = int(t.pos / b.grid.w) + dy
			if y < 0 or y >= b.grid.h:
				continue
			var span = reach - absi(dy)
			for dx in range(-span, span + 1):
				var x = t.pos % b.grid.w + dx
				if x < 0 or x >= b.grid.w or absi(dx) + absi(dy) < def.min:
					continue
				var p = x + y * b.grid.w
				if b.cost(u.type, p) > 0:
					options.append(p)
		if occupied_goal:
			goals.append([options, 36.0])
		enemies.append_array(options)
	if enemies:
		goals.append([enemies, 0.0])
	if def.heal > 0:
		for ally in b.s.units:
			if ally.side != side or ally.hp >= 100:
				continue
			for n in b.grid.adjacent[ally.pos]:
				if b.cost(u.type, n) > 0:
					friends.append(n)
		if friends:
			goals.append([friends, 16.0])
	var maps = []
	for option in goals:
		maps.append([b.grid.distances(option[0], _tax.bind(u.type)), option[1]])
	fields[key] = maps
	return maps


func _potential(maps: Array, p: int) -> float:
	var v = -500.0
	for f in maps:
		if f[0].has(p):
			v = maxf(v, f[1] - float(f[0][p]) * 2.8)
	return v


func _site_distance(p: int) -> int:
	var dist = 100
	for q in sites:
		dist = mini(dist, b.grid.distance(p, q))
	return dist


## After the last facility changes hands, unload near the opposing line instead of riding forever.
func _landing_distance(p: int) -> int:
	if sites:
		return _site_distance(p)
	var dist = 100
	for enemy in targets:
		dist = mini(dist, b.grid.distance(p, enemy.pos))
	return dist


func _unit_choice(u: Dictionary) -> Dictionary:
	var maps = _goals(u)
	var start = _potential(maps, u.pos)
	var leader_task = b.tile(u.pos).role == "hq" and b.s.owners[u.pos] == side
	var best = {"score": -INF, "order": {}}
	var def = b.definition(u)
	for p in b.paths(u):
		var delta = _potential(maps, p) - start
		var positioning = clampf(delta, -35, 35)
		if b.s.owners[p] == side and b.product_domain(p) != "":
			positioning -= 8
		if p == u.pos and not leader_task:
			positioning += 0.3
		if b.s.owners[p] == side and u.hp < 70:
			positioning += minf(6, b.rules.repair * 0.28)
		if def.domain != "sky":
			positioning += float(b.tile(p).defense) * 0.08
		var risk = float(b.field.danger.get(p, 0)) * .24
		for opponent in threats.get(p, []):
			risk += b.damage(opponent, u, opponent.hp, p) * 0.10
		positioning -= caution_weight * minf(risk, 5.0 if level == 1 else 9.0)
		for cmd in b.orders(u, p):
			var v = positioning
			match cmd.kind:
				"claim":
					var t = b.tile(p)
					v += occupy_weight * (37 + float(t.income) / 95.0)
					if u.progress > 0 and p == u.pos:
						v += 22
					if t.role == "hq" and b.rules.hq and b.s.owners[p] == 1 - side:
						v += 240
					if t.role == "relay" and b.rules.goal > 0:
						v += 63
					if t.produce != "":
						v += 14
					if (
						b.field.active
						and t.sprite in ["silo", "turret"]
						and p not in b.s.get("spent_silos", [])
					):
						v += 24
				"strike":
					var target = b.unit(cmd.target)
					var f = b.forecast(u, p, target)
					var reward = float(f.hit) * (0.64 + b.definition(target).price / 9000.0)
					var cost = float(f.back) * (0.24 + 0.14 * level + def.price / 15000.0)
					v += attack_weight * reward - caution_weight * cost
					if f.hit >= target.hp:
						v += 46
					if f.back >= u.hp:
						v -= 29
					if target.progress > 0:
						v += 30
					if b.tile(target.pos).role == "hq" and b.s.owners[target.pos] == side:
						v += 155
				"board":
					var rider = b.unit(cmd.target)
					if (
						not sites.is_empty()
						and not u.has("cargo")
						and rider.progress == 0
						and not b.can_claim(rider, rider.pos)
						and _site_distance(rider.pos) > 1
					):
						v += support_weight * (20.0 if def.domain != "land" else 10.0)
					else:
						v -= 35
				"land":
					var distance = _landing_distance(cmd.drop)
					var advance = _landing_distance(u.pos) - distance
					v += clampf(advance * 5, -18, 18) + 5
					if sites.is_empty():
						v += 32
					elif sites.has(cmd.drop):
						v += 60 * occupy_weight
					elif distance > 2 and advance <= 0:
						v -= 35
				"dive":
					v += minf(risk, 8) * caution_weight + (2.0 if u.hp < 52 else -0.5)
				"assist":
					v += support_weight * (minf(def.heal, 100 - b.unit(cmd.target).hp) * 1.3 + 9)
			if b.beacon >= 0:
				if side == 0:
					if (
						b.mission.kind == "reach"
						and ((p == b.beacon and cmd.kind == "hold") or cmd.get("drop", -1) == b.beacon)
					):
						v += 10000
					elif b.mission.kind == "secure" and p == b.beacon and cmd.kind == "claim":
						v += 340
					elif b.mission.kind == "secure" and p == b.beacon and def.capture == 0:
						v -= 75
				elif b.mission.kind == "reach" and p == b.beacon:
					v += 32
				elif cmd.kind == "strike" and b.unit(cmd.target).pos == b.beacon:
					v += 125
			if level == 0:
				v += float((u.id * 73 + p * 11 + b.s.day * 41) % 31) * 0.4
			if v > best.score:
				best = {"score": v, "order": cmd}
	return best


func _recruit() -> Dictionary:
	if not b.rules.recruit or b.count(side) >= b.rules.unit_cap:
		return {"kind": "end"}
	var counts = {}
	var total = b.count(side)
	var can_capture = 0
	var opposite = []
	for u in b.s.units:
		if u.side == side:
			counts[u.type] = counts.get(u.type, 0) + 1
			if b.definition(u).capture > 0:
				can_capture += 1
		else:
			opposite.append(u)
	var best = {"kind": "end"}
	var best_value = -INF
	for p in b.s.owners.size():
		if b.s.owners[p] != side or b.product_domain(p) == "":
			continue
		var distance = 100
		for enemy in opposite:
			distance = mini(distance, b.grid.distance(p, enemy.pos))
		for type in b.product_list(p, true):
			var d = b.pack.units[type]
			var usefulness = 0.0
			for enemy in opposite:
				usefulness += b.base_damage(type, enemy.type)
			usefulness /= maxi(1, opposite.size())
			var val = usefulness + float(d.defense) * 0.6 + float(d.speed) * 2.0 + float(d.max) * 3.0
			if d.heal > 0:
				val += support_weight * minf(49, d.heal * 1.3)
			if d.capture > 0 and can_capture < maxi(2, ceili(total * 0.32)):
				val += occupy_weight * 55
			if d.capture > 0 and can_capture == 0:
				val += 110
			if d.domain == "sea" and level > 0:
				val -= 10
			val -= counts.get(type, 0) * 10.0 + minf(30, distance * 1.2)
			if level == 0:
				val = 100.0 - b.price(type, side) / 100.0 - counts.get(type, 0) * 10
			if val > best_value:
				best_value = val
				best = {"kind": "build", "type": type, "dest": p}
	return best
