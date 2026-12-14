extends RefCounted
## One clock for the battle, workshop scrubber and audio cues. All times are in seconds.
const Pair = preload("res://core/matchups.gd")
const INTRO = 0.18
const GAP = 0.13
const OUTRO = 0.36
var steps = []
var actors = []
var end_time = 0.0


func prepare(battle, event):
	steps = []
	actors = []
	end_time = INTRO
	var first = event.actor
	var second = event.target
	var order = [first, second] if first.side == 0 else [second, first]
	for actor in order:
		var d = battle.definition(actor)
		var count = int(d.get("formation", 5 if d.armor == "soft" else Pair.DEFAULTS.formation))
		var active = actor.side == first.side
		actors.append(
			{
				"unit": actor,
				"def": d,
				"count": count,
				"place": battle.tile(event.dest if active else actor.pos),
				"loss": int(event.back if active else -event.delta),
				"action": {},
				"reaction": {}
			}
		)
	_add(first.side)
	if event.back > 0:
		end_time += GAP
		_add(second.side)
	end_time += OUTRO


func _add(side):
	var row = actors[side].def
	var duration = float(row.get("phase_ms", Pair.DEFAULTS.phase_ms)) / 1000.0
	var impact = float(row.get("impact_pct", Pair.DEFAULTS.impact_pct)) / 100.0
	var style = row.get("motion", "arc" if row.min > 1 else ("wave" if row.domain == "sky" else "pulse"))
	var step = {
		"side": side,
		"start": end_time,
		"duration": duration,
		"finish": end_time + duration,
		"hit": end_time + duration * impact,
		"release": end_time + duration * impact * 0.43,
		"style": style,
		"reaction_time": minf(0.38, duration * (1.0 - impact) + 0.08)
	}
	end_time += duration
	steps.append(step)
	actors[side].action = step
	actors[1 - side].reaction = step


func phase_at(at):
	if at < INTRO:
		return "就位"
	if at >= steps[-1].finish:
		return "结算"
	if steps.size() > 1 and at >= steps[1].start:
		return "反击"
	return "先手"


func hp_at(side, at):
	var actor = actors[side]
	if not actor.reaction:
		return actor.unit.hp
	var step = actor.reaction
	var fade = smoothstep(step.hit, step.hit + step.reaction_time * 0.84, at)
	return actor.unit.hp - roundi(actor.loss * fade)


func visible_count(side, at):
	return ceili(actors[side].count * hp_at(side, at) / 100.0)


func body(side, at):
	var a = actors[side]
	var attack = -1.0
	var reaction = -1.0
	if a.action and at >= a.action.start and at < a.action.finish:
		attack = (at - a.action.start) / a.action.duration
	if a.reaction and a.loss > 0:
		var elapsed = at - a.reaction.hit
		if elapsed >= 0.0 and elapsed < a.reaction.reaction_time:
			reaction = elapsed / a.reaction.reaction_time
	return {"attack": attack, "react": reaction, "health": hp_at(side, at), "size": visible_count(side, at)}


func play_cues(sound, before: float, after: float):
	for step in steps:
		if before < step.release and after >= step.release:
			sound.exchange("launch", step, actors)
		if before < step.hit and after >= step.hit:
			sound.exchange("hit", step, actors)
