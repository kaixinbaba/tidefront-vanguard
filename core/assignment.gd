extends RefCounted
## Optional blue-side mission. Normal map victories always resolve first.
## Coordinates are stored one-based so resizing a board never slides an objective.
const Grid = preload("res://core/grid.gd")
const KINDS = {
	"": "沿用地图规则", "reach": "抵达目标格", "secure": "占领指定设施",
	"survive": "坚守若干天", "limit": "限期获胜"
}
const TARGETS = ["reach", "secure"]


static func days(pack, m):
	return int(m.overrides.get("days", pack.rules.days))


static func _within(n, maximum):
	return (n is int or n is float) and n >= 1 and n <= maximum and int(n) == n


static func target(a, m):
	if not a.get("kind", "") in TARGETS or not _within(a.get("x"), m.w) or not _within(a.get("y"), m.h):
		return -1
	return (int(a.y) - 1) * int(m.w) + int(a.x) - 1


## Consider the opening deployment, reinforcements and possible production sites.
## An enemy factory can be captured, so current ownership is deliberately ignored.
static func candidates(pack, m, pool):
	var ids = {}
	for u in m.units:
		if u.side == 0:
			ids[u.type] = true
	for e in m.events:
		if e.kind == "spawn" and e.side == 0:
			ids[e.unit] = true
	if m.overrides.get("recruit", pack.rules.recruit):
		var sites = {}
		for kind in m.tiles:
			var tile = pack.terrain[kind]
			if tile.produce:
				sites[kind] = tile
		for key in (pool if pool else pack.units.keys()):
			var d = pack.units[key]
			for tile in sites.values():
				if d.domain == tile.produce and Grid.walk_cost(d, tile) > 0:
					ids[key] = true
					break
	return ids.keys()


static func check(pack, m, a, pool = [], possible = null):
	if not a is Dictionary or (a and (not a.get("kind") is String or not a.kind in KINDS or not a.kind)):
		return "未知章节任务"
	if not a:
		return ""
	if not _within(a.get("days"), days(pack, m)):
		return "任务期限需在地图天数上限内"
	if a.kind in TARGETS:
		var p = target(a, m)
		if p < 0:
			return "章节目标在地图之外"
		if a.kind == "secure":
			if not can_secure(pack, m, p):
				return "请选择未由蓝方占领、可占领的设施"
		else:
			for u in m.units:
				if u.side == 0 and u.pos == p:
					return "目的地已有蓝方单位，请另选一格"
		var options = candidates(pack, m, pool) if possible == null else possible
		var tile = pack.terrain[m.tiles[p]]
		for k in options:
			var d = pack.units[k]
			if Grid.walk_cost(d, tile) > 0 and (a.kind == "reach" or d.capture > 0):
				return ""
		return "蓝方没有可抵达并占领此处的兵种" if a.kind == "secure" else "蓝方没有可进入该地形的兵种"
	return ""


static func can_secure(pack, m, p):
	var tile = pack.terrain[m.tiles[p]]
	return tile.role != "" and tile.capture > 0 and m.owners[p] != 0


static func label(a):
	if not a:
		return ""
	match a.kind:
		"reach":
			return "%d 天内抵达 (%d, %d)" % [a.days, a.x, a.y]
		"secure":
			return "%d 天内占领 (%d, %d)" % [a.days, a.x, a.y]
		"survive":
			return "坚守至第 %d 天结束" % a.days
		"limit":
			return "第 %d 天结束前获胜" % a.days
	return ""


static func after_order(b, cmd):
	if not b.mission or b.s.winner != -1 or b.s.turn != 0 or b.beacon < 0:
		return
	if b.mission.kind == "secure" and b.s.owners[b.beacon] == 0:
		b.finish(0, "已占领指定设施")
	elif b.mission.kind == "reach":
		var actor = b.at(b.beacon)
		if not actor or actor.side != 0:
			return
		var landing = cmd.kind == "land" and cmd.drop == b.beacon and cmd.target == actor.id
		if landing or (cmd.get("dest", -1) == b.beacon and cmd.get("id", -1) == actor.id):
			b.finish(0, "队伍已抵达目的地")


static func close_day(b):
	if not b.mission or b.s.day < b.mission.days:
		return
	if b.mission.kind == "survive":
		b.finish(0, "坚守任务完成")
	else:
		b.finish(1, "一方未在期限内完成任务" if b.pack.get("edition") == "vanguard" else "蓝方未在期限内完成任务")
