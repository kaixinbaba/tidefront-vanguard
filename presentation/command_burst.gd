extends RefCounted
## One performance for matches and the role browser. The palette follows the officer.
const Ink = preload("res://presentation/ink.gd")
const GOLD = Ink.GOLD
const WHITE = Ink.WHITE
const CREAM = Ink.CREAM
const AQUA = Ink.AQUA
const INK = Ink.INK


static func paint(v, b, event, t, preview = false):
	var side = event.side
	var co = b.leader(side)
	var high = event.kind == "super"
	var ability = b.skill(side, high)
	var team = GOLD if high else Ink.TEAMS[side]
	var shade = Color.from_hsv(fmod((int(co.portrait) + 1) * 0.369, 1.0), 0.78, 0.72)
	var dark = shade if high else Ink.DEEP[side]
	if not v.driver.exchanges and not preview:
		v.card(300, 316, 680, 158, INK, team)
		v.face(324, 335, 120, co, team)
		v.txt(473, 359, co.name, 23, team, 1, 0, 466)
		v.txt(473, 418, event.effect, 36, CREAM, 1, 0, 466)
		return
	v.dim()
	if Ink.Edition.enabled and not co.has("portrait_png"):
		_supplied(v, co, ability, event, t, high or Ink.Edition.ultimate(co))
		return
	var scale = smoothstep(0.0, 0.13, t) - smoothstep(0.88, 1.0, t)
	var swing = roundi((1.0 - scale) * 1000 * (1 if side == 0 else -1))
	var mid = 383
	var half = roundi(139 * scale)
	v.box(0, mid - half - 10, 1280, 2 * half + 20, INK)
	v.box(0, mid - half - 5, 1280, 2 * half + 10, team)
	v.box(0, mid - half, 1280, 2 * half, dark.darkened(0.36))
	for index in 26:
		var edge = 58 * index - int(fmod(t * 600, 58)) - 32
		for k in 12:
			v.box(
				edge - 3 * k,
				mid - half + floori(2 * half * k / 12.0),
				28,
				ceilf(2 * half / 12.0),
				Color(0, 0, 0, 0.12)
			)
	for i in 31:
		var y = mid + roundi(half * (((i * 37) % 30) / 16.0 - 0.94))
		var x = posmod(i * 411 + roundi(t * (1150 + (i % 5) * 340)), 1470) - 180
		if side:
			x = 1200 - x
		v.box(x, y, 40 + i % 7 * 21, 2 if i % 4 else 5, Color(1, 1, 0.85, 0.25))
	if scale < 0.22:
		return
	if high:
		_crest(v, side, t, co.portrait)
	var face_x = (139 if side == 0 else 849) - swing
	v.box(face_x - 10, mid - 155, 312, 312, INK)
	v.face(face_x, mid - 146, 292, co, team)
	for i in 3:
		v.box(face_x - 8 + i * 8, mid - 154, 58 - i * 8, 4, GOLD)
		v.box(face_x + 241, mid + 150 - i * 4, 57 - i * 8, 4, GOLD)
	var x = (499 if side == 0 else 171) + swing
	v.tag(x, mid - 103, "超级技" if high else "普通技", GOLD if high else AQUA, 110)
	v.txt(x + 127, mid - 90, co.title + "  /  " + co.name, 22, WHITE, 1, 0, 482, 4)
	v.txt(x - 2, mid - 18, event.effect, 59, CREAM, 1, 0, 625, 7)
	v.box(x, mid + 30, 618, 3, team)
	var hint = ability.desc
	if hint.count("。") == 2 and v.regular.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x > 620:
		var pivot = hint.find("。") + 1
		if v.regular.get_string_size(hint.left(pivot), HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x <= 620:
			hint = hint.left(pivot) + "\n" + hint.substr(pivot)
	v.lines(x, mid + 64, hint, 620, 22, WHITE, 30, 2)
	v.button(544, 644, 192, 45, v.key_text("Enter") + "   跳过", "skip", v.act.bind("accept"), false, GOLD, 18)


static func _crest(v, side, t, portrait):
	var x = 284 if not side else 995
	var spokes = 13 + int(portrait) % 5
	for i in spokes:
		var angle = TAU * i / spokes + t * 0.61
		var reach = 170 + int((i * 89 + int(portrait) * 51) % 80)
		var dir = Vector2.from_angle(angle)
		var tip = Vector2(x, 383) + dir * reach
		if (side == 0 and tip.x > 477) or (side == 1 and tip.x < 803):
			continue
		var stem = Vector2(x, 383) + dir * 120
		v.draw_line(stem.round(), tip.round(), Color(1, 0.94, 0.57, 0.54), 3)
		if i % 3 == 0:
			v.box(tip.x - 2, tip.y - 9, 4, 18, GOLD)
			v.box(tip.x - 9, tip.y - 2, 18, 4, CREAM)


static func _supplied(v, co, power, event, t, high):
	var edition = Ink.Edition
	var entry = smoothstep(0, .15, t) - smoothstep(.86, 1, t)
	var center = 378
	var h = roundi(200 * entry)
	var shade = edition.shade(edition.faction(co))
	var color = GOLD if high else shade.lightened(.48)
	var x = roundi((1.0 - entry) * 1280)
	v.box(0, center - h - 9, 1280, 2 * h + 18, INK)
	v.box(0, center - h - 4, 1280, 2 * h + 8, color)
	if h < 5:
		return
	v.box(0, center - h, 1280, h * 2, shade.darkened(.55))
	v.draw_texture_rect_region(
		edition.face(co, "cut"), Rect2(x, center - h, 1280, 2 * h), Rect2(0, 100 - h * .5, 640, h)
	)
	v.box(0, center - h, 685, 2 * h, Color("07172be5"))
	for i in 36:
		v.box(685 + 6 * i, center - h, 6, 2 * h, Color(.028, .09, .17, .88 - i * .025))
	for i in 15:
		var rx = posmod(roundi(t * 1200) + i * 117, 1420) - 170
		var y = center + (-1 if i % 2 else 1) * (h - 3 - i % 4 * 5)
		v.box(rx, y, 45 + i * 11, 2 + i % 3, Color(1, 1, .96, .73))
	if entry < .72:
		return
	var left = 52 - roundi((1.0 - entry) * 900)
	var meteor = power.effects.any(func(effect): return effect.kind == "meteor_blast")
	var icon = edition.picture("vfx/8" if meteor else "vfx/7")
	if high:
		var zoom = roundi(150 + 80 * smoothstep(.11, .4, t))
		v.draw_texture_rect(
			icon, Rect2(left + 517 - zoom * .5, center - zoom * .5, zoom, zoom), false, Color(1, 1, 1, .19)
		)
	v.draw_texture_rect(edition.flag(edition.faction(co)), Rect2(left, center - 159, 72, 72), false)
	v.txt(left + 89, center - 135, co.name, 31, WHITE, 1, 0, 260, 4)
	v.txt(
		left + 90,
		center - 99,
		edition.label(edition.faction(co)) + "  /  " + co.title,
		17,
		shade.lightened(.58),
		1,
		0,
		514
	)
	v.tag(
		left + 443, center - 151, "终极技" if Ink.Edition.ultimate(co) else "超级技" if high else "普通技", color, 123
	)
	v.txt(left, center - 26, event.effect, 59, CREAM, 1, 0, 570, 6)
	v.txt(left + 4, center + 35, power.get("reference", "").to_upper(), 21, color, 2, 0, 592)
	v.box(left, center + 62, 610, 3, color)
	v.lines(left + 4, center + 101, power.desc, 625, 21, WHITE, 31, 2)
	v.button(544, 650, 192, 46, v.key_text("Enter") + "   跳过", "skip", v.act.bind("accept"), false, GOLD, 18)
