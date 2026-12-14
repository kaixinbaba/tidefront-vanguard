extends RefCounted
## Optional scenario rules. Danger zones depend only on the day and terrain.
## A lobby preview, human turn and AI turn all see the same public information.
const RULES = {
	"cannon": [2, 15, "每 2 天影响两格内的队伍"],
	"laser": [3, 20, "每 3 天影响同列队伍"],
	"ray": [4, 30, "每 4 天影响同行、同列队伍"],
	"volcano": [3, 25, "每 3 天影响周围一格"],
	"turret": [1, 10, "占领方回合结束，影响两格内的对手"],
	"silo": [0, 30, "首次占领，影响价值最高的敌队及其相邻敌队"]
}
var schedule = []
var danger = {}
var field = []
var active = false


func configure(b):
	field.clear()
	schedule.clear()
	danger.clear()
	active = b.rules.get("field_events", false)
	if not active:
		return
	for i in b.map.tiles.size():
		var t = b.tile(i)
		if t.sprite in RULES:
			field.append(i)


func amount(t):
	return int(t.get("pulse", RULES[t.sprite][1]))


func label(b, p):
	var t = b.tile(p)
	if not active or t.sprite not in RULES:
		return ""
	if t.sprite == "silo" and p in b.s.get("spent_silos", []):
		return "此处的发射井已使用。"
	return RULES[t.sprite][2] + "，每队损失 %d 兵力，最低保留 1。" % amount(t)


func _zone(b, p, kind):
	var cells = []
	if kind in ["laser", "ray"]:
		for r in b.grid.h:
			cells.append(r * b.grid.w + p % b.grid.w)
		if kind == "ray":
			for x in b.grid.w:
				if x != p % b.grid.w:
					cells.append(int(p / b.grid.w) * b.grid.w + x)
	else:
		var radius = 2 if kind in ["turret", "cannon"] else 1
		var row = int(p / b.grid.w)
		for y in range(maxi(0, row - radius), mini(row + radius + 1, b.grid.h)):
			for x in range(
				maxi(0, p % b.grid.w - radius), mini(p % b.grid.w + radius + 1, b.grid.w)
			):
				var q = y * b.grid.w + x
				if b.grid.distance(p, q) <= radius:
					cells.append(q)
	return cells


func forecast(b):
	schedule.clear()
	danger.clear()
	for p in field:
		var tile = b.tile(p)
		var kind = tile.sprite
		if kind in ["silo", "turret"] or b.s.day % RULES[kind][0] != 0 or not amount(tile):
			continue
		var cells = _zone(b, p, kind)
		schedule.append({"pos": p, "kind": kind, "zone": cells, "loss": amount(tile)})
		for q in cells:
			danger[q] = danger.get(q, 0) + amount(tile)


func _resolve(b, event, source, at, zone, team = -1):
	var tile = b.tile(source)
	var hits = []
	for q in zone:
		var unit = b.at(q)
		if not unit or (team >= 0 and unit.side != team):
			continue
		var loss = mini(amount(tile), unit.hp - 1)
		if loss <= 0:
			continue
		unit.hp -= loss
		hits.append([q, loss])
	if not hits:
		return
	if not event.has("pulses"):
		event.pulses = []
	event.pulses.append({"kind": tile.sprite, "source": source, "pos": at, "hits": hits})
	b.log_line("%s · %d 队受影响" % [tile.name, hits.size()])


func capture(b, event, p, side):
	if not active or b.tile(p).sprite != "silo" or p in b.s.get("spent_silos", []):
		return
	var dest = -1
	var best = 0
	for u in b.s.units:
		if u.side == side:
			continue
		var score = int(b.definition(u).price) * mini(amount(b.tile(p)), u.hp - 1)
		if score > best or (score == best and u.pos < dest):
			dest = u.pos
			best = score
	if dest < 0:
		return
	if not b.s.has("spent_silos"):
		b.s.spent_silos = []
	b.s.spent_silos.append(p)
	_resolve(b, event, p, dest, _zone(b, dest, "silo"), 1 - side)


func end_turn(b, event):
	if not active:
		return
	for p in field:
		if b.tile(p).sprite == "turret" and b.s.owners[p] == b.s.turn:
			_resolve(b, event, p, p, _zone(b, p, "turret"), 1 - b.s.turn)
	if b.s.turn == 1:
		for pulse in schedule:
			_resolve(b, event, pulse.pos, pulse.pos, pulse.zone)
