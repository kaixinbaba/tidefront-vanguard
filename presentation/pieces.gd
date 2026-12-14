extends "res://presentation/pixels.gd"
## Individual 32 px map pieces. Paint the lit side once, then mirror for the other shore.
const CYAN = Color("48e7ee")
const DEEP = Color("101932")
const SEA_GLASS = Color("157490")
const AMBER = Color("f58134")
const OLIVE = Color("4b5360")
const Edition = preload("res://core/edition.gd")
var cache = {}
var beat = 0


func for_unit(def: Dictionary, side: int, frame = 0, mini = false, spent = false):
	var custom = preload("res://core/artwork.gd").get_texture(
		def, "blue_png" if side == 0 else "red_png", maxi(0, frame)
	)
	if custom:
		return custom
	if Edition.enabled:
		var mode = (
			"spent"
			if spent
			else ("small" if mini else "still") if frame < 0 else ("mini" if mini else "idle")
		)
		var art = Edition.figure(def.sprite, side, mode, frame)
		if art:
			return art
	return piece(def.sprite, side, frame)


func piece(sprite: String, side: int, frame = 0):
	if Edition.enabled:
		var supplied = Edition.figure(sprite, side, "idle", frame)
		if supplied:
			return supplied
	var key = [sprite, side, frame % 2]
	if not cache.has(key):
		cache[key] = ImageTexture.create_from_image(icon(sprite, side, frame))
	return cache[key]


func icon(sprite: String, side: int, frame = 0):
	start(side)
	beat = frame % 2
	match sprite:
		"scout", "ranger", "otter", "mason":
			_crew(sprite)
		"bastion", "lobber", "prism", "ram", "sol", "veil":
			_tracked(sprite)
		"rover", "tender", "coach", "meteor":
			_road(sprite)
		"kite", "manta", "swift":
			_wings(sprite)
		"lift", "wasp":
			_rotor(sprite)
		"halo":
			_balloon()
		"skiff", "whale", "coral", "ferryboat", "dock", "eel":
			_boat(sprite)
	if side == 1:
		canvas.flip_x()
	return canvas


func _shadow(x = 15, y = 26, rx = 13):
	oval(x, y, rx, 3, "16203470")
	oval(x, y, rx - 3, 2, "0c163a66")


func _plate(x, y, w, h):
	slab(x, y, w, h, ramp[0], DEEP)
	r(x + 1, y + 1, w - 3, h - 3, ramp[1])
	r(x + 2, y + 1, w - 5, maxi(1, int((h - 1) / 2)), ramp[2])
	r(x + 2, y + 1, w - 5, 1, ramp[3])
	p(x + 1, y + 2, IVORY)


func _glass(x, y, w, h):
	slab(x, y, w, h, SEA_GLASS, DEEP)
	r(x + 1, y + 1, w - 2, maxi(1, h - 4), CYAN)
	r(x + 2, y + 1, 2, 1, LIGHT)
	p(x + 1, y + 2, LIGHT)
	p(x + w - 3, y + h - 2, CYAN)


func _wheel(x, y, rx):
	oval(x, y, rx, rx, DEEP)
	oval(x, y, rx - 1, rx - 1, DARK)
	oval(x, y, rx - 2, rx - 2, METAL)
	r(x - 1, y - 1, 2, 2, GLINT)
	p(x - 1, y - 1, LIGHT)
	p(x + 1, y + 1, INK)
	r(x - 1, y - rx + 1, 3, 1, METAL)


func _crew(kind):
	_shadow(15, 27, 11)
	var y = beat
	# Boots and cross-body satchel read even at minimum scale.
	for x in [8, 17]:
		slab(x, 19, 7, 8, DARK, DEEP)
		r(x + 1, 21, 4, 2, ramp[1])
		slab(x - 1, 24, 9, 5, INK, DEEP)
		r(x + 1, 25, 4, 1, METAL)
		p(x + 5, 26, GLINT)
	_plate(8, 13 + y, 14, 11)
	slab(4, 12 + y, 6, 11, "60584a", DEEP)
	r(5, 13 + y, 4, 3, "b89a64")
	r(6, 19 + y, 2, 2, GOLD)
	if kind == "scout":
		stroke(5, 14 + y, 3, 4 + y, 1, INK)
		slab(1, 2 + y, 5, 4, GOLD)
		stroke(12, 16 + y, 3, 16 + beat * 3, 3, AMBER)
		stroke(12, 16 + y, 3, 16 + beat * 3, 1, GOLD)
	if kind == "ranger":
		stroke(8, 14 + y, 22, 2 + y, 7, DEEP)
		stroke(8, 14 + y, 22, 3 + y, 5, METAL)
		slab(21, 2 + y, 9, 7, DARK)
		r(26, 3 + y, 2, 4, GOLD)
		r(28, 4 + y, 1, 2, IVORY)
	slab(10, 7 + y, 15, 11, "a85439", DEEP)
	r(14, 10 + y, 10, 6, "ffb770")
	r(17, 11 + y, 7, 4, "ffdaa2")
	r(20, 10 + y, 2, 4, DEEP)
	p(21, 10 + y, LIGHT)
	r(21, 15 + y, 2, 1, "934737")
	r(12, 17 + y, 10, 2, GOLD)
	oval(14, 8 + y, 10, 7, DEEP)
	oval(14, 8 + y, 9, 6, ramp[0])
	oval(14, 7 + y, 8, 5, ramp[1])
	oval(14, 6 + y, 7, 4, ramp[2])
	r(11, 3 + y, 5, 1, ramp[3])
	p(10, 4 + y, LIGHT)
	r(13, 10 + y, 10, 4, "ffbc79")
	r(20, 10 + y, 2, 4, DEEP)
	r(14, 11 + y, 3, 3, "d68153")
	slab(13, 8 + y, 15, 3, ramp[3], DEEP)
	r(6, 8 + y, 11, 2, ramp[1])
	r(16, 3 + y, 3, 5, IVORY if kind == "scout" else GOLD)
	oval(10, 12 + y, 4, 4, DEEP)
	oval(10, 12 + y, 3, 3, ramp[1])
	r(9, 10 + y, 2, 3, ramp[3])
	if kind == "mason":
		oval(16, 6 + y, 9, 5, DEEP)
		oval(16, 6 + y, 8, 4, AMBER)
		oval(15, 6 + y, 7, 4, GOLD)
		r(13, 3 + y, 4, 2, IVORY)
		slab(7, 7 + y, 21, 4, GOLD, DEEP)
		r(16, 3 + y, 2, 5, AMBER)
		stroke(20, 22 + y, 28, 10 + y, 3, DEEP)
		stroke(21, 22 + y, 29, 10 + y, 1, GLINT)
		slab(24, 9 + y, 8, 6, METAL)
		r(27, 8 + y, 2, 4, DEEP)
		r(25, 13 + y, 5, 1, IVORY)
	elif kind == "scout":
		slab(18, 16 + y, 11, 6, DARK, DEEP)
		r(26, 17 + y, 2, 4, CYAN)
		r(14, 7 + y, 2, 1, IVORY)
		r(22, 17 + y, 2, 3, GLINT)
	elif kind == "otter":
		oval(15, 21, 12, 5, DEEP)
		oval(15, 21, 11, 4, AMBER)
		oval(15, 20, 7, 2, ramp[1])
		for dx in [6, 21]:
			r(dx, 20, 3, 4, IVORY)
		_glass(14, 9 + y, 12, 6)
		slab(5, 5 + y, 4, 11, GOLD)
	else:
		_glass(15, 9 + y, 11, 5)
		slab(18, 16 + y, 12, 6, DARK, DEEP)
		r(26, 17 + y, 3, 4, AMBER)
		r(20, 17 + y, 5, 1, GLINT)
	_plate(10, 17 + y, 8, 7)
	r(12, 19 + y, 3, 2, IVORY)
	slab(17, 19 + y, 6, 5, "ffbc77", DEEP)


func _tracked(kind):
	_shadow()
	var big = kind in ["ram", "sol"]
	var x = 1 if big else 3
	var w = 29 if big else 24
	slab(x, 17, w, 11, DEEP, DEEP)
	r(x + 2, 20, w - 4, 5, METAL)
	for i in 5 if big else 4:
		_wheel(x + 4 + 5 * i, 24, 3)
	for k in range(x + 3, x + w - 3, 4):
		r(k, 27, 2, 1, METAL)
	_plate(x, 14, w, 8)
	r(x + 2, 18, w - 7, 2, ramp[0])
	r(x + 4, 18, 7, 1, ramp[3])
	r(x + w - 5, 16, 3, 2, IVORY)
	slab(x + w - 8, 19, 6, 3, METAL)
	if kind == "sol":
		# An amber eclipse with two orbiting lights, set between tall side fins.
		_plate(2, 6, 8, 12)
		_plate(19, 6, 8, 12)
		for j in [4, 21]:
			r(j, 8, 2, 7, IVORY)
		slab(16, 9, 15, 6, ramp[2], DEEP)
		r(22, 11, 8, 2, IVORY)
		slab(26, 8, 5, 8, ramp[0], DEEP)
		r(28, 9, 1, 6, GOLD)
		oval(13, 10, 10, 9, DEEP)
		oval(13, 10, 8, 8, AMBER)
		oval(13, 9, 8, 7, GOLD)
		oval(13, 10, 6, 6, ramp[0])
		oval(13, 10, 4, 4, ramp[2])
		r(11, 9, 6, 2, IVORY)
		r(13, 7, 2, 6, LIGHT)
		r(6 + 3 * beat, 4 - 2 * beat, 4, 2, LIGHT)
		r(17 - 3 * beat, 14 + 2 * beat, 3, 2, IVORY)
		for i in 4:
			slab(2 + 7 * i, 17, 7, 6, ramp[1], DEEP)
			r(3 + 7 * i, 18, 5, 2, ramp[3])
	elif kind == "veil":
		_plate(5, 11, 18, 8)
		_glass(16, 13, 10, 6)
		for i in 3:
			var u = 2 + 6 * i
			stroke(u, 11, u + 5, 2, 6, DEEP)
			stroke(u + 1, 11, u + 6, 2, 4, ramp[2])
			stroke(u + 1, 12, u + 6, 3, 1, ramp[3])
			slab(u + 4, 1, 7, 6, DEEP, DEEP)
			r(u + 5, 2, 5, 3, CYAN if (beat + i) % 2 else IVORY)
			r(u + 6, 2, 2, 1, LIGHT)
		slab(6, 13, 9, 6, DARK)
		r(8 + 2 * beat, 15, 3, 2, GOLD)
		r(26, 8, 1, 7, DEEP)
		r(25, 7, 3, 3, GOLD if beat else CYAN)
	elif big:
		_plate(2, 9, 21, 10)
		_plate(4, 5, 17, 9)
		_plate(7, 3, 11, 4)
		for y in [8, 13]:
			slab(17, y, 14, 5, DARK, DEEP)
			r(18, y + 1, 10, 1, ramp[3])
			r(27, y, 4, 5, DEEP)
			r(28, y + 1, 2, 3, GOLD)
		_plate(12, 8, 9, 9)
		for a in [3, 7, 11, 15]:
			slab(a, 16, 5, 7, ramp[1], DEEP)
			r(a + 1, 17, 3, 2, ramp[3])
		r(6, 8, 3, 6, IVORY)
		r(10, 8, 1, 6, GOLD)
		slab(16, 5, 6, 4, CYAN)
		r(17 + beat * 2, 6, 2, 2, LIGHT)
	elif kind == "bastion":
		r(6, 4, 1, 11, DEEP)
		r(6, 4, 5, 2, ramp[3] if beat else GOLD)
		_plate(5, 10, 16, 8)
		_plate(8, 7, 14, 10)
		_plate(10, 5, 8, 4)
		slab(16, 10, 14, 5, DARK, DEEP)
		r(17, 11, 12, 1, GLINT)
		slab(26, 9, 5, 7, METAL, DEEP)
		r(29, 10, 1, 4, GOLD)
		slab(10, 9, 6, 6, ramp[1], ramp[0])
		r(11, 11, 4, 2, IVORY)
		r(12, 10, 2, 4, IVORY)
		r(20, 17, 4, 1, ramp[3])
	elif kind == "lobber":
		_plate(4, 10, 10, 8)
		stroke(8, 12, 20, 2, 8, DEEP)
		stroke(9, 13, 21, 3, 6, ramp[1])
		stroke(9, 12, 21, 2, 3, ramp[2])
		stroke(11, 10, 20, 2, 1, ramp[3])
		stroke(16, 5, 21, 10, 3, GOLD)
		stroke(21, 1, 26, 6, 3, DEEP)
		stroke(22, 2, 26, 6, 1, GLINT)
		oval(13, 15, 4, 4, DEEP)
		oval(13, 15, 3, 3, METAL)
		r(12, 13, 2, 3, GLINT)
		r(5, 11, 4, 2, ramp[3] if beat else GOLD)
	else:
		_plate(5, 10, 15, 8)
		for i in [0, 7]:
			stroke(8 + i, 11, 15 + i, 3, 6, DEEP)
			stroke(9 + i, 12, 16 + i, 4, 4, ramp[1])
			stroke(9 + i, 12, 16 + i, 4, 1, GLINT)
			slab(14 + i, 2, 7, 6, CYAN if beat else ramp[3], DEEP)
			r(16 + i, 3, 3, 2, LIGHT)
		_glass(7, 12, 9, 5)
		r(4, 5, 1, 7, DEEP)
		r(2, 5, 5, 2, GOLD)


func _road(kind):
	_shadow()
	var truck = kind in ["meteor", "coach"]
	_plate(2, 15, 28, 9)
	_plate(15, 9, 11, 11)
	_glass(17, 11, 9, 6)
	r(21, 12, 1, 4, INK)
	_plate(23, 15, 7, 6)
	r(26, 17, 3, 2, GOLD)
	r(26, 19, 2, 1, IVORY)
	if kind == "tender":
		slab(1, 6, 16, 16, IVORY, DEEP)
		r(2, 7, 14, 2, LIGHT)
		r(2, 18, 14, 3, ramp[2])
		# Spanner insignia.
		stroke(6, 15, 11, 10, 3, "238675")
		slab(9, 9, 6, 5, "39b798", "217c75")
		r(12, 9, 2, 2, IVORY)
		slab(17, 6, 8, 4, "ff6446" if beat else CYAN)
	elif kind == "coach":
		_plate(1, 8, 17, 13)
		slab(2, 6, 15, 5, GLINT, DEEP)
		r(4, 7, 10, 1, IVORY)
		for x in [4, 8, 12]:
			slab(x, 11, 4, 5, CYAN, DEEP)
			r(x + 1 + beat, 12, 1, 2, LIGHT)
		r(3, 17, 12, 2, IVORY)
	elif kind == "meteor":
		_plate(3, 10, 13, 11)
		slab(12, 5, 10, 4, GLINT, DEEP)
		for i in range(9):
			var x = 2 + i
			var y = 8 - int(i * 0.55)
			r(x, y, 8, 10, DEEP)
			r(x + 1, y + 1, 6, 7, ramp[2] if i % 4 == 0 else ramp[1])
		for i in range(3):
			stroke(4 + i * 3, 9 + i * 3, 14 + i * 3, 3 + i * 3, 2, DEEP)
			stroke(4 + i * 3, 9 + i * 3, 14 + i * 3, 3 + i * 3, 1, ramp[3])
		slab(12, 3, 8, 7, DARK)
		for x in [13, 16]:
			for y in [4, 7]:
				r(x, y, 2, 2, GOLD if beat else AMBER)
		_glass(19, 12, 7, 5)
	else:
		stroke(6, 15, 4, 4, 1, DEEP)
		slab(2, 3, 5, 4, IVORY if beat else GOLD)
		_plate(3, 11, 13, 9)
		_plate(9, 8, 12, 10)
		_glass(11, 10, 10, 6)
		_plate(8, 6, 8, 5)
		_wheel(6, 16, 4)
		r(11, 18, 8, 2, IVORY)
	slab(2, 20, 28, 4, ramp[1], DEEP)
	for x in [6, 14, 24] if truck else [8, 23]:
		_wheel(x, 24, 4)
		r(x - 2, 20, 5, 1, ramp[3])


func _wings(kind):
	_shadow(16, 27, 10)
	var heavy = kind == "manta"
	var fast = kind == "swift"
	if heavy:
		_bomber()
		return
	for sign in [-1, 1]:
		# Swept vs. straight wings and a recognizable twin tail.
		for i in 13:
			var y = 14 + sign * i
			var x = 12 - int(i * (0.82 if fast else 0.48))
			var span = 11 - int(i * (0.52 if fast else 0.33))
			r(x - 1, y, span, 1, DEEP)
			if i < 12:
				r(x, y, span - 2, 1, ramp[2] if i not in [8, 9] else IVORY)
				p(x + span - 3, y, ramp[3])
				p(x, y, ramp[0])
				if fast:
					p(x + 1, y, GOLD)
		if fast:
			stroke(7, 13, 1, 12 + 6 * sign, 4, DEEP)
			stroke(7, 13, 2, 13 + 6 * sign, 2, ramp[2])
			slab(2, 12 + 3 * sign, 9, 5, DARK)
			r(beat, 13 + 3 * sign, 5 - beat, 2, GOLD)
	if fast:
		slab(6, 10, 18, 9, DEEP)
		for i in 9:
			var x = 20 + i
			var h = 4 - int(i * 0.5)
			r(x, 14 - h, 4, 2 * h + 1, DEEP)
			r(x, 15 - h, 3, 2 * h - 1, IVORY)
		r(8, 11, 13, 7, ramp[2])
		r(6, 14, 9, 2, IVORY)
		_glass(15, 11, 10, 7)
		r(11, 11, 3, 7, ramp[0])
		r(12, 11, 2, 7, GOLD)
		return
	stroke(6, 11, 2, 5, 4, DEEP)
	stroke(6, 12, 3, 6, 2, ramp[2])
	r(2, 6, 3, 2, GOLD)
	slab(2, 10, 26, 10, DEEP, DEEP)
	slab(9, 11, 22, 8, IVORY, DEEP)
	r(3, 11, 16, 6, ramp[2])
	r(5, 11, 13, 1, ramp[3])
	r(5, 16, 18, 2, ramp[1])
	_glass(15, 8, 11, 7)
	r(6, 12, 2, 5, IVORY)
	var radius = 5 if beat else 9
	r(28, 14 - radius, 2, radius * 2 + 1, DEEP)
	slab(26, 12, 6, 5, GOLD)
	p(28, 13, LIGHT)


func _bomber():
	# Thick flying wing, two separate nacelles and a stepped glass nose.
	for direction in [-1, 1]:
		for i in 13:
			var x = 3 + int(i * 0.18)
			var w = 24 - int(i * 1.45)
			var y = 14 + i * direction
			r(x, y, w, 1, DEEP)
			if i < 12:
				r(x + 1, y, w - 3, 1, ramp[1])
				r(x + 3, y, w - 6, 1, ramp[2])
				r(x + w - 4, y, 2, 1, ramp[3])
				if i in [9, 10]:
					r(x + 1, y, w - 3, 1, IVORY)
		var h = 14 + direction * 6
		slab(0, h - 2, 14, 6, DARK, DEEP)
		r(2, h - 1, 9, 2, METAL)
		r(1, h - 1, 2, 3, AMBER if beat else GOLD)
		_plate(7, h - 2, 11, 6)
	slab(6, 10, 25, 10, DEEP, DEEP)
	r(9, 10, 17, 8, ramp[0])
	r(8, 11, 20, 6, ramp[2])
	r(8, 11, 15, 1, ramp[3])
	r(12, 13, 10, 2, IVORY)
	_glass(19, 10, 10, 7)
	r(23, 11, 1, 5, INK)
	slab(27, 13, 5, 5, IVORY, DEEP)
	slab(7, 12, 6, 5, DARK)
	r(8, 13, 3, 1, GLINT)


func _rotor(kind):
	_shadow(15, 28, 11)
	var twin = kind == "lift"
	for x in [8, 23] if twin else [17]:
		slab(x - 2, 5, 5, 9, DARK, DEEP)
		r(x - 1, 7, 1, 4, GLINT)
		var half = (5 if beat else 8) if twin else (9 if beat else 15)
		stroke(x - half, 4 + beat, x + half, 5 - beat, 2, DEEP)
		stroke(x - half + 1, 4 + beat, x + half, 5 - beat, 1, GLINT)
		slab(x - 2, 3, 5, 4, ramp[2], DEEP)
	if twin:
		_plate(2, 10, 27, 12)
		_plate(4, 8, 9, 6)
		_plate(19, 8, 8, 7)
		r(3, 18, 23, 2, IVORY)
		for k in [5, 9, 13]:
			slab(k, 13, 4, 5, CYAN, DEEP)
		_glass(19, 11, 10, 7)
		r(22, 12, 1, 5, INK)
		for x in [6, 20]:
			slab(x, 20, 6, 6, METAL)
			r(x + 1, 24, 5, 2, INK)
	else:
		stroke(3, 9, 15, 16, 5, DEEP)
		stroke(4, 10, 16, 17, 3, ramp[2])
		slab(1, 7, 6, 7, ramp[1], DEEP)
		stroke(1, 9 + beat * 4, 6, 13 - beat * 4, 2, DEEP)
		stroke(2, 9 + beat * 4, 6, 12 - beat * 4, 1, IVORY)
		for x in [14, 23]:
			r(x, 20, 2, 5, DEEP)
		r(11, 24, 16, 2, DEEP)
		r(26, 23, 2, 2, DEEP)
		oval(20, 16, 10, 7, DEEP)
		oval(20, 16, 9, 6, ramp[1])
		oval(19, 14, 8, 5, ramp[2])
		_glass(18, 10, 11, 9)
		r(21, 11, 1, 7, DEEP)
		slab(11, 16, 10, 6, ramp[0], DEEP)
		r(13, 17, 6, 2, GLINT)
		r(18, 18, 2, 2, GOLD)
		p(28, 19, IVORY)


func _balloon():
	_shadow(16, 28, 9)
	stroke(7, 13, 11, 21, 2, DARK)
	stroke(22, 13, 20, 22, 2, DARK)
	_plate(9, 18, 15, 7)
	_glass(16, 18, 8, 5)
	r(10, 21, 3, 2, GOLD if beat else LIGHT)
	slab(1, 3, 6, 14, ramp[1], DEEP)
	oval(16, 10, 15, 8, DEEP)
	oval(16, 10, 14, 7, ramp[0])
	oval(16, 9, 13, 6, ramp[1])
	oval(16, 8, 12, 5, ramp[2])
	r(7, 5, 15, 2, ramp[3])
	r(8, 5, 5, 1, LIGHT)
	for x in [10, 20]:
		r(x, 4, 2, 11, IVORY)
		r(x, 12, 2, 4, "c48c4b")
	r(5, 9, 22, 2, GOLD)
	slab(12, 6, 8, 8, ramp[1], DEEP)
	r(14, 8, 4, 4, IVORY)


func _wake():
	for x in [1, 6, 13, 20, 25]:
		var y = 25 + (x + beat) % 2
		r(x, y, 6, 1, LIGHT)
		r(x + beat, y + 1, 5, 1, CYAN)
		p(x + 1, y + 2, SEA_GLASS)
		p(x + 3, y + 2, IVORY)


func _boat(kind):
	_shadow(15, 25)
	if kind == "eel":
		slab(2, 12, 4, 12, ramp[1], DEEP)
		oval(16, 20, 15, 6, DEEP)
		oval(16, 20, 14, 5, DARK)
		oval(17, 19, 13, 4, ramp[0])
		r(7, 16, 19, 3, ramp[2])
		r(10, 15, 13, 1, ramp[3])
		r(4, 20, 23, 2, ramp[1])
		_plate(9, 9, 11, 9)
		_glass(13, 11, 7, 4)
		r(13, 4, 3, 6, DEEP)
		slab(13, 3, 7, 4, GOLD if beat else GLINT)
		for x in [11, 16, 21]:
			r(x, 20, 2, 2, CYAN)
		p(27, 18, LIGHT)
	elif kind == "ferryboat":
		_plate(2, 10, 11, 10)
		_glass(3, 11, 9, 5)
		slab(10, 14, 16, 8, METAL)
		for x in [12, 16, 20]:
			r(x, 15, 2, 5, GLINT)
		slab(24, 10, 6, 13, GOLD)
		for y in [12, 16]:
			r(25, y, 4, 2, INK)
		for y in [17, 21]:
			_plate(2, y, 28, 6)
			r(6, y + 2, 14, 1, IVORY)
		r(6, 5, 2, 5, INK)
		r(8, 5, 6, 3, IVORY if beat else ramp[2])
	else:
		var small = kind == "skiff"
		var x = 4 if small else 1
		for i in 9:
			var inset = int(i * 0.64)
			var startx = x + int(inset * 0.65)
			var w = 31 - x - inset * 2
			r(startx, 16 + i, w, 1, DEEP)
			if i > 0 and i < 8:
				r(startx + 1, 16 + i, w - 2, 1, ramp[2 if i <= 4 else 0])
				if i == 3:
					r(startx + 1, 16 + i, w - 2, 1, IVORY)
		_plate(6, 12, 13, 7)
		_glass(9, 8 if not small else 11, 10, 6)
		if small:
			stroke(6, 14, 3, 7, 2, DEEP)
			r(4, 7, 6, 3, GOLD)
			r(19, 14, 7, 3, ramp[1])
			r(20, 14, 4, 1, IVORY)
		elif kind == "dock":
			slab(4, 6, 12, 12, IVORY, DEEP)
			stroke(7, 14, 11, 9, 3, "267f6a")
			r(10, 9, 4, 3, "3eb597")
			stroke(18, 15, 23, 3, 4, DEEP)
			stroke(19, 15, 24, 4, 2, GOLD)
			slab(21, 3, 9, 4, GOLD)
			r(27, 6, 1, 6, DEEP)
			r(25, 10 + beat, 3, 3, DEEP)
		elif kind == "coral":
			r(10, 4, 2, 7, DEEP)
			stroke(5, 3, 15, 6, 3, DEEP)
			stroke(6, 4, 15, 7, 1, CYAN)
			slab(2, 9, 6, 8, ramp[1])
			for i in [0, 5]:
				stroke(16 + i, 12, 20 + i, 7, 5, DEEP)
				stroke(17 + i, 13, 21 + i, 8, 3, GLINT)
				r(21 + i, 8, 2, 2, IVORY)
		else:
			slab(3, 6, 6, 11, DARK)
			r(12, 2, 2, 6, DEEP)
			r(14, 2 + beat, 6, 3, ramp[2])
			r(14, 2 + beat, 4, 1, LIGHT)
			_plate(17, 12, 9, 6)
			stroke(20, 12, 27, 6, 4, DEEP)
			stroke(21, 13, 28, 7, 2, GLINT)
			r(20, 13, 3, 2, GOLD)
	_wake()
