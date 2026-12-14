extends RefCounted
## Rectangular CSV for officers and one row per skill effect. Never delete unlisted definitions.
const Catalog = preload("res://core/catalog.gd")
const CSV = preload("res://workshop/csv_io.gd")
const HEADERS = {
	"commanders":
	[
		"id",
		"name",
		"title",
		"portrait",
		"stat",
		"bonus",
		"filter",
		"skill",
		"super_skill",
		"attack",
		"occupy",
		"caution",
		"support"
	],
	"skills": ["id", "name", "cost", "desc", "kind", "target", "filter", "value"]
}
const OPTIONAL = ["nation", "track"]
const NUMBERS = [
	"nation", "track", "portrait", "bonus", "attack", "occupy", "caution", "support", "cost", "value"
]


static func export_file(path, group, records):
	if not group in HEADERS:
		return "未知表格"
	var fields = HEADERS[group].duplicate()
	if group == "commanders" and records.values().any(func(co): return co.has("nation") or co.has("track")):
		fields.append_array(OPTIONAL)
	var table = [fields]
	for id in records:
		var row = records[id]
		if group == "commanders":
			var cells = [id]
			for key in fields.slice(1):
				if key in NUMBERS:
					cells.append(str(int(row[key])) if row.has(key) else "")
				else:
					cells.append(CSV.text(row.get(key, "")))
			table.append(cells)
		else:
			for i in row.effects.size():
				var e = row.effects[i]
				table.append(
					[
						id,
						CSV.text(row.name) if not i else "",
						str(int(row.cost)) if not i else "",
						CSV.text(row.desc) if not i else "",
						e.kind,
						e.target,
						e.filter,
						str(int(e.value))
					]
				)
	return CSV.write(path, table)


static func _error(reason: String):
	return {"error": reason, "count": 0, "added": 0, "rows": {}}


static func _officer(row, data):
	for k in data:
		if k == "id":
			continue
		if (k in Catalog.DOCTRINE or k in OPTIONAL) and str(data[k]) == "":
			row.erase(k)
			continue
		if k in NUMBERS:
			if row.get(k) != data[k]:
				row[k] = data[k]
		elif k == "super_skill" and not data[k]:
			if row.get(k, ""):
				row.erase(k)
		else:
			row[k] = data[k]
	return ""


static func _effect(row, data, first):
	if first:
		row.effects = []
		for k in ["name", "cost", "desc"]:
			if row.get(k) != data[k]:
				row[k] = data[k]
	else:
		for k in ["name", "cost", "desc"]:
			if str(data[k]) != "" and row[k] != data[k]:
				return "同一技能的名称、能量、说明不一致"
	if row.effects.size() >= 12:
		return "每项技能最多 12 个效果"
	row.effects.append({"kind": data.kind, "target": data.target, "filter": data.filter, "value": data.value})
	return ""


static func inspect_file(path, group, doc):
	if not group in HEADERS or path.get_extension().to_lower() != "csv":
		return _error("请选择 UTF-8 CSV")
	var f = FileAccess.open(path, FileAccess.READ)
	if not f or f.get_length() > CSV.MAX_BYTES:
		return _error("表格无法读取或超过 512 KiB")
	var columns = []
	for raw in f.get_csv_line():
		var key = raw.trim_prefix("\ufeff").strip_edges()
		if key in columns or (key not in HEADERS[group] and not (group == "commanders" and key in OPTIONAL)):
			return _error("列名无效或重复 · " + key.left(24))
		columns.append(key)
	if not HEADERS[group].all(func(k): return k in columns):
		return _error("请保留导出模板中的全部列名")
	var result = {"error": "", "group": group, "count": 0, "added": 0, "rows": {}, "revision": doc.revision}
	var batch = {}
	var n = 1
	while f.get_position() < f.get_length():
		n += 1
		var cells = f.get_csv_line()
		if cells.size() == 1 and not cells[0].strip_edges():
			continue
		if cells.size() != columns.size():
			return _error("第 %d 行列数不符" % n)
		var data = {}
		for i in columns.size():
			var k = columns[i]
			var raw = cells[i].strip_edges()
			if k in NUMBERS:
				if raw == "" and (k in Catalog.DOCTRINE or k in OPTIONAL or k == "cost"):
					data[k] = ""
				elif raw.length() > 7 or not raw.is_valid_int():
					return _error("第 %d 行 %s 应为整数" % [n, k])
				else:
					data[k] = int(raw)
			else:
				data[k] = CSV.decode(cells[i]) if k in ["title", "name", "desc"] else raw
		var id = data.id
		if not id.is_valid_ascii_identifier() or id.length() > 48:
			return _error("第 %d 行 id 无效" % n)
		var first = not batch.has(id)
		if first:
			if batch.size() >= 100:
				return _error("每类最多 100 项")
			batch[id] = doc.data[group].get(id, {}).duplicate(true)
		elif group == "commanders":
			return _error("指挥官编号重复 · " + id)
		if group == "skills" and first and not data.cost is int:
			return _error("技能首行需要填写消耗")
		var problem = _officer(batch[id], data) if group == "commanders" else _effect(batch[id], data, first)
		if problem:
			return _error("第 %d 行 · %s" % [n, problem])
	if not batch:
		return _error("表中没有定义")
	var candidate = doc.data.duplicate(true)
	for id in batch:
		var old = doc.data[group].get(id)
		if (
			old == null
			or JSON.parse_string(JSON.stringify(old)) != JSON.parse_string(JSON.stringify(batch[id]))
		):
			result.rows[id] = batch[id]
			result.count += 1
			result.added += int(old == null)
			candidate[group][id] = batch[id]
	var invalid = Catalog.validate(candidate)
	return _error(invalid) if invalid else result


static func apply(doc, result):
	if (
		result.get("error", "")
		or result.get("group", "") not in HEADERS
		or result.get("revision", -1) != doc.revision
		or not result.get("rows") is Dictionary
	):
		return "内容已变化，请重新导入"
	if result.rows.is_empty():
		return ""
	var candidate = doc.data.duplicate(true)
	candidate[result.group].merge(result.rows.duplicate(true), true)
	var problem = Catalog.validate(candidate)
	if problem:
		return problem
	doc.change()
	doc.data = candidate
	return ""
