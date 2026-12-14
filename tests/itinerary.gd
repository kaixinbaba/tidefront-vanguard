extends SceneTree
## Run from a real start to an ending via both initial choices. No injected winners.
const Catalog = preload("res://core/catalog.gd")
const Record = preload("res://core/recording.gd")
const Routes = preload("res://core/campaign.gd")
const Battle = preload("res://core/battle.gd")
const AI = preload("res://ai/captain.gd")
var failures = 0
var stages = 0
var actions = 0
var seen = {}


func test(ok, message):
	if not ok:
		printerr("FAIL ", message)
		failures += 1
	return ok


func travel(pack, answer, level):
	var bot = AI.new()
	var tour = pack.campaigns.letters
	var run = Routes.start("letters", ["lan","bai"], answer, tour.entry)
	var results = []
	for n in tour.stages.size():
		var key = run.trail.back()
		var a = Battle.new()
		a.begin(pack, key, Routes.leaders(tour.stages[key], run.picks), 2, level, run)
		if n == 0:
			test(a.answer(answer), "opening answer")
		for step in 4000:
			if a.s.messages:
				if a.s.messages[0].has("choices"):
					test(a.answer(bot.choose_reply(a)), "AI decision")
				else:
					a.s.messages.pop_front()
				continue
			if a.s.winner >= 0:
				break
			if not test(a.execute(bot.choose(a)), "AI order"):
				return
		if not test(a.s.winner >= 0, "stage times out " + key):
			return
		actions += a.s.actions
		stages += 1
		seen[key] = true
		var resume = Record.replay(JSON.parse_string(JSON.stringify(Record.snapshot(a))))
		if not test(resume and resume.course == run and resume.s == a.s, "replay of full route " + key):
			return
		results.append("%s(%d/%d)" % [key, a.s.winner, a.s.day])
		var dest = resume.next_map()
		if not dest:
			print("ITINERARY AI ", level, " choice ", answer, " · ", " -> ".join(results))
			return
		if n == 0 and a.s.winner == 0:
			test(dest == ["strait","ferry"][answer], "initial route")
		run = Routes.advance(resume.course, dest)
	test(false, "sample campaign contains unintentional loop")


func _init():
	var pack = Catalog.stock()
	for level in 3:
		for answer in 2:
			travel(pack, answer, level)
	test("shoal" in seen and "radio" in seen and "fleet" in seen, "AI reaches finale from opening")
	print("ITINERARIES runs=6 chapters=", stages, " unique=", seen.size(), " actions=", actions, " failures=", failures)
	quit(1 if failures else 0)
