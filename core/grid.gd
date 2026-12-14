extends RefCounted
## Orthogonal grid. Only the movement cost callback knows about terrain and occupancy.
var w: int
var h: int
var adjacent: Array = []


static func walk_cost(u: Dictionary, tile: Dictionary) -> int:
	if u.amphibious and tile.cost.hull > 0 and tile.cost[u.move_type] <= 0:
		return 2
	return int(tile.cost[u.move_type])


func _init(width: int, height: int):
	w = width
	h = height
	for i in w * h:
		var links = []
		if i % w > 0:
			links.append(i - 1)
		if i % w < w - 1:
			links.append(i + 1)
		if i >= w:
			links.append(i - w)
		if i < w * (h - 1):
			links.append(i + w)
		adjacent.append(links)


func distance(a: int, b: int) -> int:
	return absi(a % w - b % w) + absi(int(a / w) - int(b / w))


func step(pos: int, delta: Vector2i) -> int:
	return clampi(pos % w + delta.x, 0, w - 1) + w * clampi(int(pos / w) + delta.y, 0, h - 1)


## Limited Dijkstra with integer buckets. Occupied allies can be crossed, never stacked.
func explore(origin: int, budget: int, cost: Callable, occupied: Dictionary) -> Dictionary:
	var result = {origin: [origin]}
	var costs = {origin: 0}
	var buckets = []
	for i in budget + 1:
		buckets.append([])
	buckets[0].append(origin)
	for used in budget + 1:
		for p in buckets[used]:
			if costs[p] != used:
				continue
			for q in adjacent[p]:
				var tax = cost.call(q)
				var total = used + tax
				if tax <= 0 or total > budget or total >= costs.get(q, budget + 1):
					continue
				costs[q] = total
				result[q] = result[p] + [q]
				buckets[total].append(q)
	for p in occupied:
		if p != origin:
			result.erase(p)
	return result


## Reverse multi-source path costs for AI. Each edge pays for entering its destination.
func distances(goals: Array, cost: Callable) -> Dictionary:
	var scores = {}
	var frontier = []
	var queued = {}
	for p in goals:
		if queued.has(p):
			continue
		scores[p] = 0
		queued[p] = true
		frontier.append(p)
	var index = 0
	while index < frontier.size():
		var p = frontier[index]
		index += 1
		queued.erase(p)
		var tax = cost.call(p)
		if tax <= 0:
			continue
		for q in adjacent[p]:
			var next = scores[p] + tax
			if scores.get(q, 100000) <= next:
				continue
			scores[q] = next
			if not queued.has(q):
				frontier.append(q)
				queued[q] = true
	return scores
