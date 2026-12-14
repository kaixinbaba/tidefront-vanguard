extends "res://presentation/pixels.gd"
## Separate pixel poses for the side view. Authored strips and imported icons have priority.
const SHINE = Color("f0ffff")
const SKY = Color("65edec")
const LEMON = Color("ffda42")
const RUBBER = Color("142036")
const AMBER = Color("f88a38")
const RUST = Color("d06434")
var pose = 0
var poses = {}
const Edition = preload("res://core/edition.gd")


func frame(def, side, index, tiles):
	if def.has("red_png" if side else "blue_png"):
		return tiles.for_unit(def, side)
	if Edition.enabled:
		var art = Edition.figure(def.sprite, side, "stand", clampi(index, 0, 1))
		if art:
			return art
	var key = [def.sprite, side, index]
	if not poses.has(key):
		poses[key] = ImageTexture.create_from_image(pose_image(def, side, index))
	return poses[key]


func pose_image(def, side, index):
	canvas = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	ramp = TEAMS[side]
	pose = index
	match def.sprite:
		"scout", "ranger", "otter", "mason":
			_runner(def.sprite)
		"bastion", "prism", "lobber", "ram", "sol", "veil":
			_carriage(def.sprite)
		"rover", "tender", "meteor", "coach":
			_buggy(def.sprite)
		"kite", "manta":
			_plane(def.sprite)
		"whale", "skiff", "coral", "dock", "ferryboat", "eel":
			_ferry(def.sprite)
		"lift", "wasp":
			_rotor(def.sprite)
		"swift":
			_jet()
		"halo":
			_airship()
	if side:
		canvas.flip_x()
	return canvas


func r(x: int, y: int, w: int, h: int, color):
	if w < 1 or h < 1:
		return
	var rect = Rect2i(x, y, w, h).intersection(Rect2i(0, 0, 64, 64))
	if rect.has_area():
		canvas.fill_rect(rect, Color(color))


func _steel(x, y, w, h):
	slab(x, y, w, h, METAL, RUBBER)
	r(x + 1, y + 1, w - 2, 2, GLINT)
	r(x + 1, y + h - 3, w - 2, 2, DARK)


func _shell(x, y, w, h):
	slab(x, y, w, h, ramp[0], RUBBER)
	r(x + 2, y + 1, w - 6, h - 4, ramp[1])
	r(x + 2, y + 1, w - 6, maxi(2, int(h * 0.47)), ramp[2])
	r(x + 3, y + 1, w - 9, 1, ramp[3])
	r(x + 2, y + 2, 1, h - 5, ramp[3])
	r(x + w - 4, y + 3, 2, h - 7, ramp[1])
	r(x + 4, y + h - 3, w - 10, 1, ramp[0])


func _glass(x, y, w, h):
	slab(x, y, w, h, "13526a", RUBBER)
	r(x + 2, y + 1, w - 3, h - 4, "1f9eb4")
	r(x + 2, y + 1, w - 4, 2, SKY)
	r(x + 3, y + 1, maxi(2, int(w * 0.3)), 2, SHINE)
	r(x + w - 4, y + 3, 2, 1, SKY)


func _ground():
	oval(30, 54, 26, 4, "18243b77")
	oval(30, 53, 20, 3, "18243b7f")


func _runner(type):
	var visor = type in ["ranger", "otter"]
	var low = [0, 1, 3, 2, 5, 3][pose]
	var offset = [0, 1, 3, 0, -3, -2][pose]
	var x = 29 + offset
	var y = 29 + low
	_ground()
	for leg in 2:
		var count = [0, 4, 3, 2, 1, 2][pose]
		var boot = 18 + leg * 16 + (count if leg else -count)
		var toe = 49 - (3 if pose == 1 and leg == 0 else 0)
		stroke(x - 10 + leg * 12, y + 10, boot, toe - 2, 9, RUBBER)
		slab(boot + 1, 42 + low, 8, maxi(3, toe - 41 - low), METAL, RUBBER)
		slab(boot, toe, 13, 6, DARK, RUBBER)
		r(boot + 1, toe + 1, 6, 2, METAL)
		r(boot + 8, toe + 2, 3, 1, GLINT)
	# Pack and striped scarf behind the uniform.
	_steel(x - 19, y - 3, 13, 15)
	r(x - 17, y, 3, 8, ramp[1])
	r(x - 16, y + 1, 2, 3, ramp[3])
	r(x - 18, y + 8, 7, 1, GOLD)
	if type == "scout":
		stroke(x - 18, y + 1, x - 22, y - 16, 2, INK)
		slab(x - 23, y - 18, 4, 4, GOLD)
	_shell(x - 11, y - 4, 21, 18)
	slab(x - 11, y + 9, 21, 5, DARK)
	slab(x + 3, y + 9, 5, 5, LEMON)
	_steel(x - 11, y + 8, 6, 6)
	if type == "otter":
		slab(x - 10, y, 21, 10, RUST)
		r(x - 9, y + 1, 17, 4, "ffab39")
		r(x - 6, y + 1, 3, 6, IVORY)
		r(x + 5, y + 1, 3, 6, IVORY)
	var wave = 2 * (pose % 3)
	stroke(x - 2, y - 2, x - 20, y - 3 - wave, 4, RUST)
	stroke(x - 2, y - 2, x - 20, y - 4 - wave, 2, LEMON)
	# Face, ear protector, cap and high sun visor.
	slab(x - 6, y - 14, 21, 14, "b75c42", RUBBER)
	r(x - 2, y - 12, 15, 10, "f49561")
	r(x + 3, y - 11, 10, 7, "ffcc83")
	r(x + 12, y - 8, 4, 3, "ffcf97")
	r(x + 9, y - 4, 4, 1, "854240")
	oval(x, y - 15, 15, 11, RUBBER)
	oval(x, y - 15, 14, 10, ramp[0])
	oval(x - 1, y - 17, 12, 8, ramp[1])
	oval(x, y - 19, 10, 6, ramp[2])
	r(x - 5, y - 24, 9, 2, ramp[3])
	r(x + 2, y - 23, 3, 9, IVORY if type == "scout" else LEMON)
	r(x - 3, y - 11, 17, 7, "ee9c62" if not visor else "166783")
	if not visor:
		r(x + 7, y - 10, 4, 6, "ffcb82")
		r(x + 9, y - 9, 2, 4 if pose not in [4, 5] else 1, RUBBER)
		if pose in [4, 5]:
			r(x + 6, y - 8, 5, 1, INK)
	else:
		_glass(x + 1, y - 12, 16, 8)
	slab(x - 4, y - 15, 23, 5, ramp[2])
	r(x, y - 14, 15, 1, ramp[3])
	slab(x - 11, y - 15, 10, 11, ramp[1])
	oval(x - 7, y - 10, 4, 4, DARK)
	oval(x - 7, y - 10, 3, 3, GLINT)
	oval(x - 7, y - 10, 2, 2, METAL)
	slab(x - 8, y - 1, 20, 4, GOLD)
	var hand = Vector2i(x + [11, 6, 17, 13, 2, 5][pose], y + [4, 8, 0, 2, -5, -2][pose])
	_shell(x - 10, y + 1, 10, 9)
	stroke(x - 4, y + 3, hand.x, hand.y, 6, RUBBER)
	stroke(x - 4, y + 3, hand.x, hand.y, 4, ramp[2])
	_steel(hand.x, hand.y - 4, 10, 8)
	r(hand.x + 7, hand.y - 3, 2, 5, SKY if type != "ranger" else GOLD)
	slab(hand.x - 3, hand.y, 7, 6, "ffbd80")
	if type == "ranger":
		r(x - 6, y + 3, 5, 2, GOLD)
		_steel(x - 24, y - 11, 10, 14)
		stroke(x - 22, y - 9, x - 14, y - 19, 8, RUBBER)
		stroke(x - 21, y - 8, x - 13, y - 18, 5, METAL)
		slab(x - 17, y - 22, 10, 9, GOLD, RUBBER)
		r(x - 15, y - 19, 6, 3, DARK)
	elif type == "otter":
		slab(x - 17, y - 16, 5, 15, GLINT)
		slab(x - 19, y - 19, 9, 7, AMBER)
	elif type == "mason":
		oval(x + 1, y - 18, 15, 9, RUBBER)
		oval(x + 1, y - 18, 14, 8, RUST)
		oval(x + 1, y - 19, 13, 7, GOLD)
		slab(x - 13, y - 17, 33, 5, LEMON, RUBBER)
		r(x + 1, y - 25, 4, 10, RUST)
		r(x - 8, y - 24, 7, 2, IVORY)
		var sx = hand.x + 2
		var sy = hand.y
		var top = sx + [5, -4, 9, 6, -9, 0][pose]
		stroke(sx, sy, top, sy - 15, 5, RUBBER)
		stroke(sx + 1, sy, top + 1, sy - 15, 3, GLINT)
		_steel(top - 4, sy - 19, 11, 10)
		r(top - 1, sy - 19, 5, 6, RUBBER)
		r(top, sy - 19, 3, 5, ramp[1])
		slab(sx - 5, sy, 9, 6, "ffbd80")


func _rim(x, y, size):
	oval(x, y, size, size, RUBBER)
	oval(x, y, size - 1, size - 1, DARK)
	oval(x, y, size - 2, size - 2, METAL)
	oval(x, y, size - 3, size - 3, GLINT)
	oval(x, y, size - 4, size - 4, INK)
	r(x - 1, y - 1, 3, 3, ramp[1])
	r(x + pose % 3 - 1, y - 1, 2, 1, IVORY)


func _carriage(kind):
	_ground()
	var f = [0, -1, 1, 0, 2, 1][pose]
	var k = [0, 1, -3, 0, -4, -2][pose]
	slab(5, 37, 50, 17, DARK, RUBBER)
	r(8, 51, 41, 3, RUBBER)
	for x in range(8 + pose % 4, 52, 4):
		r(x, 51, 2, 2, METAL)
		r(x, 37, 2, 1, GLINT)
	for i in 5:
		_rim(11 + 9 * i, 45, 6)
	_shell(4, 30 + f, 49, 11)
	_shell(10, 26 + f, 32, 10)
	_steel(4, 28 + f, 12, 8)
	r(8, 30 + f, 1, 4, INK)
	r(11, 30 + f, 1, 4, INK)
	r(11, 36 + f, 24, 1, ramp[3])
	r(39, 36 + f, 8, 2, IVORY)
	r(47, 34 + f, 4, 3, GOLD)
	for i in 5:
		r(49 + i, 31 + i + f, 3, 2, ramp[0])
	if kind == "sol":
		_solar_crown(k, f)
		return
	if kind == "veil":
		_star_screen(k, f)
		return
	_steel(12 + k, 17 + f, 9, 11)
	_shell(17 + k, 14 + f, 23, 17)
	_shell(22 + k, 10 + f, 12, 6)
	r(25 + k, 12 + f, 6, 2, INK)
	r(18 + k, 22 + f, 19, 3, ramp[0])
	slab(21 + k, 19 + f, 8, 7, ramp[2])
	r(23 + k, 22 + f, 4, 1, SHINE)
	r(24 + k, 21 + f, 2, 3, SHINE)
	if kind == "ram":
		_shell(5 + k, 12 + f, 36, 20)
		_shell(12 + k, 6 + f, 24, 10)
		_glass(22 + k, 8 + f, 13, 6)
		for j in [10, 16]:
			r(j + k, 15 + f, 4, 15, IVORY)
			r(j + k, 25 + f, 4, 5, GLINT)
		for i in [13, 22]:
			_steel(31 + k, i + f, 30, 8)
			slab(55 + k, i + f, 8, 8, DARK, RUBBER)
			r(59 + k, i + f + 1, 3, 6, GOLD)
			r(38 + k, i + f + 1, 13, 2, SHINE)
		_shell(24 + k, 15 + f, 14, 15)
		slab(26 + k, 18 + f, 9, 9, "33465d")
		r(28 + k, 21 + f, 5, 3, LEMON)
		for j in range(5, 52, 10):
			_shell(j, 31 + f, 10, 13)
			r(j + 3, 37 + f, 5, 2, ramp[0])
			r(j + 4, 35 + f, 2, 2, GLINT)
		_steel(52, 35 + f, 7, 13)
	elif kind == "bastion":
		_steel(35 + k, 17 + f, 22, 7)
		r(38 + k, 19 + f, 14, 1, SHINE)
		_shell(32 + k, 16 + f, 10, 11)
		_steel(52 + k, 15 + f, 9, 11)
		r(57 + k, 17 + f, 3, 7, INK)
		r(58 + k, 18 + f, 2, 5, GOLD)
	elif kind == "prism":
		for i in 2:
			var x = 26 + i * 12 + k
			stroke(x, 20 + f, x + 9, 5 + f, 7, INK)
			stroke(x + 1, 20 + f, x + 10, 5 + f, 4, ramp[2])
			slab(x + 8, 4 + f, 9, 8, SKY)
			r(x + 10, 5 + f, 5, 2, SHINE)
	else:
		stroke(30 + k, 20 + f, 44 + k, 5 + f, 12, RUBBER)
		stroke(31 + k, 20 + f, 45 + k, 5 + f, 9, ramp[1])
		stroke(32 + k, 20 + f, 46 + k, 5 + f, 3, ramp[3])
		stroke(42 + k, 4 + f, 52 + k, 14 + f, 6, RUBBER)
		stroke(44 + k, 5 + f, 53 + k, 14 + f, 3, GOLD)
		oval(32 + k, 24 + f, 6, 6, INK)
		oval(32 + k, 24 + f, 4, 4, METAL)
		oval(32 + k, 24 + f, 2, 2, GLINT)


func _solar_crown(k, f):
	_shell(5 + k, 10 + f, 12, 20)
	_shell(34 + k, 9 + f, 12, 21)
	for x in [8, 37]:
		r(x + k, 11 + f, 3, 14, SHINE)
		r(x + k + 4, 11 + f, 1, 14, LEMON)
	_shell(32 + k, 13 + f, 29, 11)
	r(36 + k, 16 + f, 22, 5, RUBBER)
	r(36 + k, 17 + f, 22, 2, SKY if pose == 2 else LEMON)
	_steel(52 + k, 11 + f, 10, 15)
	r(57 + k, 13 + f, 3, 11, SHINE if pose == 2 else AMBER)
	var x = 24 + k
	var y = 17 + f
	oval(x, y, 17, 16, RUBBER)
	oval(x, y, 15, 14, RUST)
	oval(x, y - 1, 14, 13, AMBER)
	oval(x, y - 2, 14, 12, GOLD)
	oval(x, y, 11, 10, INK)
	oval(x, y, 9, 9, ramp[0])
	oval(x, y - 1, 8, 7, ramp[2])
	for i in [-1, 1]:
		var angle = 0.72 + pose * 0.31
		var dx = roundi(cos(angle) * 13.0)
		var dy = roundi(sin(angle) * 12.0)
		oval(x + i * dx, y + i * dy, 3, 2, SHINE)
	var glow = SHINE if pose in [1, 2] else IVORY
	r(x - 6, y - 1, 13, 3, glow)
	r(x - 1, y - 6, 3, 13, glow)
	r(x - 3, y - 3, 7, 7, glow)
	oval(x, y, 2, 2, LEMON)
	for j in range(5, 51, 10):
		_shell(j, 32 + f, 10, 11)
		r(j + 2, 33 + f, 6, 2, ramp[3])
		r(j + 2, 40 + f, 6, 1, METAL)


func _star_screen(k, f):
	_shell(5, 19 + f, 45, 15)
	_glass(37, 21 + f, 15, 10)
	for j in 3:
		var x = 7 + j * 11 + k
		var y = 3 + f + (2 if pose == j + 1 else 0)
		stroke(x, 19 + f, x + 11, y, 11, RUBBER)
		stroke(x + 1, 19 + f, x + 12, y, 9, ramp[1])
		stroke(x + 1, 18 + f, x + 12, y, 5, ramp[2])
		stroke(x + 1, 19 + f, x + 12, y + 1, 2, ramp[3])
		slab(x + 9, y, 13, 10, DARK, RUBBER)
		var light = (j + pose) % 3 == 0
		r(x + 11, y + 2, 9, 5, SKY if light else ramp[3])
		r(x + 12, y + 2, 5, 2, SHINE)
		r(x + 12, y + 7, 7, 1, LEMON if light else METAL)
	_shell(5, 24 + f, 27, 15)
	slab(9, 28 + f, 18, 8, DARK, RUBBER)
	for i in 3:
		r(11 + i * 5, 30 + f, 4, 4, GOLD if i == pose % 3 else SKY)
	r(53, 15 + f, 2, 17, RUBBER)
	r(52, 14 + f, 4, 5, AMBER if pose % 2 else LEMON)
	r(53, 14 + f, 1, 3, SHINE)


func _buggy(kind):
	_ground()
	var y = [0, -1, 1, 0, 2, 1][pose]
	_steel(6, 37, 51, 10)
	_shell(28, 23 + y, 22, 19)
	_glass(31, 24 + y, 17, 10)
	r(38, 24 + y, 2, 10, ramp[0])
	_shell(42, 33 + y, 16, 11)
	slab(53, 35 + y, 6, 5, LEMON)
	_steel(46, 41 + y, 15, 5)
	_shell(3, 32 + y, 41, 12)
	_steel(4, 40 + y, 13, 6)
	if kind == "coach":
		_shell(3, 17 + y, 31, 26)
		_steel(4, 14 + y, 28, 6)
		for i in [5, 14, 23]:
			_glass(i, 21 + y, 9, 10)
			_steel(i, 33 + y, 9, 6)
		r(4, 31 + y, 27, 2, IVORY)
		_shell(9, 11 + y, 15, 5)
		r(14, 12 + y, 6, 2, GOLD)
	elif kind == "meteor":
		var k = [0, 1, -3, 0, -2, -1][pose]
		_steel(9, 25 + y, 20, 13)
		for i in [0, 6, 12]:
			stroke(4 + k, 18 + y + i, 25 + k, 4 + y + i, 9, RUBBER)
			stroke(5 + k, 19 + y + i, 26 + k, 5 + y + i, 6, ramp[1])
			stroke(5 + k, 19 + y + i, 26 + k, 5 + y + i, 2, ramp[3])
		slab(21 + k, 4 + y, 13, 20, DARK, RUBBER)
		for dx in [23, 29]:
			for dy in [6, 12, 18]:
				slab(dx + k, dy + y, 5, 5, AMBER if pose == 2 else METAL, RUBBER)
				r(dx + 1 + k, dy + 1 + y, 2, 2, LEMON)
		_rim(15, 30 + y, 7)
		_glass(34, 26 + y, 13, 7)
	elif kind == "tender":
		slab(4, 16 + y, 26, 25, GLINT)
		r(6, 18 + y, 21, 19, IVORY)
		r(6, 33 + y, 21, 4, ramp[1])
		stroke(10, 27 + y, 17, 20 + y, 5, "237266")
		slab(15, 19 + y, 10, 8, "278e71", DARK)
		r(19, 19 + y, 3, 4, IVORY)
		slab(33, 20 + y, 9, 4, "ff7141")
	else:
		stroke(14, 30, 8, 11, 2, RUBBER)
		oval(8, 10, 3, 3, RUBBER)
		oval(8, 10, 2, 2, GOLD)
		_shell(6, 27 + y, 24, 12)
		_shell(11, 21 + y, 14, 10)
		_glass(17, 23 + y, 10, 6)
		_steel(7, 31 + y, 8, 8)
		r(21, 34 + y, 4, 2, IVORY)
	for x in [10, 26, 47] if kind in ["coach", "meteor"] else [15, 43]:
		var radius = 8 if kind in ["coach", "meteor"] else 9
		_rim(x, 46, radius)
		_shell(x - radius - 1, 35 + y, radius * 2 + 3, 5)


func _plane(kind):
	var manta = kind == "manta"
	var flutter = [0, 1, 3, 1, -2, -1][pose]
	for i in 18:
		var x = 14 + int(i * 0.82)
		var y = 9 + i + flutter
		r(x, y, 11 if manta else 9, 1, INK)
		if i > 0:
			r(x + 1, y, 9 if manta else 7, 1, IVORY if i in [4, 5] else ramp[2])
	for i in 15:
		var x = 4 + int(i * 0.44)
		r(x, 13 + i, 8 + int(i * 0.5), 1, RUBBER)
		if i > 1:
			r(x + 1, 13 + i, 6 + int(i * 0.5), 1, GOLD if i in [5, 6] else ramp[1])
	var y = 25 + int(flutter * 0.5)
	if manta:
		_steel(3, y - 2, 24, 6)
		_steel(4, y + 10, 24, 6)
		r(0, y + 11, 5, 3, LEMON)
	_shell(6, y, 46, 15)
	oval(46, y + 7, 12, 7, RUBBER)
	oval(46, y + 7, 11, 6, ramp[1])
	r(25, y + 2, 27, 6, ramp[2])
	r(8, y + 8, 48, 3, IVORY)
	r(23, y + 11, 28, 2, GLINT)
	r(9, y + 2, 38, 1, ramp[3])
	_glass(32, y - 5, 16, 10)
	r(44, y - 4, 3, 2, INK)
	r(37, y - 4, 1, 7, INK)
	slab(5, y + 2, 7, 9, DARK)
	r(6, y + 4, 2, 5, LEMON)
	for i in 19:
		var x = 32 - i
		var w = 13 - int(i * 0.37)
		r(x, y + 9 + i, w, 1, INK)
		if i < 17:
			r(x + 2, y + 9 + i, w - 3, 1, ramp[2] if i not in [12, 13] else IVORY)
			r(x + 2, y + 9 + i, 2, 1, ramp[3])
	if not manta:
		var radius = [13, 6, 2, 9, 14, 11][pose]
		r(57, y + 7 - radius, 2, 2 * radius + 1, DARK)
		slab(54, y + 4, 8, 7, LEMON)
	else:
		slab(48, y + 4, 13, 7, ramp[2])
		r(54, y + 6, 7, 2, SHINE)
		# The bomber is a deep flying wing, with center keel and paired engine pods.
		for i in 21:
			var width = 36 - int(i * 1.18)
			var x = 12 - int(i * 0.35)
			for dy in [-1, 1]:
				var row = y + 7 + dy * (i + 2)
				r(x, row, width, 1, RUBBER)
				if i != 20:
					r(x + 2, row, width - 4, 1, ramp[2] if i < 17 else IVORY)
					r(x + 2, row, 5, 1, ramp[1])
					r(x + width - 4, row, 2, 1, ramp[3])
		for n in [-11, 11]:
			_steel(3, y + 2 + n, 24, 10)
			r(4, y + 4 + n, 4, 6, AMBER if pose in [1, 2] else GOLD)
			_shell(13, y + 2 + n, 19, 11)
			r(16, y + 6 + n, 9, 2, IVORY)
		_shell(6, y - 1, 47, 17)
		r(16, y + 5, 22, 3, IVORY)
		_glass(36, y - 4, 20, 14)
		r(43, y - 3, 3, 12, RUBBER)
		_steel(53, y + 4, 10, 9)
		r(57, y + 6, 3, 5, SHINE)


func _ferry(kind):
	var heavy = kind != "skiff"
	var up = [0, -1, 1, -1, 2, 2][pose]
	if kind == "eel":
		_diver(up)
		_foam()
		return
	var x = 2 if heavy else 7
	var length = 61 if heavy else 50
	for i in 14:
		var inset = int(i * 0.63)
		r(x + int(inset * 0.75), 36 + i, length - inset * 2, 1, RUBBER)
		if i > 0 and i < 12:
			r(x + int(inset * 0.75) + 2, 36 + i, length - 4 - inset * 2, 1, ramp[2 if i < 5 else 1])
		if i in [3, 4]:
			r(x + int(inset * 0.75) + 2, 36 + i, length - 4 - inset * 2, 1, IVORY)
	_steel(x + 3, 32, length - 10, 6)
	if kind == "ferryboat":
		_shell(5, 20 + up, 22, 15)
		_glass(6, 15 + up, 19, 11)
		r(11, 16 + up, 2, 8, INK)
		r(17, 16 + up, 2, 8, INK)
		_steel(28, 28, 29, 8)
		_shell(7, 26 + up, 38, 10)
		r(10, 29 + up, 29, 2, IVORY)
		var delta = [0, -2, 3, 2, -2, -1][pose]
		stroke(51, 32, 53 + delta, 13, 8, RUBBER)
		stroke(52, 32, 54 + delta, 14, 6, GOLD)
		for i in [16, 22, 28]:
			r(53 + delta, i, 5, 3, DARK)
		r(12, 6 + up, 2, 11, INK)
		r(14, 7 + up, 12, 5, ramp[2])
		for i in [7, 20, 33, 46]:
			_steel(i, 38, 10, 6)
		_foam()
		return
	_shell(17, 25 + up, 22, 13)
	_steel(20, 18 + up, 17, 12)
	_glass(19, 19 + up, 20, 8)
	for i in [24, 31]:
		r(i, 19 + up, 2, 7, RUBBER)
	r(25, 7 + up, 2, 12, INK)
	r(27, 8 + up, 12, 6, ramp[1])
	r(29, 8 + up, 10, 2, ramp[3])
	r(34, 10 + up, 5, 3, ramp[2])
	_steel(10, 20 + up, 8, 15)
	slab(9, 19 + up, 10, 6, ramp[1])
	_shell(38, 30 + up, 13, 7)
	if kind == "dock":
		slab(6, 14 + up, 25, 22, IVORY, RUBBER)
		stroke(12, 28 + up, 18, 20 + up, 6, "1e8064")
		slab(16, 18 + up, 11, 8, "2db696", DARK)
		r(20, 18 + up, 3, 3, IVORY)
		stroke(31, 30 + up, 44, 4 + up, 8, RUBBER)
		stroke(32, 30 + up, 45, 5 + up, 5, GOLD)
		stroke(34, 27 + up, 45, 6 + up, 2, IVORY)
		slab(41, 4 + up, 19, 7, GOLD)
		r(55, 9 + up, 2, 12 + pose, INK)
		_steel(50, 17 + up + pose, 10, 8)
		_shell(22, 28 + up, 21, 7)
	elif kind == "coral":
		var shift = [0, 0, -2, 0, -3, -1][pose]
		slab(16, 6 + up, 23, 9, DARK)
		r(17, 7 + up, 21, 4, GLINT)
		r(19 + 2 * pose, 8 + up, 5, 3, SHINE)
		_glass(19, 11 + up, 15, 6)
		for i in [0, 9]:
			stroke(33 + i + shift, 27 + up, 42 + i + shift, 13 + up, 8, RUBBER)
			stroke(34 + i + shift, 27 + up, 43 + i + shift, 14 + up, 6, ramp[1])
			stroke(35 + i + shift, 24 + up, 43 + i + shift, 14 + up, 2, ramp[3])
			_steel(41 + i + shift, 12 + up, 9, 7)
			r(44 + i + shift, 13 + up, 3, 4, SKY)
		_shell(32, 26 + up, 20, 11)
		r(35, 30 + up, 11, 3, SHINE)
	elif heavy:
		stroke(42, 28 + up, 51, 20 + up, 7, RUBBER)
		stroke(43, 29 + up, 52, 21 + up, 4, GLINT)
		r(45, 29 + up, 6, 1, GOLD)
	else:
		_glass(40, 25 + up, 10, 8)
	_foam()


func _foam():
	for j in range(4, 62, 5):
		var k = (j + pose) % 4
		r(j, 48 + k, 6, 2, SHINE)
		r(j + 1, 50 + k, 5, 1, SKY)


func _diver(up):
	_steel(3, 23 + up, 8, 22)
	oval(32, 39, 30, 11, RUBBER)
	oval(32, 39, 29, 10, DARK)
	oval(33, 36, 27, 7, ramp[0])
	oval(33, 35, 26, 6, ramp[1])
	r(14, 31, 38, 4, ramp[2])
	r(16, 30, 32, 2, ramp[3])
	r(9, 39, 46, 2, GLINT)
	for x in [15, 24, 33, 42, 51]:
		_glass(x, 35, 6, 6)
	_shell(18, 17 + up, 20, 15)
	_glass(26, 19 + up, 12, 8)
	_steel(21, 9 + up, 5, 10)
	_steel(21, 6 + up, 13, 6)
	r(30, 7 + up, 3, 4, GOLD if pose % 2 == 0 else SKY)
	r(18, 28 + up, 12, 2, IVORY)
	_shell(4, 29, 10, 7)
	slab(52, 32, 9, 4, LEMON)
	for j in [0, 1, 2]:
		var y = 24 + ((j * 17 - pose * 3 + 40) % 19)
		r(3 + 5 * j, y, 3, 2, SKY)


func _rotor(kind):
	var twin = kind == "lift"
	var f = [0, 1, 3, 2, -1, -2][pose]
	for x in [16, 45] if twin else [34]:
		_steel(x - 3, 10 + f, 7, 16)
		var half = [1.0, 0.65, 0.85, 0.58, 1.0, 0.7][pose] * (14 if twin else 28)
		var z = (pose % 3 - 1) * 2
		stroke(x - int(half), 9 + f + z, x + int(half), 9 + f - z, 3, RUBBER)
		stroke(x - int(half), 10 + f + z, x + int(half), 10 + f - z, 1, GLINT)
		_shell(x - 5, 7 + f, 11, 6)
	if twin:
		for x in [14, 45]:
			_steel(x - 3, 38 + f, 7, 13)
			slab(x - 6, 46 + f, 12, 7, DARK, RUBBER)
			r(x - 4, 48 + f, 5, 2, METAL)
		_shell(4, 21 + f, 54, 23)
		_shell(6, 16 + f, 21, 10)
		_shell(35, 16 + f, 20, 10)
		_glass(38, 22 + f, 19, 14)
		r(44, 22 + f, 3, 12, DARK)
		for x in [8, 17, 26]:
			_glass(x, 24 + f, 8, 9)
		r(6, 36 + f, 48, 3, IVORY)
		_steel(15, 33 + f, 17, 9)
		r(18, 35 + f, 9, 2, GOLD)
	else:
		stroke(4, 21 + f, 28, 33 + f, 8, RUBBER)
		stroke(5, 22 + f, 29, 34 + f, 6, ramp[1])
		stroke(5, 22 + f, 29, 34 + f, 2, ramp[3])
		var alt = pose % 2
		stroke(2, 16 + f + 10 * alt, 12, 26 + f - 10 * alt, 3, RUBBER)
		stroke(2, 26 + f - 10 * alt, 12, 16 + f + 10 * alt, 2, GLINT)
		slab(5, 20 + f, 6, 6, LEMON)
		for x in [30, 46]:
			stroke(x, 40 + f, x - 4, 49 + f, 3, RUBBER)
		_steel(20, 48 + f, 34, 5)
		oval(39, 32 + f, 21, 14, RUBBER)
		oval(39, 32 + f, 20, 13, ramp[0])
		oval(40, 31 + f, 19, 11, ramp[1])
		oval(40, 28 + f, 17, 9, ramp[2])
		_shell(25, 16 + f, 20, 10)
		_glass(36, 20 + f, 20, 17)
		r(43, 20 + f, 2, 17, RUBBER)
		r(25, 30 + f, 7, 3, IVORY)
		_steel(21, 35 + f, 24, 9)
		_shell(29, 33 + f, 14, 7)
		r(41, 37 + f, 3, 5, GOLD)
		_steel(49, 38 + f, 7, 5)


func _jet():
	var f = [0, -2, 2, 1, 3, 1][pose]
	for sign in [-1, 1]:
		for i in 22:
			var x = 22 - int(i * 0.78)
			var y = 31 + sign * i + f
			var w = 26 - int(i * 0.97)
			r(x, y, w, 1, RUBBER)
			if i < 21:
				r(x + 2, y, w - 4, 1, IVORY if i in [15, 16, 17] else ramp[2])
				r(x + w - 4, y, 3, 1, ramp[3])
				r(x + 3, y, 2, 1, ramp[0])
		r(4, 30 + f + 8 * sign, 21, 5, RUBBER)
		r(6, 31 + f + 8 * sign, 18, 2, GLINT)
		_steel(7, 27 + f + 6 * sign, 24, 9)
		var flare = [3, 5, 7, 6, 2, 4][pose]
		r(8 - flare, 30 + f + 6 * sign, flare, 4, AMBER)
		r(10 - flare, 30 + f + 6 * sign, flare - 2, 2, IVORY)
	_shell(11, 24 + f, 35, 16)
	for i in 21:
		var h = 8 - int(i * 0.36)
		r(43 + i, 32 + f - h, 1, 2 * h + 1, RUBBER)
		r(43 + i, 33 + f - h, 1, 2 * h - 2, IVORY if i > 8 else ramp[2])
	r(18, 27 + f, 6, 11, GOLD)
	r(7, 31 + f, 25, 3, IVORY)
	_glass(31, 23 + f, 19, 12)
	stroke(39, 24 + f, 44, 33 + f, 2, INK)
	r(18, 40 + f, 16, 3, ramp[3])
	r(16, 43 + f, 13, 2, GLINT)


func _airship():
	var f = [0, 1, 3, 2, -1, 0][pose]
	for x in [17, 41]:
		stroke(x, 29 + f, x + 2, 45 + f, 3, RUBBER)
		stroke(x + 1, 29 + f, x + 3, 45 + f, 1, GLINT)
	_shell(16, 41 + f, 31, 12)
	_glass(32, 41 + f, 14, 9)
	slab(19, 44 + f, 10, 6, GOLD)
	_shell(3, 9 + f, 10, 25)
	oval(32, 22 + f, 30, 16, RUBBER)
	oval(32, 22 + f, 29, 15, ramp[0])
	oval(32, 21 + f, 28, 14, ramp[1])
	oval(32, 19 + f, 26, 12, ramp[2])
	oval(28, 14 + f, 18, 5, ramp[3])
	r(17, 12 + f, 15, 2, SHINE)
	for x in [20, 41]:
		r(x, 9 + f, 4, 25, IVORY)
		r(x, 28 + f, 4, 7, "bd8d4b")
	r(5, 22 + f, 54, 3, LEMON)
	oval(32, 22 + f, 9, 9, RUBBER)
	oval(32, 22 + f, 8, 8, METAL)
	oval(32, 22 + f, 6, 6, SKY if pose in [1, 2] else ramp[0])
	oval(31, 21 + f, 3, 3, IVORY)
