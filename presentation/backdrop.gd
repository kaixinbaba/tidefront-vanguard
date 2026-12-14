extends RefCounted
## Tiny terrain plates are painted once and displayed at an integer scale.
const WIDTH = 200
const HEIGHT = 108
var cache = {}
var img
var seed_value = 0


func plate(tile, domain, side):
	var kind = tile.sprite
	if domain == "sky":
		kind = "clouds"
	if domain == "sea" and kind not in ["port", "shoal"]:
		kind = "water"
	var key = [kind, side]
	if cache.has(key):
		return cache[key]
	img = Image.create(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8)
	img.fill(Color("86cbd9"))
	seed_value = 111 + side * 323
	_sky()
	if kind == "clouds":
		for i in 11:
			_cloud(_rand(225) - 20, 61 + _rand(46), 2)
		_ridge(96, 12, "73bbd5", "96dadd", 2)
		_r(0, 96, WIDTH, 12, "73bbd5")
		for i in 7:
			_cloud(_rand(220) - 12, 94 + _rand(20), 1)
	else:
		_ridge(62, 25 if kind == "peak" else 12, "5594ae", "8cc5c2", 1)
		_ridge(67, 13, "39758c", "61a6a4", 3)
		if kind in ["water", "port", "shoal", "bridge"]:
			_water(kind)
		else:
			_land(kind)
	if side:
		img.flip_x()
	var tex = ImageTexture.create_from_image(img)
	cache[key] = tex
	img = null
	return tex


func _rand(limit):
	seed_value = (seed_value * 48271) % 2147483647
	return seed_value % limit


func _r(x: int, y: int, width: int, height: int, tint: String):
	if width <= 0 or height <= 0:
		return
	var rect = Rect2i(x, y, width, height).intersection(Rect2i(0, 0, WIDTH, HEIGHT))
	if rect.has_area():
		img.fill_rect(rect, Color(tint))


func _sky():
	var colors = ["338aca", "429fda", "58b4e2", "70c9eb", "8ed9f0", "aae6eb", "dbf0d8", "ffefbd"]
	for i in colors.size():
		_r(0, i * 9, WIDTH, 10, colors[i])
	for i in 8:
		_cloud(_rand(216) - 28, 15 + _rand(29), 1 + int(i % 5 == 0))


func _cloud(x, y, s):
	var start = x
	for i in 5:
		var rx = (4 + _rand(6)) * s
		var ry = (3 + _rand(3) + (3 if i == 2 else 0)) * s
		for j in range(-ry, 3):
			var half = roundi(rx * sqrt(maxf(0.0, 1.0 - pow(float(j) / ry, 2.0))))
			var shade = "fbf9dc" if j < -2 else ("fff0ce" if j < 0 else "b9dfeb")
			_r(x - half, y + j, half * 2, 1, shade)
			if j < 0:
				_r(x - half, y + j, 2, 1, "fffde9")
		x += rx
	_r(start - 9, y + 2, x - start + 11, 1, "c5e7ef")
	_r(start, y + 5, (x - start) / 2, 1, "cff0ed")


func _ridge(bottom, amplitude, shade, light, variant):
	var offset = _rand(114)
	for i in WIDTH:
		var x = i + offset
		var slope = absf(float((x + variant * 7) % 57) - 28.0) / 28.0
		var rise = 4 + roundi(amplitude * (0.25 + 0.63 * slope + 0.23 * sin(x * 0.106)))
		_r(i, bottom - rise, 1, rise, shade)
		_r(i, bottom - rise, 1, 1 + roundi(rise * (0.52 if (x + variant * 7) % 57 < 29 else 0.22)), light)
		if amplitude > 20 and rise > 21:
			_r(i, bottom - rise, 1, rise - 21, "fcf8cc")


func _trees(kind):
	for x in range(-6, 212, 4):
		var height = 5 + _rand(11)
		_r(x, 71 - height, 7, height, "3a7655")
		_r(x + 1, 70 - height, 4, 3, "84ba51")
		if kind != "wood" and _rand(5):
			continue
		var size = 12 + _rand(17)
		_r(x - 1, 73 - size, 3, size, "5d4d3d")
		for k in 3:
			for j in 6 + k:
				var w = int(j * 0.75) + k
				var y = 67 - size + k * 5 + j
				_r(x - w, y, 2 * w + 1, 1, "185659")
				_r(x - w, y, w + 1, 1, "398c50")
				_r(x - w, y, 2, 1, "8dc95d")


func _town(kind):
	for i in 10:
		var x = i * 22 - 7 + _rand(5)
		var h = 8 + _rand(15) + (12 if kind == "city" else 0)
		var w = 13 + _rand(10)
		_r(x, 72 - h, w, h, "3e6176")
		_r(x + 1, 73 - h, w - 5, h - 1, "d3cdab")
		_r(x, 71 - h, w + 1, 3, "8a4c4c")
		_r(x + 2, 70 - h, w - 3, 2, "ee9550")
		for y in range(76 - h, 70, 5):
			for px in range(x + 3, x + w - 4, 5):
				_r(px, y, 3, 3, "487181")
				_r(px, y, 2, 1, "83d9dc")
	if kind in ["hq", "port", "relay"]:
		_r(31, 29, 12, 42, "855053")
		_r(32, 30, 8, 41, "eb7148")
		for y in [35, 49, 62]:
			_r(32, y, 10, 6, "fff0be")
		_r(28, 29, 18, 4, "314463")
		_r(31, 22, 12, 7, "39506a")
		_r(33, 23, 7, 5, "ffce48")
		_r(29, 20, 16, 3, "c45548")
		_r(32, 18, 10, 3, "f47743")


func _water(kind):
	if kind == "port":
		_town(kind)
	_r(0, 64, WIDTH, 44, "146eaa")
	for i in 5:
		_r(0, 64 + i * 9, WIDTH, 9, ["97e3de", "48bed1", "2fa8c8", "218fbb", "267cad"][i])
	for i in 140:
		_r(_rand(WIDTH), 63 + _rand(44), _rand(13) + 2, 1, ["d1fae9", "64d0dd", "267bac"][i % 3])
	if kind == "bridge":
		_r(0, 71, WIDTH, 30, "314264")
		_r(0, 76, WIDTH, 20, "8b98a0")
		for i in range(0, WIDTH, 23):
			_r(i, 84, 12, 2, "ffeeae")
			_r(i + 5, 101, 6, 7, "273f5b")
	elif kind == "shoal":
		for x in WIDTH:
			var y = 88 + roundi(4 * sin(x * 0.08))
			_r(x, y, 1, HEIGHT - y, "ffdc8e")
			_r(x, y - 2, 1, 3, "fff8cd")


func _land(kind):
	_trees(kind)
	var built = kind in ["airport", "city", "factory", "hq", "relay"]
	if built:
		_town(kind)
	for i in 5:
		_r(0, 70 + 8 * i, WIDTH, 8, ["a9ce52", "86bc45", "8ab843", "6da54a", "618a3d"][i])
	for i in 160:
		_r(_rand(WIDTH), 70 + _rand(38), 1 + _rand(7), 1, ["d2df60", "57883a", "95c545"][i % 3])
	if built or kind == "road":
		_r(0, 74, WIDTH, 24, "624f4d")
		_r(0, 76, WIDTH, 20, "9d907a" if not built else "76818b")
		_r(0, 76, WIDTH, 1, "ffd483")
		_r(0, 94, WIDTH, 2, "e3c6a1")
		for i in range(-8, WIDTH, 34):
			_r(i, 85, 18, 2, "fff0c8")
	else:
		for i in 18:
			var x = _rand(WIDTH)
			_r(x, 105 - _rand(5), 3, 7, "427648")
			_r(x + 1, 101 - _rand(3), 2, 2, "f1e162")
