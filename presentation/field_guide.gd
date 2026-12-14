extends RefCounted
## Views for formation colors, officer files and the full-height art gallery.
const Ink = preload("res://presentation/ink.gd")
const E = Ink.Edition
const C = Ink.CREAM
const D = Ink.DIM
const G = Ink.GOLD
const W = Ink.WHITE
const A = Ink.AQUA
const N = Ink.INK


static func divisions(v):
	for k in 5:
		var x = 161 + 129 * k
		var n = k + 1
		var active = E.teams[v.side] == n
		var enabled = v.lead_for(n) >= 0
		var id = "nation" + str(n)
		var shade = E.shade(n)
		var edge = G if active else C if v.hot == id else shade
		v.card(x, 516, 119, 122, shade.darkened(0.43) if active else Ink.BASE, edge, false, 7)
		v.box(x + 7, 522, 105, 3, shade)
		v.draw_texture_rect(
			E.flag(n), Rect2(x + 27, 529, 65, 65), false, W if enabled else D.darkened(.52)
		)
		v.txt(x + 59, 610, E.label(n), 17, G if active else W if enabled else D, 1, 1, 110)
		if enabled:
			v.hotspot(Rect2(x, 516, 119, 122), id, v.inspect_team.bind(n))
	v.button(202, 658, 181, 55, "切换军团  " + v.key_text("Z"), "next-army", v.next_team, false, A, 18)


static func flag_label(v, c):
	var n = E.faction(c)
	var x = 161
	v.card(x, 516, 377, 122, Ink.BASE, Ink.EDGE, false)
	v.draw_texture_rect(E.flag(n), Rect2(x + 13, 532, 88, 88), false)
	v.txt(x + 118, 542, E.label(n) + "   /   " + E.label(n, true), 19, Ink.TEAMS[v.side], 1, 0, 250)
	v.button(x + 118, 568, 240, 48, "人物立绘    " + v.key_text("P"), "art", v.toggle_art, false, C, 18)


static func skills(v, c, x, y, width):
	var single = E.ultimate(c)
	for i in range(1 if single else 2):
		var key = c.skill if not i else c.get("super_skill", "")
		var ability = v.doc.data.skills.get(key, {})
		var yy = y + 139 * i
		var id = "watch" + str(i)
		var tone = G if i or single else A
		v.card(x, yy, width, 130, Ink.BASE, C if v.hot == id else N, false)
		if not ability:
			v.txt(x + 19, yy + 65, "未配备超级技", 18, D)
			continue
		v.box(x + 3, yy + 10, 3, 110, tone)
		v.tag(
			x + 15,
			yy + 12,
			("终极技 " if single else "超级技 " if i else "普通技 ") + v.key_text("Z" if i else "E"),
			tone,
			91
		)
		v.txt(x + 119, yy + 26, ability.name, 20, C, 1, 0, width - 211)
		v.txt(x + width - 14, yy + 26, "%d 能量" % ability.cost, 16, tone, 1, 2, 75)
		var ref = ability.get("reference", "")
		if ref:
			v.txt(x + 19, yy + 56, ref.to_upper(), 14, tone, 2, 0, width - 39)
		v.lines(
			x + 19, yy + (83 if ref else 62), ability.desc, width - 37, 16, W, 22, 2 if ref else 3
		)
		v.hotspot(Rect2(x, yy, width, 130), id, v.rehearse.bind(bool(i)))
	if single:
		v.draw_texture_rect(E.picture("vfx/8"), Rect2(x + 16, y + 146, 101, 101), false)
		v.txt(x + 135, y + 180, "单一终极技", 20, C, 1)
		v.txt(x + 135, y + 218, "蓄满后可发动", 17, D)


static func officer(v, c):
	var n = E.faction(c)
	var color = E.shade(n).lightened(.47)
	v.card(849, 138, 377, 158, Ink.BASE, N, false, 7)
	if c.has("portrait_png"):
		v.face(858, 148, 134, c, color)
	else:
		v.box(855, 145, 141, 144, E.shade(n).darkened(.47))
		v.draw_texture_rect_region(E.face(c, "art"), Rect2(855, 145, 141, 144), E.bust(c))
		v.box(855, 285, 141, 4, color)
	v.hotspot(Rect2(849, 138, 377, 158), "art", v.toggle_art)
	v.txt(1013, 169, c.name, 24, C, 1, 0, 199)
	var reference = c.get("reference", "")
	v.txt(
		1014,
		204,
		E.label(n, true) + ("   /   " + reference if reference else ""),
		17,
		color,
		1,
		0,
		197
	)
	v.lines(1014, 237, c.title, 200, 16, W, 23, 2)
	v.txt(852, 321, "常驻   " + v.Catalog.specialty(c), 17, A, 1, 0, 370)
	skills(v, c, 849, 349, 377)


static func full(v, c):
	v.dim()
	var n = E.faction(c)
	var color = E.shade(n).lightened(.40)
	v.box(0, 0, 1280, 800, N)
	v.draw_texture_rect(v.COAST, Rect2(0, -26, 1280, 854), false, Color(1, 1, 1, .16))
	v.box(0, 0, 626, 800, Color(E.shade(n).darkened(.58), .63))
	v.draw_texture_rect(E.flag(n), Rect2(71, 151, 470, 470), false, Color(1, 1, 1, .16))
	for bar in 6:
		v.box(584 + bar * 7, 0, 3, 800, Color(color, .12 + bar * .07))
	v.box(625, 0, 3, 800, color)
	if c.has("portrait_png"):
		v.face(83, 148, 444, c, color)
	else:
		v.draw_texture_rect(E.face(c, "art"), Rect2(7, 19, 608, 760), false)
	v.txt(38, 46, "%02d  /  %02d" % [v.cursors[1] + 1, v.ids[1].size()], 26, C, 2, 0, 152, 4)
	v.draw_texture_rect(E.flag(n), Rect2(673, 51, 106, 106), false)
	v.txt(799, 82, E.label(n) + "   /   " + E.label(n, true), 22, color, 1)
	v.txt(799, 130, c.name, 41, C, 1, 0, 397)
	v.txt(680, 198, c.title, 23, W, 1, 0, 495)
	v.txt(681, 244, "常驻   " + v.Catalog.specialty(c), 19, A, 1, 0, 505)
	var track = E.tune(c.get("track", E.data.people[int(c.portrait) % 19][3]))
	v.txt(681, 290, "主题曲   " + E.data.music[track][0], 18, G, 1, 0, 506)
	skills(v, c, 676, 332, 540)
	v.button(676, 648, 122, 51, "‹  上一位", "previous", v.act.bind("left"), false, C, 18)
	v.button(810, 648, 122, 51, "下一位  ›", "next", v.act.bind("right"), false, C, 18)
	v.button(945, 648, 271, 51, "选为指挥官   " + v.key_text("Enter"), "confirm", v.confirm, true, G, 19)
	v.button(1100, 40, 136, 39, "返回  " + v.key_text("Esc"), "leave", v.toggle_art, false, C, 17)
	v.txt(
		676,
		744,
		"左右切换人物     " + v.key_text("E") + " / " + v.key_text("Z") + "  试演技能",
		17,
		D,
		1,
		0,
		535
	)


static func showcase(v, d):
	if d.has("red_png" if v.side else "blue_png"):
		return v.pieces.for_unit(d, v.side)
	var art = E.figure(d.sprite, v.side, "show")
	return art if art else v.pieces.for_unit(d, v.side)


static func quote_panel(v, row):
	var n = E.teams[v.side]
	var shade = E.shade(n)
	v.card(853, 119, 398, 425, Ink.BASE, Ink.EDGE, false, 7)
	v.draw_texture_rect(E.flag(n), Rect2(882, 144, 334, 334), false, Color(1, 1, 1, .12))
	v.box(857, 124, 390, 4, shade)
	v.draw_texture_rect(E.flag(n), Rect2(872, 140, 52, 52), false)
	v.txt(944, 164, E.label(n) + "   /   " + E.label(n, true), 21, Ink.TEAMS[v.side], 1, 0, 270)
	v.draw_texture_rect(showcase(v, row), Rect2(924, 187, 256, 256), false)
	v.txt(1052, 463, row.name, 25, C, 1, 1, 362)
	v.txt(
		1052,
		507,
		(
			"%s   /   %s   /   机动 %d     射程 %d–%d"
			% [
				row.get("reference", v.TITLE[row.domain]),
				v.MOTIF[row.move_type],
				row.speed,
				row.min,
				row.max
			]
		),
		17,
		D,
		1,
		1,
		365
	)
