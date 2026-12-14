extends SceneTree
const Catalog = preload("res://core/catalog.gd")
const Battle = preload("res://core/battle.gd")
const AI = preload("res://ai/captain.gd")


func _init():
	var pack = Catalog.stock()
	var failed = 0
	var rounds = 0
	var actions = 0
	var start = Time.get_ticks_msec()
	var longest = 0
	var params = OS.get_cmdline_user_args()
	var levels = [0, 1, 2] if params.is_empty() else [int(params[0])]
	for level in levels:
		var idx = 0
		for key in pack.maps:
			var b = Battle.new()
			var ai = AI.new()
			var names = pack.commanders.keys()
			b.begin(
				pack,
				key,
				[
					names[((idx + level * pack.maps.size()) * 2) % names.size()],
					names[((idx + level * pack.maps.size()) * 2 + 1) % names.size()]
				],
				2,
				level
			)
			idx += 1
			var hist = {}
			var allowed = int(2 * b.rules.days * (b.rules.unit_cap * 2 + 3))
			while b.s.winner == -1 and b.s.actions < allowed:
				b.s.messages.clear()
				var t0 = Time.get_ticks_msec()
				var cmd = ai.choose(b)
				longest = maxi(longest, Time.get_ticks_msec() - t0)
				if not b.execute(cmd):
					printerr("ILLEGAL ", key, " action ", cmd)
					quit(1)
					return
				actions += 1
				hist[cmd.kind] = hist.get(cmd.kind, 0) + 1
				if b.s.money.min() < 0 or b.s.units.size() != b.occupied.size():
					printerr("Invariant violation")
					quit(1)
					return
			if b.s.winner == -1 or hist.get("strike", 0) == 0:
				failed += 1
			rounds += 1
			print(
				"%s / %s  day %d   winner %d   %s   %s" % [level, key, b.s.day, b.s.winner, b.s.reason, hist]
			)
	print(
		"LEAGUE matches=",
		rounds,
		" failures=",
		failed,
		" actions=",
		actions,
		" peak_ms=",
		longest,
		" elapsed_ms=",
		Time.get_ticks_msec() - start
	)
	quit(1 if failed else 0)
