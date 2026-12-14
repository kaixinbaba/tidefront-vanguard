extends SceneTree
## Exercise the staged edition through the regular catalog, simulation and workshop.
const C = preload("res://core/catalog.gd")
const B = preload("res://core/battle.gd")
const E = preload("res://core/edition.gd")
const R = preload("res://core/recording.gd")
const Doc = preload("res://workshop/document.gd")
const Tables = preload("res://workshop/command_table.gd")
const Matrix = preload("res://workshop/damage_table.gd")
const Roster = preload("res://workshop/roster_table.gd")
const Guide = preload("res://core/price_guide.gd")
const Trial = preload("res://workshop/trial.gd")
const Films = preload("res://presentation/exchange_clock.gd")
const INK = preload("res://presentation/ink.gd")
const FRAMES = {
	"small": [32, 1],
	"still": [64, 1],
	"mini": [32, 2],
	"idle": [64, 2],
	"spent": [64, 1],
	"attack": [64, 6],
	"react": [64, 3],
	"stand": [128, 3],
	"show": [256, 1]
}
var counter = 0
var failures = 0
var pack
var clips = 0
var actions = 0
var faces = 0
var duels = 0


func _init():
	call_deferred("run")


func check(ok, label):
	counter += 1
	if not ok:
		failures += 1
		if failures < 24:
			printerr("FAIL ", label)
	return ok


func run():
	var args = OS.get_cmdline_user_args()
	if (
		not E.enabled
		or not "--qa" in args
		or not OS.get_environment("HOME").get_file().begins_with("tidefront-profile.")
		or not OS.get_user_data_dir().begins_with(OS.get_environment("HOME") + "/")
	):
		printerr("FAIL needs staged content and isolated profile")
		quit(1)
		return
	pack = C.stock()
	if not check(not C.validate(pack) and pack.get("edition") == "vanguard", "pack"):
		quit(1)
		return
	var baseline = JSON.stringify(pack)
	check(
		pack.units.size() == 19 and pack.commanders.size() == 19 and pack.skills.size() == 37,
		"lineup"
	)
	check(pack.maps.size() == 8 and pack.campaigns.letters.stages.size() == 7, "campaign and maps")
	check(
		(
			pack.terrain.size() == 24
			and pack.terrain.keys().all(func(k): return k in pack.maps.caldera.tiles)
		),
		"all biomes"
	)
	_media()
	_affiliations()
	_purchases()
	_powers()
	_specials()
	_duels()
	_edit()
	check(JSON.stringify(pack) == baseline, "source unchanged")
	print(
		(
			"VANGUARD checks=%d commander_pictures=%d action_frames=%d casts=%d legal_duels=%d failures=%d"
			% [counter, faces, clips, actions, duels, failures]
		)
	)
	quit(1 if failures else 0)


func _media():
	for n in 5:
		check(E.flag(n + 1) != null, "badge " + str(n + 1))
		for side in 2:
			E.teams = [n + 1, 1] if not side else [1, n + 1]
			for key in pack.units:
				for mode in FRAMES:
					var size = FRAMES[mode][0]
					for f in FRAMES[mode][1]:
						var art = E.figure(pack.units[key].sprite, side, mode, f)
						check(
							art and art.get_width() == size and art.get_height() == size,
							"%d %d %s %s %d" % [n, side, key, mode, f]
						)
						clips += 1
			for key in pack.terrain:
				var sprite = pack.terrain[key].sprite
				check(E.tile(sprite, side) and E.tile(sprite, -1), "tile " + key)
	var counts = [0, 0, 0, 0, 0]
	for key in pack.commanders:
		var co = pack.commanders[key]
		counts[E.faction(co) - 1] += 1
		var index = int(co.portrait)
		check(
			E.data.people[index][4] == key and E.data.people[index][0] == co.name, "identity " + key
		)
		check(
			E.data.people[index][3] == co.track and E.data.music[E.tune(co.track)][4] == co.track,
			"score " + key
		)
		for mode in ["avatar", "art", "portrait", "cut", "hud"]:
			check(E.face(co, mode) != null, "officer art " + key + mode)
			faces += 1
	check(counts == [5, 3, 3, 3, 5], "nation counts")
	for i in 9:
		check(E.picture("vfx/" + str(i + 1)) != null, "effect " + str(i + 1))
	for first in pack.commanders.values():
		for second in pack.commanders.values():
			INK.uniforms(first, second)
			check(
				E.teams[0] != E.teams[1] and INK.TEAMS[0] != INK.TEAMS[1],
				"factions must remain distinguishable"
			)
	INK.uniforms(pack.commanders.lan, pack.commanders.bai)


func _affiliations():
	var game = B.new()
	var edited = pack.duplicate(true)
	game.begin(edited, "caldera", ["lan", "bai"], 1)
	for first in edited.commanders:
		for second in edited.commanders:
			game.s.leaders = [first, second]
			INK.uniforms(game.leader(0), game.leader(1))
			for team in 2:
				check(game.team_name(team) == INK.FACTIONS[team], "battle log matches HUD")
	for id in ["ka", "ye"]:
		edited.commanders[id].erase("nation")
	game.begin(edited, "caldera", ["ka", "ye"], 1)
	INK.uniforms(game.leader(0), game.leader(1))
	check(E.teams == [3, 1], "same army with missing nation uses portrait and alternate")
	check(game.s.log.back().contains(INK.FACTIONS[0]), "day log includes displayed faction")
	check(game.team_name(1) == INK.FACTIONS[1], "opposing army name")
	game.s.buffs = [{"kind": "capture", "value": 200, "side": 0, "filter": "soft"}]
	var u = {"side": 0, "type": "scout", "hp": 1}
	check(game.capture_points(u) == 100, "edition instant capture")
	edited.erase("edition")
	check(game.team_name(0) == B.TEAMS[0], "historical journal labels retained")
	check(game.capture_points(u) == 3, "historical capture stacking scales with health")
	game.begin(edited, "caldera", ["ka", "ye"], 1)
	var journal = JSON.stringify(game.s.log)
	for side in 2:
		var prefix = game.team_name(side)
		var label = INK.FACTIONS[side]
		for ending in [" · 测试", " 侦察 → " + prefix + "快车"]:
			check(
				INK.journal_line(game, prefix + ending) == label + ending,
				"adapt the side only, preserve custom names"
			)
		var choice = "选择 · " + prefix + "小队"
		check(INK.journal_line(game, choice) == choice, "preserve custom choices")
	check(
		INK.journal_line(game, game.s.log.back()).contains(INK.FACTIONS[0]),
		"legacy day labels follow the current HUD"
	)
	check(JSON.stringify(game.s.log) == journal, "display never rewrites legacy logs")
	INK.uniforms(pack.commanders.lan, pack.commanders.bai)


func _purchases():
	var g = Guide.new()
	g.index_units(pack.units)
	check(g.exact == 19 and not g.missing and not g.changed, "catalog base prices")
	var officers = ["lan", "bai"]
	for side in 2:
		g.quote(pack, "fleet", officers, side)
		check(g.facilities.size() == 19, "all domains available")
		for key in pack.units:
			if not check(key in g.facilities, "purchase site " + key):
				continue
			var b = g.practice(pack, officers, side)
			var before = b.s.money[side]
			var p = g.facilities[key]
			var price = Guide.RATES[key][1]
			check(g.quotes[key] == price and pack.units[key].price == price, "quoted " + key)
			check(b.execute({"kind": "build", "type": key, "dest": p}), "purchase " + key)
			check(
				before - b.s.money[side] == price and b.at(p).type == key and b.at(p).done,
				"actual debit " + key
			)
			check(R.replay(R.snapshot(b)) != null, "production replay " + key)


func _powers():
	var sampled = {}
	for id in pack.commanders:
		for high in [false, true]:
			var co = pack.commanders[id]
			var choice = co.get("super_skill", "") if high else co.skill
			if not choice:
				check(co.get("single_ultimate", false) and id == "xi", "one ultimate")
				continue
			var skill = pack.skills[choice]
			check(
				not skill.get("reference", "").is_empty() and choice not in sampled,
				"unique reference " + choice
			)
			sampled[choice] = true
			for side in 2:
				var b = B.new()
				var pair = ["lan", "bai"]
				pair[side] = id
				b.begin(pack, "caldera", pair, 1)
				if side:
					check(b.execute({"kind": "end"}), "handoff")
				var enemy = 1 - side
				var count = b.count(side)
				var cash = b.s.money[side]
				var hp = b.s.units.filter(func(u): return u.side == enemy)[0]
				if not check(
					b.can_cast(high) and b.execute({"kind": "super" if high else "cast"}),
					"cast " + choice
				):
					continue
				actions += 1
				check(
					(
						b.s.energy[side] == 100 - skill.cost
						and b.s.used[side] == 1
						and b.last.effect == skill.name
					),
					"energy and label " + choice
				)
				check(not b.can_cast() and not b.can_cast(true), "once per turn")
				if id == "xi":
					check(
						(
							b.last.has("impact")
							and b.s.units.any(func(u): return u.side == enemy and u.hp == 20)
						),
						"impact"
					)
				if id == "bo":
					check(b.price("bastion", side) == 3500, "discount")
					if high:
						var town = b.s.owners.find(side)
						while town >= 0 and b.tile(town).sprite != "city":
							town = b.s.owners.find(side, town + 1)
						check(
							(
								town >= 0
								and b.product_domain(town) == "land"
								and "scout" in b.product_list(town)
							),
							"temporary market"
						)
				if id == "mi":
					check(b.count(side) == count + 1, "reinforcement " + choice)
				if id == "lu" and not high:
					check(b.s.money[side] == roundi(cash * 1.5), "interest")
				if id == "bai":
					check(
						b.climate() == "snow" and hp.hp == (80 if high else 100), "weather and loss"
					)
				if id == "mo":
					check(hp.hp == (80 if high else 90), "wave damage")
				if id == "ye":
					check(b.bonus(side, "sonar", "heavy") > 0, "spotting")
				check(R.replay(R.snapshot(b)) != null, "cast replay " + choice)
				check(
					b.execute({"kind": "end"}) and b.execute({"kind": "end"}), "two turns " + choice
				)
				check(
					not b.s.cast and b.s.buffs.is_empty() and b.climate() == "clear",
					"expiry " + choice
				)
				check(R.replay(R.snapshot(b)) != null, "expiry replay " + choice)
	check(sampled.size() == 37 and actions == 74, "both sides cast every power")


func _duels():
	var doc = Doc.new()
	doc.open(pack.duplicate(true))
	for first in 2:
		for key in pack.units:
			doc.select("units", key)
			for other in pack.units:
				var trial = Trial.new()
				trial.first = first
				trial.target = other
				trial.officers = ["yin", "sue"] if first else ["sue", "yin"]
				var result = trial.resolve(doc)
				var base = C.Pairs.base(pack.units[key], other, pack.units[other])
				if base <= 0:
					check(result.error != "", "blocked matchup " + key + other)
					continue
				if not check(result.error == "", key + ">" + other + " " + result.error):
					continue
				duels += 1
				var clock = Films.new()
				clock.prepare(result.battle, result.event)
				check(clock.steps[0].side == first, "initiative")
				for k in 2:
					var actor = clock.actors[k]
					check(
						clock.hp_at(k, clock.end_time) == actor.unit.hp - actor.loss, "end health"
					)
				for step in clock.steps:
					check(
						(
							step.start < step.release
							and step.release < step.hit
							and step.hit < step.finish
						),
						"key frames"
					)
					check(
						(
							clock.body(step.side, step.release).attack >= 0
							and clock.body(1 - step.side, step.hit).react >= 0
						),
						"wiring"
					)


func _edit():
	var doc = Doc.new()
	doc.open(pack.duplicate(true))
	var co = doc.data.commanders.lan
	doc.set_field(co, "nation", 4)
	doc.set_field(co, "track", 32)
	check(doc.travel() and doc.data.commanders.lan.track == 7, "undo")
	check(doc.travel(true) and doc.data.commanders.lan.track == 32, "redo")
	var path = "user://catalog.csv"
	check(not Tables.export_file(path, "commanders", doc.data.commanders), "officer export")
	doc.open(pack.duplicate(true))
	var report = Tables.inspect_file(path, "commanders", doc)
	check(
		not report.error and report.count == 1 and not Tables.apply(doc, report), "officer import"
	)
	check(
		doc.data.commanders.lan.nation == 4 and doc.data.commanders.lan.track == 32,
		"appearance settings"
	)
	for field in ["nation", "track"]:
		var old = doc.data.commanders.lan[field]
		doc.data.commanders.lan[field] = 0
		check(not C.validate(doc.data).is_empty(), "validate " + field)
		doc.data.commanders.lan[field] = old
	check(not Tables.export_file(path, "skills", doc.data.skills), "skill export")
	report = Tables.inspect_file(path, "skills", doc)
	check(not report.error and report.count == 0, "skill roundtrip " + report.error)
	check(not Roster.export_file(path, doc.data.units), "troop export")
	report = Roster.inspect_file(path, doc)
	check(not report.error and report.count == 0, "troop roundtrip " + report.error)
	check(not Matrix.export_file(path, doc.data.units, true), "matrix export")
	report = Matrix.inspect_file(path, doc.data.units)
	check(not report.error, "matrix roundtrip " + report.error)
	check(not C.save_json("user://pack.json", doc.data), "save custom pack")
	var loaded = R.custom("user://pack.json")
	check(
		loaded and loaded.commanders.lan.track == 32 and loaded.commanders.lan.nation == 4,
		"serialized workshop"
	)


func _specials():
	var edition = pack.duplicate(true)
	var m = edition.maps.caldera
	var silo = m.tiles.find("silo")
	m.units[0].pos = silo
	m.units[6].pos = 79
	m.units[7].pos = 125
	m.owners[125] = 0
	# Keep the enemy next to a claimed turret for the test, without occupying its tile.
	m.units[7].pos = 110
	check(not C.validate(edition), "pulse test stage")
	var b = B.new()
	b.begin(edition, "caldera", ["sha", "bai"], 1)
	check(
		b.execute({"kind": "super"}) and b.execute({"kind": "claim", "id": 1, "dest": silo}),
		"capture by infantry"
	)
	check(
		b.last.get("pulses", []).size() == 1 and b.s.get("spent_silos", []) == [silo],
		"silo only on first capture"
	)
	var types = {}
	for n in 8:
		check(b.execute({"kind": "end"}), "day cycle")
		for pulse in b.last.get("pulses", []):
			types[pulse.kind] = true
		if n % 2 == 1 and n < 7:
			check(not b.field.danger.is_empty(), "public forecast")
		check(b.s.units.all(func(u): return u.hp >= 1), "nonlethal terrain")
		check(R.replay(R.snapshot(b)) != null, "field event replay")
	check(types.has("volcano") and types.has("turret"), "volcano and owned turret")
	edition.maps.caldera.overrides.field_events = false
	b.begin(edition, "caldera", ["sha", "bai"], 1)
	for n in 8:
		check(
			b.execute({"kind": "end"}) and not b.last.has("pulses") and b.field.danger.is_empty(),
			"field events disabled"
		)
	edition.maps.dawn.events[0].score_track = 47
	edition.maps.dawn.events[0].cue = 64
	b.begin(edition, "dawn", ["lan", "bai"])
	check(
		(
			b.s.messages[0].get("cue") == 64
			and b.s.messages[0].get("score_track") == 47
			and R.replay(R.snapshot(b))
		),
		"story audio tags"
	)
	edition.maps.dawn.events[0].score_track = 48
	check(C.validate(edition) != "", "no out-of-bounds track")
