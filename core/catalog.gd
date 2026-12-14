extends RefCounted
## One editable content contract, shared by the game, validator and workshop.
const Edition = preload("res://core/edition.gd")
const Grid = preload("res://core/grid.gd")
const Campaign = preload("res://core/campaign.gd")
const Art = preload("res://core/artwork.gd")
const Pairs = preload("res://core/matchups.gd")
const STOCK = "res://content/archipelago.json"
const TERRAIN_ART = [
	"grass",
	"wood",
	"peak",
	"road",
	"water",
	"shoal",
	"bridge",
	"city",
	"hq",
	"factory",
	"port",
	"airport",
	"relay",
	"river",
	"reef",
	"pipe",
	"broken_pipe",
	"silo",
	"cannon",
	"turret",
	"laser",
	"ray",
	"fortress",
	"volcano"
]
const UNIT_ART = [
	"scout",
	"ranger",
	"rover",
	"bastion",
	"lobber",
	"tender",
	"prism",
	"kite",
	"manta",
	"skiff",
	"whale",
	"otter",
	"mason",
	"ram",
	"meteor",
	"coach",
	"swift",
	"wasp",
	"lift",
	"halo",
	"eel",
	"ferryboat",
	"coral",
	"dock",
	"sol",
	"veil"
]
const PORTRAITS = [
	"航路领队",
	"海雾守望者",
	"机械工长",
	"远洋领航员",
	"群星总督",
	"竞速飞手",
	"赤崖前锋",
	"码头匠师",
	"星图测绘师",
	"南岸领航员",
	"旧城修理匠",
	"云端信使",
	"海墙提督",
	"物资统筹官",
	"风暴守门人",
	"议会调停人",
	"峡谷竞速手",
	"电波监察官",
	"港口商会长",
	"湿地向导",
	"高空试飞员",
	"守夜舰长"
]
const MOVES = ["foot", "track", "wheel", "air", "hull"]
const ARMOR = ["soft", "heavy", "sky", "sea"]
const DOMAINS = ["land", "sky", "sea"]
const FILTERS = ["all", "soft", "heavy", "sky", "sea"]
const ROLES = ["", "town", "base", "hq", "relay"]
const WEATHER = ["clear", "rain", "wind"]
const DOCTRINE = {"attack": [10, 250], "occupy": [10, 250], "caution": [0, 250], "support": [10, 250]}
const TRAITS = [
	"power",
	"defense",
	"speed",
	"capture",
	"income",
	"reply",
	"reach",
	"rebate",
	"march",
	"repair",
	"battery",
	"luck",
	"cover"
]
const EFFECTS = [
	"power",
	"defense",
	"speed",
	"capture",
	"heal",
	"funds",
	"charge",
	"reply",
	"reach",
	"rebate",
	"march",
	"refresh",
	"luck",
	"market",
	"snow",
	"interest",
	"savings",
	"sonar",
	"muster",
	"rainfall",
	"cover",
	"meteor_blast"
]
const TRIGGERS = ["start", "day", "capture", "destroy", "signal", "funds", "enter", "decision"]
const EVENTS = ["talk", "funds", "charge", "heal", "spawn", "weather", "win", "choice"]
const COMBAT_RULES = {"hp_steps": [], "scaled_cover": [], "adjacent_reply": [], "field_events": []}
const RULES = {
	"start": [0, 99999],
	"income": [0, 500],
	"repair": [0, 100],
	"charge": [0, 100],
	"per_turn": [0, 100],
	"counter": [0, 200],
	"days": [1, 99],
	"goal": [0, 99],
	"hq": [],
	"rout": [],
	"recruit": [],
	"unit_cap": [1, 50]
}
const LABELS = {
	"foot": "徒步",
	"track": "履带",
	"wheel": "轮式",
	"air": "飞行",
	"hull": "航行",
	"soft": "步兵",
	"heavy": "装甲",
	"sky": "空中",
	"sea": "海上",
	"land": "陆地",
	"all": "全军",
	"": "无",
	"town": "聚落",
	"base": "生产设施",
	"hq": "主灯塔",
	"relay": "信标",
	"clear": "晴朗",
	"rain": "阵雨",
	"wind": "强风",
	"power": "威力",
	"defense": "防护",
	"formation": "编队数量",
	"phase_ms": "动作时长",
	"impact_pct": "命中时点",
	"speed": "机动",
	"capture": "占领",
	"income": "收入",
	"heal": "修复",
	"funds": "补给金",
	"charge": "能量",
	"self": "己方",
	"other": "对方",
	"start": "开局",
	"day": "回合开始",
	"destroy": "击破",
	"signal": "信号达标",
	"enter": "进入坐标",
	"talk": "通讯",
	"choice": "二选一",
	"decision": "做出选择",
	"spawn": "增援",
	"weather": "改变天气",
	"win": "直接胜利",
	"mobile": "移动后攻击",
	"amphibious": "两栖",
	"name": "名称",
	"desc": "说明",
	"cost": "消耗",
	"stat": "特长",
	"bonus": "特长数值",
	"filter": "作用兵类",
	"portrait": "头像",
	"skill": "普通技",
	"super_skill": "超级技",
	"reach": "远射射程",
	"reply": "反击倍率",
	"rebate": "生产优惠",
	"march": "越野",
	"repair": "设施修复",
	"battery": "每日充能",
	"luck": "幸运上限",
	"market": "城市生产",
	"snow": "降雪",
	"interest": "资金增幅",
	"savings": "储备转威力",
	"muster": "城市增援",
	"rainfall": "召唤阵雨",
	"cover": "地形增幅",
	"meteor_blast": "陨星范围损失",
	"river": "河川",
	"reef": "礁石",
	"pipe": "输送管",
	"broken_pipe": "管道缺口",
	"silo": "发射井",
	"cannon": "要塞炮",
	"turret": "前哨",
	"laser": "激光塔",
	"ray": "光束塔",
	"fortress": "巨型工厂",
	"volcano": "火山",
	"refresh": "再动",
	"berths": "搭载队数",
	"freight": "可载装甲",
	"sonar": "水下探测",
	"dive": "潜航",
	"price": "造价",
	"min": "最小射程",
	"max": "最大射程",
	"armor": "兵类",
	"domain": "生产类别",
	"move_type": "移动类型",
	"sprite": "外观",
	"role": "设施功能",
	"produce": "生产类别",
	"title": "称号",
	"trigger": "触发时机",
	"kind": "效果",
	"side": "阵营",
	"value": "数值",
	"pos": "格子",
	"speaker": "发言人",
	"text": "对话内容",
	"unit": "增援兵种",
	"target": "目标",
	"grass": "草甸",
	"wood": "松林",
	"peak": "岩岭",
	"road": "公路",
	"water": "海域",
	"shoal": "浅滩",
	"bridge": "栈桥",
	"city": "聚落",
	"factory": "装配站",
	"port": "船坞",
	"airport": "飞行坪",
	"scout": "巡岛员",
	"ranger": "突击队",
	"rover": "风轮侦察车",
	"bastion": "磐石战车",
	"lobber": "弧光炮车",
	"tender": "野战救援车",
	"prism": "棱镜防空车",
	"kite": "飞梭战机",
	"manta": "云鳐轰炸机",
	"skiff": "跳浪快艇",
	"whale": "鲸级战舰",
	"otter": "两栖旅队",
	"mason": "筑路工兵",
	"ram": "玄岩重战车",
	"meteor": "流星远射车",
	"coach": "驿站运兵车",
	"swift": "隼式截击机",
	"wasp": "蜂鸟旋翼机",
	"lift": "雨燕运输机",
	"halo": "日轮飞艇",
	"eel": "墨影潜艇",
	"ferryboat": "双体登陆舰",
	"coral": "守礁巡洋舰",
	"dock": "海上维修坞",
	"sol": "日冕战车",
	"veil": "星幕远防车"
}
const RULE_LABELS = {
	"start": "初始补给金",
	"income": "收入倍率 %",
	"repair": "设施修复量",
	"charge": "初始能量",
	"per_turn": "每日充能",
	"counter": "反击倍率 %",
	"days": "天数上限",
	"goal": "信号胜利点数",
	"hq": "夺取主灯塔获胜",
	"rout": "全歼获胜",
	"recruit": "允许生产",
	"unit_cap": "每方单位上限",
	"hp_steps": "按十格兵力计算",
	"scaled_cover": "地形防护随兵力降",
	"adjacent_reply": "只允许相邻反击",
	"field_events": "启用特殊设施与火山"
}
const UNIT_LIMITS = {
	"speed": [1, 15],
	"price": [1, 99999],
	"power": [0, 200],
	"defense": [0, 90],
	"min": [1, 12],
	"max": [1, 12],
	"capture": [0, 100],
	"heal": [0, 100]
}
const TERRAIN_LIMITS = {"defense": [0, 90], "income": [0, 9000], "capture": [0, 100]}
const MAX_SIZE = 8388608
const PACK_SIZE = 4194304


static func word(key) -> String:
	if Edition.enabled and key in Edition.data.units:
		return str(Edition.data.get("names", {}).get(key, LABELS.get(key, key)))
	return Edition.ui(str(LABELS.get(key, str(key))))


static func specialty(c: Dictionary) -> String:
	var scope = "全军" if c.stat in ["income", "battery"] else word(c.filter)
	if c.stat == "cover":
		return "地形防护转化为威力加成 ×%d" % int(c.bonus)
	if c.stat == "luck":
		return "每次进攻获得最多 %d%% 额外威力" % int(c.bonus)
	if c.stat == "march" and c.bonus > 0:
		return scope + " · 通行地形只耗 1 点"
	var suffix = "%" if c.stat in ["power", "income", "rebate"] else ""
	return "%s · %s %+d%s" % [scope, word(c.stat), c.bonus, suffix]


static func number(n, lo: int, hi: int) -> bool:
	return (
		(typeof(n) == TYPE_INT or typeof(n) == TYPE_FLOAT)
		and is_finite(n)
		and n == int(n)
		and n >= lo
		and n <= hi
	)


static func string_ok(s, limit = 40, optional = false) -> bool:
	return s is String and s.length() <= limit and (optional or not s.strip_edges().is_empty())


static func limits(row: Dictionary, specs: Dictionary, partial = false) -> String:
	for k in specs:
		if partial and not row.has(k):
			continue
		var bounds = specs[k]
		if bounds.is_empty():
			if not row.get(k) is bool:
				return "开关值无效 · " + RULE_LABELS.get(k, word(k))
		elif not number(row.get(k), bounds[0], bounds[1]):
			return (
				"%s 范围应为 %s 至 %s"
				% [RULE_LABELS.get(k, word(k)) if specs == RULES else word(k), bounds[0], bounds[1]]
			)
	return ""


static func allowed(row: Dictionary, specs: Dictionary) -> String:
	for k in specs:
		if not row.get(k) in specs[k]:
			return "请检查 " + word(k)
	return ""


static func walk_cost(u: Dictionary, tile: Dictionary) -> int:
	return Grid.walk_cost(u, tile)


static func validate(pack) -> String:
	if not pack is Dictionary or pack.get("schema") != 1 or not string_ok(pack.get("name"), 32):
		return "内容包名称或版本无效"
	if not pack.get("rules") is Dictionary:
		return "缺少规则"
	var error = limits(pack.rules, RULES)
	if not error:
		error = limits(pack.rules, COMBAT_RULES, true)
	if error:
		return error
	for group in ["terrain", "units", "commanders", "skills", "maps"]:
		var collection = pack.get(group)
		if not collection is Dictionary or collection.is_empty() or collection.size() > 100:
			return "每类定义需要 1 至 100 项 · " + group
		for key in collection:
			var row = collection[key]
			if (
				not key is String
				or not key.is_valid_ascii_identifier()
				or key.length() > 48
				or not row is Dictionary
				or not string_ok(row.get("name"), 24)
			):
				return "名称或标识无效 · " + group + " / " + str(key).left(48)
			if not Art.validate(group, row):
				return "请检查自定义 PNG · " + row.name
			match group:
				"units":
					error = unit_error(row)
					if not error:
						error = Pairs.validate(row, collection)
					if not error:
						error = limits(row, Pairs.LIMITS, true)
				"terrain":
					error = terrain_error(row)
				"commanders":
					error = allowed(
						row,
						{
							"filter": FILTERS,
							"stat": TRAITS,
							"skill": pack.skills.keys() if pack.get("skills") is Dictionary else []
						}
					)
					if not error:
						error = limits(row, DOCTRINE, true)
					if not error and row.has("super_skill"):
						if (
							not row.super_skill is String
							or (
								not row.super_skill.is_empty()
								and (row.super_skill not in pack.skills or row.super_skill == row.skill)
							)
						):
							error = "请选择不同于普通技的有效超级技"
					if (
						not number(row.get("nation", 1), 1, 5)
						or not number(row.get("track", 1), 1, 47)
						or not row.get("single_ultimate", false) is bool
					):
						error = "请检查军团、主题曲和技能类型"
					if (
						not string_ok(row.get("title"), 30)
						or not number(row.get("portrait"), 0, PORTRAITS.size() - 1)
						or not number(row.get("bonus"), -100, 200)
					):
						error = "请检查称号、头像或特长"
				"skills":
					error = skill_error(row)
				"maps":
					error = map_error(row, pack)
			if row.has("reference") and not string_ok(row.reference, 80):
				return "参考名不能为空或超过 80 字"
			if error:
				return row.name + " · " + error
	error = Campaign.validate(pack)
	if error:
		return error
	if JSON.stringify(pack).to_utf8_buffer().size() > PACK_SIZE:
		return "内容包最大 4 MiB，请精简图片或地图"
	return ""


static func unit_error(row: Dictionary) -> String:
	var e = limits(row, UNIT_LIMITS)
	if e:
		return e
	if not number(row.get("berths", 0), 0, 2):
		return "搭载上限应为 0 至 2 队"
	for flag in ["freight", "sonar", "dive"]:
		if not row.get(flag, false) is bool:
			return "请检查特性开关 · " + word(flag)
	if row.min > row.max:
		return "最小射程不能大于最大射程"
	if not row.get("mobile") is bool or not row.get("amphibious") is bool:
		return "请检查机动开关"
	if not row.get("vs") is Dictionary:
		return "缺少兵类倍率"
	for a in ARMOR:
		if not number(row.vs.get(a), 0, 400):
			return "缺少对%s的倍率" % word(a)
	return allowed(row, {"sprite": UNIT_ART, "armor": ARMOR, "domain": DOMAINS, "move_type": MOVES})


static func terrain_error(row: Dictionary) -> String:
	var e = limits(row, TERRAIN_LIMITS)
	if e:
		return e
	if not row.get("cost") is Dictionary:
		return "缺少移动消耗"
	for m in MOVES:
		if not number(row.cost.get(m), 0, 15):
			return "请检查移动消耗 · " + word(m)
	e = allowed(row, {"sprite": TERRAIN_ART, "role": ROLES, "produce": ["", "land", "sea", "sky"]})
	if e:
		return e
	if not number(row.get("pulse", 0), 0, 99):
		return "特殊地形影响应在 0 至 99 之间"
	if (row.role == "") != (row.capture == 0):
		return "设施需要正占领值，普通地形应为 0"
	return ""


static func skill_error(row: Dictionary) -> String:
	if not string_ok(row.get("desc"), 180, true) or not number(row.get("cost"), 1, 100):
		return "请检查说明和能量消耗"
	if not row.get("effects") is Array or row.effects.is_empty() or row.effects.size() > 12:
		return "每个技能需要 1 至 12 个效果"
	for effect in row.effects:
		if not effect is Dictionary or not number(effect.get("value"), -99999, 99999):
			return "技能数值无效"
		var e = allowed(effect, {"kind": EFFECTS, "target": ["self", "other"], "filter": FILTERS})
		if e:
			return e
		if effect.kind == "muster" and (effect.target != "self" or not number(effect.value, 1, 2)):
			return "城市增援可选 1 步兵或 2 重装步兵"
		if effect.kind == "meteor_blast" and (effect.target != "other" or effect.value <= 0):
			return "陨星效果需要对手和正数"
		if effect.kind == "refresh" and (effect.value < 1 or effect.value > 50 or effect.target != "self"):
			return "再动仅适用于己方 1 至 50 个已行动单位"
		if effect.kind != "funds" and abs(effect.value) > 200:
			return "非补给效果数值应在 ±200 内"
	return ""


static func map_error(m: Dictionary, pack: Dictionary) -> String:
	if (
		not number(m.get("w"), 5, 32)
		or not number(m.get("h"), 5, 24)
		or not string_ok(m.get("desc"), 180, true)
		or not m.get("weather") in WEATHER
	):
		return "请检查尺寸、简介和天气"
	var count = int(m.w * m.h)
	if (
		not m.get("tiles") is Array
		or m.tiles.size() != count
		or not m.get("owners") is Array
		or m.owners.size() != count
	):
		return "地形或归属数量不匹配"
	if not m.get("overrides") is Dictionary:
		return "缺少关卡规则"
	for k in m.overrides:
		if not k in RULES and not k in COMBAT_RULES:
			return "未知关卡规则 · " + str(k)
	var error = limits(m.overrides, RULES, true)
	if not error:
		error = limits(m.overrides, COMBAT_RULES, true)
	if error:
		return error
	var hqs = [0, 0]
	var relays = 0
	for i in count:
		var t = m.tiles[i]
		var s = m.owners[i]
		if not t is String or not pack.terrain.has(t) or not number(s, -1, 1):
			return "格子 %d 的地形或归属无效" % i
		var tile = pack.terrain[t]
		if s >= 0 and tile.role == "":
			return "普通地形不可设置归属"
		if tile.role == "relay":
			relays += 1
		if tile.role == "hq" and s >= 0:
			hqs[int(s)] += 1
	var r = pack.rules.duplicate()
	r.merge(m.overrides, true)
	if r.hq and hqs != [1, 1]:
		return "请为双方各设置一座主灯塔，或关闭灯塔胜利"
	if r.goal > 0 and relays == 0:
		return "信号胜利至少需要一个信标"
	if not m.get("units") is Array or not m.get("events") is Array or m.events.size() > 100:
		return "检查单位列表与事件列表（最多 100 个事件）"
	var occupied = {}
	var armies = [0, 0]
	for u in m.units:
		if (
			not u is Dictionary
			or not number(u.get("side"), 0, 1)
			or not number(u.get("pos"), 0, count - 1)
			or not u.get("type") is String
			or not u.type in pack.units
		):
			return "单位位置、阵营或兵种无效"
		var p = int(u.pos)
		if occupied.has(p) or walk_cost(pack.units[u.type], pack.terrain[m.tiles[p]]) == 0:
			return "坐标 (%d, %d) 重叠或无法通行" % [p % int(m.w) + 1, int(p / m.w) + 1]
		occupied[p] = true
		armies[int(u.side)] += 1
	if armies.min() == 0:
		return "请给双方各放置至少一个单位"
	if armies.max() > r.unit_cap:
		return "初始单位数量超过上限"
	var flags = []
	var needs = []
	var routes = m.get("routes", {})
	if not routes is Dictionary:
		return "请检查后续地图设置"
	for result in routes:
		if (
			result not in ["blue", "red", "draw"]
			or not routes[result] is String
			or (routes[result] and not pack.maps.has(routes[result]))
		):
			return "后续地图不存在"
	for ev in m.events:
		if (
			not ev is Dictionary
			or not number(ev.get("day"), 1, 99)
			or not number(ev.get("side"), 0, 1)
			or not number(ev.get("pos"), 0, count - 1)
			or not number(ev.get("value"), -99999, 99999)
		):
			return "请检查事件的日期、数值、阵营和位置"
		if not number(ev.get("score_track", 0), 0, 47) or not number(ev.get("cue", 0), 0, 64):
			return "剧情音乐或音效编号超出范围"
		if not string_ok(ev.get("text"), 320, true) or not string_ok(ev.get("speaker"), 24, true):
			return "请检查事件文本"
		error = allowed(
			ev, {"trigger": TRIGGERS, "kind": EVENTS, "unit": pack.units.keys(), "weather": WEATHER}
		)
		if error:
			return "事件 · " + error
		if not number(ev.get("threshold", 0), 0, 99999) or not string_ok(ev.get("needs", ""), 24, true):
			return "事件的条件阈值或分支标记无效"
		if ev.trigger == "decision" and not ev.get("needs", ""):
			return "做出选择时需要填写分支标记"
		if ev.get("needs", ""):
			needs.append(ev.needs)
		if ev.kind == "choice":
			if not ev.text.strip_edges():
				return "请填写选择提示"
			for suffix in ["a", "b"]:
				if (
					not string_ok(ev.get("answer_" + suffix), 22)
					or not string_ok(ev.get("flag_" + suffix), 24)
				):
					return "请填写两个选项及分支标记"
				var token = ev["flag_" + suffix]
				if token in flags:
					return "分支标记必须唯一 · " + token
				flags.append(token)
	for flag in needs:
		if flag not in flags:
			return "找不到分支标记 · " + flag
	return ""


static func stock() -> Dictionary:
	return load_json(STOCK)


static func load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f = FileAccess.open(path, FileAccess.READ)
	if not f or f.get_length() > MAX_SIZE:
		return {}
	var parser = JSON.new()
	if parser.parse(f.get_as_text()) != OK or not parser.data is Dictionary:
		return {}
	return parser.data


## Keep the previous known-good slot through power loss or corrupted imports.
static func save_json(path: String, obj: Dictionary, backup = true) -> String:
	return store_payload(path, JSON.stringify(obj, "", false), backup)


static func store_payload(path: String, payload: String, backup = true) -> String:
	if payload.to_utf8_buffer().size() > MAX_SIZE:
		return "文件超过 8 MiB"
	var scratch = path + ".%s-%s.new" % [OS.get_process_id(), Time.get_ticks_usec()]
	var f = FileAccess.open(scratch, FileAccess.WRITE)
	if not f:
		return "无法写入文件"
	f.store_string(payload)
	f.flush()
	var code = f.get_error()
	f.close()
	var temp_path = ProjectSettings.globalize_path(scratch)
	if code != OK or load_json(scratch).is_empty():
		DirAccess.remove_absolute(temp_path)
		return "写入校验失败"
	var full = ProjectSettings.globalize_path(path)
	if backup and FileAccess.file_exists(path) and not load_json(path).is_empty():
		if DirAccess.copy_absolute(full, full + ".bak") != OK:
			DirAccess.remove_absolute(temp_path)
			return "旧文件备份失败"
	if DirAccess.rename_absolute(temp_path, full) != OK:
		DirAccess.remove_absolute(temp_path)
		return "替换文件失败"
	return ""
