extends RefCounted
## One immutable content revision per match, and a compact journal of accepted commands.
## Version 1 snapshots embedded the full pack. They remain readable.
## Replay through Battle.execute on load also checks references, turn ownership and budgets.
const Battle = preload("res://core/battle.gd")
const Catalog = preload("res://core/catalog.gd")
const Campaign = preload("res://core/campaign.gd")
const SAVE = "user://last_match.json"
const CUSTOM = "user://workshop.json"
const VERSION = 1
static var load_message = ""


static func digest(b) -> String:
	var data = JSON.stringify(b.s)
	if b.course:
		data += "\n" + JSON.stringify(b.course)
	return data.sha256_text()


static func snapshot(b) -> Dictionary:
	var data = {
		"format": 1,
		"pack": b.pack,
		"arena": b.s.arena,
		"leaders": b.s.leaders,
		"mode": b.s.mode,
		"difficulty": b.s.difficulty,
		"commands": b.history,
		"pending": b.s.messages.size(),
		"digest": digest(b)
	}
	if b.course:
		data.course = b.course.duplicate(true)
		data.summary = "%s  ·  %s  /  第 %d 天" % [b.pack.campaigns[b.course.id].name, b.map.name, b.s.day]
		if b.s.winner != -1:
			data.summary += "  ·  " + ("待转场" if b.next_map() else "结束")
	return data


static func write(b, path = SAVE) -> String:
	var archive = path + ".content.json"
	var previous = b.get_meta("saved_content", {})
	var fingerprint = previous.get("id", "") if previous.get("path") == path else ""
	if fingerprint == "" or not FileAccess.file_exists(archive):
		var bytes = JSON.stringify(b.pack, "", false)
		fingerprint = bytes.sha256_text()
		if not FileAccess.file_exists(archive) or FileAccess.get_sha256(archive) != fingerprint:
			var error = Catalog.store_payload(archive, bytes)
			if error:
				return error
		b.set_meta("saved_content", {"id": fingerprint, "path": path})
	var data = snapshot(b)
	data.erase("pack")
	data.format = 2
	data.rules_version = VERSION
	data.content_id = fingerprint
	return Catalog.save_json(path, data)


static func slot_summary(slot: int) -> String:
	return slot_info(slot).summary


## Read the label without playing an entire journal. Only resume uses authoritative replay.
static func slot_info(slot: int) -> Dictionary:
	var name = Campaign.path(slot)
	var exists = false
	for suffix in ["", ".bak"]:
		if not FileAccess.file_exists(name + suffix):
			continue
		exists = true
		var data = Catalog.load_json(name + suffix)
		if Catalog.string_ok(data.get("summary"), 120):
			return {
				"summary": data.summary + ("  ·  备份" if suffix else ""),
				"course": data.get("course", {}), "content_id": data.get("content_id", "")
			}
	return {"summary": "进度待校验" if exists else "", "course": {}, "content_id": ""}


static func read(path = SAVE, slot = -1):
	load_message = ""
	for src in [path, path + ".bak"]:
		var data = Catalog.load_json(src)
		var recovered = src != path
		if data.get("format") == 2:
			if data.get("rules_version") != VERSION:
				load_message = "存档规则版本不兼容，请使用创建存档的版本"
				continue
			var id = data.get("content_id")
			if not id is String or id.length() != 64:
				continue
			var content = path + ".content.json"
			if not FileAccess.file_exists(content) or FileAccess.get_sha256(content) != id:
				content += ".bak"
				recovered = true
				if not FileAccess.file_exists(content) or FileAccess.get_sha256(content) != id:
					load_message = "缺少匹配的开局内容副本"
					continue
			data.pack = Catalog.load_json(content)
			data.format = 1
		var battle = replay(data)
		if battle and slot >= 0 and (not battle.course or battle.course.slot != slot):
			continue
		if battle and path == SAVE and battle.course:
			continue
		if battle:
			if not recovered and data.has("content_id"):
				battle.set_meta("saved_content", {"id": data.content_id, "path": path})
			load_message = "已从备份恢复战局" if recovered else ""
			return battle
	if not load_message:
		load_message = "存档与备份均未通过校验"
	return null


static func replay(data: Dictionary):
	if data.get("format") != 1 or Catalog.validate(data.get("pack")) != "":
		return null
	if not data.get("arena") is String or not data.arena in data.pack.maps:
		return null
	if not data.get("leaders") is Array or data.leaders.size() != 2:
		return null
	for key in data.leaders:
		if not key is String or key not in data.pack.commanders:
			return null
	if not Catalog.number(data.get("difficulty"), 0, 2) or not Catalog.number(data.get("mode"), 0, 2):
		return null
	if (
		not data.get("commands") is Array
		or data.commands.size() > 21000
		or not Catalog.number(data.get("pending"), 0, 101 if data.has("course") else 100)
	):
		return null
	var run = {}
	if data.has("course"):
		run = Campaign.decode(data.course, data.pack, data.arena, data.leaders)
		if not run:
			return null
	var b = Battle.new()
	b.begin(data.pack, data.arena, data.leaders, int(data.mode), int(data.difficulty), run)
	for raw in data.commands:
		if not raw is Dictionary or not raw.get("kind") is String:
			return null
		var cmd = {"kind": raw.kind}
		for k in ["id", "dest", "target", "drop"]:
			if not raw.has(k):
				continue
			if not Catalog.number(raw[k], 0, 100000):
				return null
			cmd[k] = int(raw[k])
		if raw.has("type"):
			if not raw.type is String:
				return null
			cmd.type = raw.type
		while not b.s.messages.is_empty() and not b.s.messages[0].has("choices"):
			b.s.messages.pop_front()
		if cmd.kind == "choice":
			if not b.answer(cmd.get("target", -1)):
				return null
		elif not b.execute(cmd):
			return null
	if data.pending > b.s.messages.size():
		return null
	while b.s.messages.size() > data.pending:
		if b.s.messages[0].has("choices"):
			return null
		b.s.messages.pop_front()
	if digest(b) != data.get("digest"):
		return null
	b.last = {}
	return b


static func custom(path = CUSTOM) -> Dictionary:
	for src in [path, path + ".bak"]:
		var p = Catalog.load_json(src)
		if Catalog.validate(p) == "":
			return p
	return {}
