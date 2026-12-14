extends RefCounted
## Read-only inventory by stable identity. No positions, gallery ordering or localized labels as keys.
const C = preload("res://core/catalog.gd")
const CSV = preload("res://workshop/csv_io.gd")
const GROUPS = ["units", "commanders", "skills"]
const NAMES = {"units": "兵种", "commanders": "指挥官", "skills": "技能"}
const FIELDS = {
	"units": ["name", "price"],
	"commanders": ["name", "title", "stat", "bonus", "filter", "skill", "super_skill"],
	"skills": ["name", "cost", "effects", "desc"]
}
const TITLES = {
	"name": "名称",
	"price": "基础价",
	"title": "称号",
	"stat": "特长",
	"bonus": "特长值",
	"filter": "范围",
	"skill": "普通技",
	"super_skill": "超级技",
	"cost": "能量",
	"effects": "效果",
	"desc": "说明",
	"normal_detail": "普通技内容",
	"super_detail": "超级技内容",
	"entry": "条目"
}
const HEADER = [
	"group",
	"id",
	"name",
	"price",
	"title",
	"stat",
	"bonus",
	"filter",
	"skill",
	"super_skill",
	"cost",
	"effects",
	"desc"
]
const UNIT_HEADER = ["id", "name", "price"]
const STATE = {"unchecked": "未核对", "same": "一致", "changed": "差异", "missing": "当前缺少", "extra": "当前多出"}
const NUMERIC = ["bonus", "price", "cost"]


static func _effect_string(list):
	var parts = []
	for e in list:
		parts.append("%s:%s:%s:%d" % [e.kind, e.target, e.filter, e.value])
	return "|".join(parts)


static func _effects(value):
	var parts = value.split("|")
	if parts.size() > 12:
		return []
	var result = []
	for effect in parts:
		var part = effect.split(":")
		if part.size() != 4 or part[3].length() > 7 or not part[3].is_valid_int():
			return []
		result.append({"kind": part[0], "target": part[1], "filter": part[2], "value": int(part[3])})
	return result


static func snapshot(pack):
	var result = {}
	for group in GROUPS:
		result[group] = {}
		for id in pack[group]:
			var src = pack[group][id]
			var item = {}
			for field in FIELDS[group]:
				var value = src.get(field, "")
				if field == "effects":
					value = _effect_string(value)
				elif field in NUMERIC:
					value = int(value)
				item[field] = value
			result[group][id] = item
	return result


static func _problem(message):
	return {"error": message, "data": {}}


static func validate(data):
	if data.keys().size() != 3 and data.keys() != ["units"]:
		return "需要完整清单或独立兵种价格表"
	for group in data:
		if not group in GROUPS or data[group].size() < 1 or data[group].size() > 100:
			return "每类清单需要 1 至 100 项 · " + group
		for id in data[group]:
			var item = data[group][id]
			if not id.is_valid_ascii_identifier() or id.length() > 48 or not C.string_ok(item.name, 24):
				return "标识或名称无效 · " + id.left(48)
			match group:
				"units":
					if not C.number(item.price, 1, 99999):
						return "基础价格需在 1 到 99999 之间 · " + id
				"commanders":
					if (
						not C.string_ok(item.title, 30)
						or not item.stat in C.TRAITS
						or not item.filter in C.FILTERS
						or not C.number(item.bonus, -100, 200)
					):
						return "称号或常驻特性无效 · " + id
					if (
						not item.skill in data.skills
						or (
							item.super_skill
							and (item.super_skill not in data.skills or item.super_skill == item.skill)
						)
					):
						return "检查普通技和超级技的关联 · " + id
				"skills":
					var decoded = item.duplicate()
					decoded.effects = _effects(item.effects)
					var error = C.skill_error(decoded)
					if error:
						return id + " · " + error
	return ""


static func read(path):
	match path.get_extension().to_lower():
		"json":
			var pack = C.load_json(path)
			var error = C.validate(pack)
			if error:
				return _problem(error)
			return {"error": "", "data": snapshot(pack)}
		"csv":
			return _read_csv(path)
		_:
			return _problem("请选择清单 CSV、兵种价格 CSV 或内容包 JSON")


static func _read_csv(path):
	var f = FileAccess.open(path, FileAccess.READ)
	if not f or f.get_length() > CSV.MAX_BYTES:
		return _problem("表格无法读取或超过 512 KiB")
	var columns = []
	for label in f.get_csv_line():
		var key = label.trim_prefix("\ufeff").strip_edges()
		if key not in HEADER or key in columns:
			return _problem("列名无效或重复 · " + key.left(36))
		columns.append(key)
	var prices = columns.size() == UNIT_HEADER.size() and UNIT_HEADER.all(func(col): return col in columns)
	if not prices and columns.size() != HEADER.size():
		return _problem("请保留完整清单列名，或使用 id、name、price 三列")
	var data = {"units": {}} if prices else {"units": {}, "commanders": {}, "skills": {}}
	var n = 1
	while f.get_position() < f.get_length():
		n += 1
		var raw = f.get_csv_line()
		if raw.size() == 1 and not raw[0].strip_edges():
			continue
		if raw.size() != columns.size():
			return _problem("第 %d 行列数不符" % n)
		var line = {}
		for i in columns.size():
			line[columns[i]] = CSV.decode(raw[i])
		var group = line.get("group", "units").strip_edges()
		var id = line.id.strip_edges()
		if group not in data or not id.is_valid_ascii_identifier() or id.length() > 48:
			return _problem("第 %d 行类别或标识无效" % n)
		if data[group].has(id) or data[group].size() >= 100:
			return _problem("第 %d 行标识重复或超过上限 · %s" % [n, id])
		var item = {}
		for field in columns:
			if field == "group" or field == "id":
				continue
			if field not in FIELDS[group]:
				if not line[field].strip_edges().is_empty():
					return _problem("第 %d 行有不适用的列 · %s" % [n, field])
				continue
			var v = line[field] if field in ["name", "title", "desc"] else line[field].strip_edges()
			if field in NUMERIC:
				if v.length() > 7 or not v.is_valid_int():
					return _problem("第 %d 行应填整数 · %s" % [n, field])
				v = int(v)
			elif field == "effects":
				v = _effect_string(_effects(v))
			item[field] = v
		data[group][id] = item
	var error = validate(data)
	return _problem(error) if error else {"error": "", "data": data}


static func save(path, data, prices_only = false):
	var header = UNIT_HEADER if prices_only else HEADER
	var table = [header]
	for group in ["units"] if prices_only else GROUPS:
		for id in data[group]:
			var item = data[group][id].duplicate()
			item.id = id
			item.group = group
			var cells = []
			for name in header:
				var value = item.get(name, "")
				cells.append(str(value) if name in NUMERIC else CSV.text(value))
			table.append(cells)
	return CSV.write(path, table)


static func compare(current, reference):
	var report = {"rows": [], "counts": {}, "updates": 0, "total": 0}
	for state in STATE:
		report.counts[state] = 0
	for group in GROUPS:
		var actual = current[group]
		var expected = reference.get(group, {})
		var ids = actual.keys()
		for id in expected:
			if id not in actual:
				ids.append(id)
		for id in ids:
			var a = actual.get(id, {})
			var b = expected.get(id, {})
			var changes = []
			var state = "unchecked"
			if group in reference:
				report.total += 1
				if a.is_empty() or b.is_empty():
					state = "missing" if a.is_empty() else "extra"
					changes.append("entry")
				else:
					for key in FIELDS[group]:
						if a[key] != b[key]:
							changes.append(key)
					if changes:
						report.updates += 1
					if group == "commanders":
						for slot in ["skill", "super_skill"]:
							var k = a[slot]
							if k and k == b[slot] and current.skills[k] != reference.skills[k]:
								changes.append("normal_detail" if slot == "skill" else "super_detail")
					state = "changed" if changes else "same"
			report.counts[state] += 1
			report.rows.append({"group": group, "id": id, "a": a, "b": b, "fields": changes, "state": state})
	return report


static func detail(data, row, key) -> String:
	if not row:
		return ""
	if key == "entry":
		return JSON.stringify(row)
	if key in ["normal_detail", "super_detail"]:
		return JSON.stringify(data.skills[row.skill if key == "normal_detail" else row.super_skill])
	return str(row.get(key, ""))


static func save_diff(path, current, reference):
	if not reference:
		return "尚未加载对照表"
	var report = compare(current, reference)
	var table = [["group", "id", "status", "field", "current", "reference"]]
	for row in report.rows:
		for key in row.fields:
			table.append(
				[
					row.group,
					row.id,
					STATE[row.state],
					TITLES[key],
					CSV.text(detail(current, row.a, key)),
					CSV.text(detail(reference, row.b, key))
				]
			)
	return CSV.write(path, table)


## Replace only the fields represented by the reference. Never remove unlisted records
## or change visuals, maps or damage matrices. One transaction, with a stale-preview guard.
static func apply(doc, current, reference):
	if not reference or snapshot(doc.data) != current:
		return "内容已变化，请重新核对"
	var issue = validate(reference)
	if issue:
		return issue
	var report = compare(current, reference)
	if report.counts.missing:
		return "请先在相应库中补齐缺少的标识，或直接导入完整 JSON 内容包"
	if not report.updates:
		return "没有可同步的差异"
	var data = doc.data.duplicate(true)
	for group in reference:
		for id in reference[group]:
			var row = data[group][id]
			for key in FIELDS[group]:
				var value = reference[group][id][key]
				if value == current[group][id][key]:
					continue
				if key == "super_skill" and not value:
					row.erase(key)
				else:
					row[key] = _effects(value) if key == "effects" else value
	issue = C.validate(data)
	if issue:
		return issue
	doc.change()
	doc.data = data
	return ""
