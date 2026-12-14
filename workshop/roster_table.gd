extends RefCounted
## Patch existing types by stable ID, or add a type from an existing template. No deletes.
const C = preload("res://core/catalog.gd")
const CSV = preload("res://workshop/csv_io.gd")
const TEXT = ["name", "sprite", "domain", "armor", "move_type", "motion"]
const SWITCHES = ["mobile", "amphibious", "freight", "sonar", "dive"]
const FIELDS = [
	"id",
	"template",
	"name",
	"sprite",
	"domain",
	"armor",
	"move_type",
	"speed",
	"price",
	"power",
	"defense",
	"min",
	"max",
	"capture",
	"mobile",
	"heal",
	"amphibious",
	"vs_soft",
	"vs_heavy",
	"vs_sky",
	"vs_sea",
	"formation",
	"phase_ms",
	"impact_pct",
	"motion",
	"berths",
	"freight",
	"sonar",
	"dive"
]


static func _error(message):
	return {"error": message, "count": 0, "added": 0, "rows": {}}


static func export_file(path, roster):
	var lines = [FIELDS]
	for id in roster:
		var row = roster[id]
		var cells = [id, ""]
		for field in FIELDS.slice(2):
			var value = row.get(field, null)
			if field.begins_with("vs_"):
				value = row.vs[field.substr(3)]
			if field == "name":
				cells.append(CSV.text(row.name))
			elif field in TEXT:
				cells.append(value if value != null else "")
			else:
				cells.append(str(int(value)) if value != null else "")
		lines.append(cells)
	return CSV.write(path, lines)


static func _patch(row, key, raw):
	if key in ["id", "template"] or raw == "":
		return ""
	if key == "name":
		row.name = CSV.decode(raw)
		return ""
	var value = raw.strip_edges()
	if key in TEXT:
		row[key] = value
		return ""
	if key in SWITCHES:
		if value.to_lower() not in ["true", "false", "1", "0"]:
			return "开关请填 0 或 1"
		row[key] = value.to_lower() in ["true", "1"]
		return ""
	if not value.is_valid_int() or value.length() > 6 or int(value) < 0:
		return "需要非负整数"
	# JSON loads whole numbers as floats. Keep unchanged fields byte-for-byte stable for undo.
	var record = row.vs if key.begins_with("vs_") else row
	var field = key.trim_prefix("vs_")
	if record.get(field) != int(value):
		record[field] = int(value)
	return ""


static func inspect_file(path, doc):
	if path.get_extension().to_lower() != "csv":
		return _error("请选择 UTF-8 CSV 文件")
	var f = FileAccess.open(path, FileAccess.READ)
	if not f or f.get_length() > CSV.MAX_BYTES:
		return _error("无法读取，或兵种表超过 512 KiB")
	var header = []
	for raw in f.get_csv_line():
		var key = raw.trim_prefix("\ufeff").strip_edges()
		if key not in FIELDS or key in header:
			return _error("列名未知或重复 · " + key.left(24))
		header.append(key)
	if not "id" in header or header.size() < 2:
		return _error("需要 id 和至少一列兵种数据")
	var roster = doc.data.units
	var candidate = doc.data.duplicate(true)
	var seen = {}
	var result = {"error": "", "count": 0, "added": 0, "revision": doc.revision, "rows": {}}
	var n = 1
	while f.get_position() < f.get_length():
		n += 1
		var cells = f.get_csv_line()
		if cells.size() == 1 and cells[0].strip_edges() == "":
			continue
		if cells.size() != header.size():
			return _error("第 %d 行列数不符" % n)
		var id = cells[header.find("id")].strip_edges()
		var origin = cells[header.find("template")].strip_edges() if "template" in header else ""
		if id.length() > 48 or not id.is_valid_ascii_identifier() or seen.has(id):
			return _error("第 %d 行 id 无效或重复" % n)
		seen[id] = true
		var adding = not roster.has(id)
		if adding and not roster.has(origin):
			return _error("第 %d 行是新兵种，template 需填写现有兵种 ID" % n)
		if not adding and origin and origin != id:
			return _error("第 %d 行修改现有兵种时，请留空 template" % n)
		if adding and candidate.units.size() >= 100:
			return _error("兵种总数最多 100 种")
		var row = roster[origin if adding else id].duplicate(true)
		if adding:
			row.erase("matchups")
			row.name = id.left(24)
		for col in header.size():
			var error = _patch(row, header[col], cells[col])
			if error:
				return _error("第 %d 行 %s · %s" % [n, header[col], error])
		var invalid = C.unit_error(row)
		if not invalid:
			invalid = C.Pairs.validate(row, roster)
		if not invalid:
			invalid = C.limits(row, C.Pairs.LIMITS, true)
		if invalid or not C.string_ok(row.get("name"), 24):
			return _error("第 %d 行 · %s" % [n, invalid if invalid else "兵种名需 1–24 个字"])
		if adding or row != roster[id]:
			result.rows[id] = row
			result.count += 1
			if adding:
				result.added += 1
			candidate.units[id] = row
	if not seen:
		return _error("缺少兵种行")
	var problem = C.validate(candidate)
	return _error(problem) if problem else result


static func apply(doc, result):
	if (
		result.get("error", "")
		or result.get("revision", -1) != doc.revision
		or not result.get("rows") is Dictionary
	):
		return "兵种库已变化，请重新导入"
	if result.rows.is_empty():
		return ""
	var candidate = doc.data.duplicate(true)
	for id in result.rows:
		candidate.units[id] = result.rows[id].duplicate(true)
	var issue = C.validate(candidate)
	if issue:
		return issue
	doc.change()
	doc.data = candidate
	return ""
