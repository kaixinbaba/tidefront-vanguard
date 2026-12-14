extends RefCounted
## Portable directional matchup tables. Inspect all cells before replacing any live data.
const Pair = preload("res://core/matchups.gd")
const Catalog = preload("res://core/catalog.gd")
const CSV = preload("res://workshop/csv_io.gd")


static func _error(reason: String) -> Dictionary:
	return {"error": reason, "rows": {}, "count": 0}


static func _id(value: String, roster: Dictionary) -> String:
	var name = value.strip_edges()
	if roster.has(name):
		return name
	var result = ""
	for key in roster:
		if roster[key].name == name:
			if result:
				return ""
			result = key
	return result


static func inspect_file(path: String, roster: Dictionary) -> Dictionary:
	if path.get_extension().to_lower() != "csv":
		return _error("请选择 UTF-8 CSV 文件")
	var f = FileAccess.open(path, FileAccess.READ)
	if not f or f.get_length() > CSV.MAX_BYTES:
		return _error("无法读取，或伤害表超过 512 KiB")
	var columns = f.get_csv_line()
	var targets = []
	if columns.size() < 2 or columns.size() > roster.size() + 1:
		return _error("首行需列出各受击兵种，左上角留给行名")
	for i in range(1, columns.size()):
		var key = _id(columns[i], roster)
		if not key or key in targets:
			return _error("第 %d 列兵种未知或重复" % (i + 1))
		targets.append(key)
	var result = {"error": "", "rows": {}, "count": 0}
	var number = RegEx.create_from_string("^[0-9]{1,3}([.][0-9]{1,2})?$")
	var line = 1
	while f.get_position() < f.get_length():
		line += 1
		var cells = f.get_csv_line()
		if cells.size() == 1 and cells[0].strip_edges() == "":
			continue
		if cells.size() != columns.size():
			return _error("第 %d 行列数不符" % line)
		var source = _id(cells[0], roster)
		if not source or result.rows.has(source):
			return _error("第 %d 行兵种未知或重复" % line)
		var values = roster[source].get("matchups", {}).duplicate()
		for i in targets.size():
			var raw = cells[i + 1].strip_edges()
			var target = targets[i]
			if raw == "":
				if values.has(target):
					values.erase(target)
					result.count += 1
				continue
			if not number.search(raw) or not Pair.value_ok(float(raw)):
				return _error("第 %d 行第 %d 列需填 0–800，最多两位小数" % [line, i + 2])
			var value = float(raw)
			if values.get(target) != value:
				values[target] = value
				result.count += 1
		result.rows[source] = values
	if result.rows.is_empty():
		return _error("缺少攻击方数据行")
	return result


static func apply(doc, result: Dictionary) -> String:
	if result.get("error", "") or not result.get("rows") is Dictionary:
		return "没有可应用的伤害表"
	if result.count == 0:
		return ""
	var candidate = doc.data.duplicate(true)
	for key in result.rows:
		if not candidate.units.has(key):
			return "兵种库已变化，请重新导入"
		if result.rows[key].is_empty():
			candidate.units[key].erase("matchups")
		else:
			candidate.units[key].matchups = result.rows[key].duplicate()
	var issue = Catalog.validate(candidate)
	if issue:
		return issue
	doc.change()
	doc.data = candidate
	return ""


static func export_file(path: String, roster: Dictionary, full = false) -> String:
	if path.get_extension().to_lower() != "csv":
		return "请使用 .csv 扩展名"
	var lines = [["attacker"] + roster.keys()]
	for unit in roster:
		var d = roster[unit]
		var cells = [unit]
		for target in roster:
			if full or d.get("matchups", {}).has(target):
				cells.append(Pair.label(Pair.base(d, target, roster[target])))
			else:
				cells.append("")
		lines.append(cells)
	return CSV.write(path, lines)
