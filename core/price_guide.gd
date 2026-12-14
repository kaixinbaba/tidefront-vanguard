extends RefCounted
## Historical list prices are a read-only yardstick. Simulations always use the pack in the match.
## Only the economic role, unit ID and integer price are compared. See docs/pricing.md for sources.
const RATES = {
	"scout": ["步兵", 1000, "land"],
	"ranger": ["机械步兵", 3000, "land"],
	"rover": ["侦察车", 4000, "land"],
	"coach": ["运兵车", 5000, "land"],
	"bastion": ["坦克", 7000, "land"],
	"ram": ["中型坦克", 16000, "land"],
	"sol": ["新型坦克", 22000, "land"],
	"lobber": ["火炮", 6000, "land"],
	"meteor": ["火箭炮", 15000, "land"],
	"prism": ["防空车", 8000, "land"],
	"veil": ["防空导弹车", 12000, "land"],
	"wasp": ["战斗直升机", 9000, "sky"],
	"lift": ["运输直升机", 5000, "sky"],
	"swift": ["战斗机", 20000, "sky"],
	"manta": ["轰炸机", 22000, "sky"],
	"ferryboat": ["登陆舰", 12000, "sea"],
	"coral": ["巡洋舰", 18000, "sea"],
	"eel": ["潜艇", 20000, "sea"],
	"whale": ["战列舰", 28000, "sea"]
}
const Battle = preload("res://core/battle.gd")
var columns = [[], [], []]
var exact = 0
var changed = 0
var missing = 0
var quotes = {}
var facilities = {}
var officer = ""
var arena = ""


func index_units(units: Dictionary):
	columns = [[], [], []]
	exact = 0
	changed = 0
	missing = 0
	for key in RATES:
		if not units.has(key) or RATES[key][2] != units[key].domain:
			missing += 1
			continue
		columns[0 if RATES[key][2] == "land" else 1].append(key)
		if units[key].price == RATES[key][1]:
			exact += 1
		else:
			changed += 1
	for key in units:
		if not RATES.has(key) or RATES[key][2] != units[key].domain:
			columns[2].append(key)


func column(key):
	for i in columns.size():
		if key in columns[i]:
			return i
	return -1


func next_key(key, direction: String):
	var col = column(key)
	if col < 0:
		return key
	var row = columns[col].find(key)
	var step = -1 if direction in ["up", "left", "prev"] else 1
	if direction in ["up", "down"]:
		return columns[col][posmod(row + step, columns[col].size())]
	if direction in ["prev", "next"]:
		var total = columns[2].size()
		var pages = ceili(total / 7.0)
		if pages < 2:
			return key
		if col != 2:
			row = 0
		var page = posmod(int(row / 7) + step, pages)
		return columns[2][mini(page * 7 + row % 7, total - 1)]
	for offset in 3:
		col = posmod(col + step, 3)
		if not columns[col].is_empty():
			return columns[col][mini(row, columns[col].size() - 1)]
	return key


## Build an isolated hot-seat match. Red's first turn must pass through the same journal as normal play.
func practice(pack, leaders, side):
	var b = Battle.new()
	b.begin(pack, arena, leaders, 1)
	if side == 1 and b.s.messages.is_empty() and b.s.winner == -1:
		b.execute({"kind": "end"})
	return b


func quote(pack, map_key, leaders, side):
	arena = "fleet" if pack.maps.has("fleet") else map_key
	officer = pack.commanders[leaders[side]].name
	var b = practice(pack, leaders, side)
	quotes.clear()
	facilities.clear()
	for key in pack.units:
		quotes[key] = b.price(key, side)
	if b.s.messages or b.s.winner != -1 or b.s.turn != side:
		return
	for p in b.s.owners.size():
		if b.s.owners[p] != side or b.tile(p).produce.is_empty():
			continue
		for key in b.product_list(p):
			if not facilities.has(key):
				facilities[key] = p
