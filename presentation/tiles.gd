extends "res://presentation/pixels.gd"
## A tile is keyed by shoreline, road connections, owner, variation and wave frame.
const GRASS = Color("9ed563")
const SEA = Color("279fc9")
const SOIL = Color("659847")
const Edition = preload("res://core/edition.gd")
var cache = {}
var rng = RandomNumberGenerator.new()


func get_tile(pack: Dictionary, m: Dictionary, pos: int, owner: int, frame = 0):
	var w = int(m.w)
	var td = pack.terrain[m.tiles[pos]]
	if td.has("tile_png"):
		var custom = preload("res://core/artwork.gd").get_texture(td, "tile_png")
		if custom:
			return custom
	var sprite = td.sprite
	var wet = sprite == "water" or sprite == "bridge"
	var mask = 0
	if wet or sprite == "road":
		var adj = [pos - w, pos + 1, pos + w, pos - 1]
		for i in 4:
			var q = adj[i]
			if q < 0 or q >= m.tiles.size() or (i % 2 == 1 and int(q / w) != int(pos / w)):
				continue
			var t = pack.terrain[m.tiles[q]]
			if wet and t.sprite not in ["water", "bridge", "port"]:
				mask |= 1 << i
			if not wet and (t.sprite in ["road", "bridge"] or t.role != ""):
				mask |= 1 << i
	if Edition.enabled:
		var image = Edition.tile(sprite, owner)
		if image:
			return _paint_supplied(image, sprite, owner, mask, frame, m, pos, pack)
	var variant = (pos * 7 + int(pos / w) * 3) % 5
	var key = [sprite, owner, mask, variant, frame if wet else 0]
	if cache.has(key):
		return cache[key]
	start(owner)
	rng.seed = 217 + variant * 233
	if wet:
		_water(mask, variant, frame)
	else:
		_grass(variant)
	match sprite:
		"bridge":
			_bridge(mask)
		"shoal":
			_sand()
		"wood":
			_tree(9, 17, 1)
			_tree(22, 19, 0)
			_tree(15, 28, 2)
		"peak":
			_peak(12, 11, 16)
			_peak(20, 3, 24)
		"road":
			_road(mask)
		"city", "hq", "factory", "port", "airport", "relay":
			_facility(sprite)
	cache[key] = texture()
	return cache[key]


func _grass(variant):
	canvas.fill(GRASS)
	for i in 11:
		var x = rng.randi_range(0, 30)
		var y = rng.randi_range(1, 30)
		r(x, y, 2 + (i % 2), 1, "8ac659" if i % 3 else "bce778")
		if i % 4 == 0:
			p(x + 1, y - 1, "76b855")
	if variant == 1 or variant == 4:
		p(7, 12, IVORY)
		p(9, 14, GOLD)
		p(24, 23, IVORY)
		p(23, 24, "7ab94e")


func _water(mask, variant, frame):
	canvas.fill(SEA)
	for i in 6:
		var x = rng.randi_range(0, 25)
		var y = rng.randi_range(0, 31)
		r(x + frame, y, 3 + i % 4, 1, "41c5db" if i % 2 else "248ac1")
		if i % 3 == 1:
			r(x + 1 + frame, y - 1, 2, 1, "a8f1ed")
	for i in 4:
		if (mask & (1 << i)) == 0:
			continue
		for j in 32:
			var depth = (1 if j < 4 or j > 27 else 0) + int(j > 10 and j < 20 and variant % 2 == 0)
			for k in 6 + depth:
				var color = ["d0dd76", "ecd483", "e6f6bb", "7be2d4", "4bcec9", "36b9cf"][maxi(0, k - depth)]
				match i:
					0:
						p(j, k, color)
					1:
						p(31 - k, j, color)
					2:
						p(j, 31 - k, color)
					3:
						p(k, j, color)


func _sand():
	canvas.fill("efd584")
	for i in 18:
		r(rng.randi_range(0, 31), rng.randi_range(0, 31), 2, 1, "ffe9a1" if i % 2 else "d5ba6a")
	for x in 32:
		var wave = 2 + roundi(1.8 * sin(x * 0.4))
		r(x, 26 + wave, 1, 6, "4ed2cc")
		r(x, 25 + wave, 1, 2, "e3f9d2")


func _bridge(mask):
	var vertical = mask & 5 != 0 and mask & 10 == 0
	for i in 32:
		for j in range(5, 27):
			var color = "e3b377"
			if j == 5 or j == 26:
				color = "3b6570"
			elif j in [6, 24]:
				color = "fff3bf"
			elif j in [7, 8, 25] or i % 5 == 0:
				color = "a47855"
			elif i % 5 == 1:
				color = "f5cf8d"
			if vertical:
				p(j, i, color)
			else:
				p(i, j, color)
	for x in [3, 25]:
		for y in [5, 23]:
			if vertical:
				slab(y, x, 4, 4, IVORY, METAL)
			else:
				slab(x, y, 4, 4, IVORY, METAL)


func _road(mask):
	if not mask:
		mask = 10
	for width in [18, 16, 12]:
		var offset = int((32 - width) / 2)
		var color = "7bad50" if width == 18 else ("fff2ae" if width == 16 else "e4c37c")
		r(offset, offset, width, width, color)
		if mask & 1:
			r(offset, 0, width, 16, color)
		if mask & 2:
			r(16, offset, 16, width, color)
		if mask & 4:
			r(offset, 16, width, 16, color)
		if mask & 8:
			r(0, offset, 16, width, color)
	for i in 4:
		if mask & (1 << i):
			if i % 2:
				r(21 if i == 1 else 5, 15, 6, 2, "ffebae")
			else:
				r(15, 5 if i == 0 else 21, 2, 6, "ffebae")


func _tree(x, y, v):
	oval(x + 1, y, 7, 2, SOIL)
	r(x - 1, y - 6, 3, 7, "61483d")
	r(x - 1, y - 5, 1, 5, "dd9d55")
	for row in 3:
		var ty = y - 16 + row * 4
		var half = 4 + row
		cone(x, ty - 1, half + 1, 8, "235c47")
		cone(x, ty, half, 6, "238150" if v else "267652")
		cone(x - 1, ty, half - 2, 5, "46a654")
		stroke(x, ty, x - 3, ty + 4, 1, "9fda5a")
		r(x - 1, ty, 2, 1, "cce875")


func _peak(x, y, h):
	var half = int(h * 0.48)
	oval(x, y + h, half + 1, 2, SOIL)
	cone(x, y, half + 1, h, "654e40")
	for i in range(2, h - 1):
		var a = int(float(i) * half / h)
		r(x - a, y + i, a + 1, 1, "d59058")
		r(x + 1, y + i, a, 1, "90574c")
		if i > h / 3:
			r(x - a + 1, y + i, 2, 1, "ffbf75")
			r(x + int(a / 2), y + i, 1, 1, "754b47")
	cone(x, y + 1, int(half * 0.43), int(h * 0.38), "fff9d4")
	r(x, y + int(h * 0.34), 3, 2, "d3e5df")
	r(x - 3, y + int(h * 0.36), 2, 2, IVORY)


func _house(x, y, w, h):
	slab(x, y, w, h, "b4c5c3", DARK)
	r(x + 1, y + 2, w - 4, h - 4, "f7edc9")
	slab(x - 1, y - 2, w + 2, 6, ramp[1], DARK)
	r(x + 1, y - 1, w - 2, 2, ramp[2])
	r(x + 1, y - 1, w - 4, 1, ramp[3])
	for i in range(x + 2, x + w - 2, 4):
		r(i, y + 5, 2, 3, METAL)
	r(x + int(w / 2) - 1, y + h - 5, 3, 4, DARK)


func _facility(kind):
	r(2, 10, 28, 19, "70995f")
	r(3, 9, 26, 18, "f5e3ad")
	r(4, 10, 24, 16, "a4b6a8")
	r(3, 25, 26, 2, "e4d6a8")
	match kind:
		"city":
			_house(5, 9, 10, 13)
			_house(16, 6, 10, 14)
			_house(11, 16, 12, 10)
		"hq":
			_house(3, 17, 11, 9)
			_house(20, 16, 9, 10)
			slab(10, 16, 13, 12, IVORY)
			slab(11, 9, 11, 13, IVORY)
			r(12, 13, 9, 4, ramp[2])
			r(11, 20, 11, 4, ramp[2])
			r(15, 24, 3, 3, INK)
			slab(9, 5, 15, 7, DARK)
			for x in [11, 15, 19]:
				r(x, 6, 3, 4, GOLD)
				r(x, 6, 2, 3, LIGHT)
			cone(16, 0, 8, 6, INK)
			cone(16, 1, 6, 4, ramp[2])
			r(13, 4, 3, 1, ramp[3])
		"factory":
			slab(6, 4, 6, 14, METAL)
			slab(14, 6, 5, 11, METAL)
			r(7, 6, 4, 3, ramp[2])
			r(15, 8, 3, 2, ramp[2])
			_house(4, 14, 24, 12)
			r(8, 18, 16, 7, INK)
			for y in [19, 21, 23]:
				r(9, y, 14, 1, METAL)
			r(22, 11, 4, 3, GOLD)
		"port":
			r(0, 16, 32, 16, SEA)
			for x in [5, 23]:
				slab(x, 12, 5, 16, "cba875")
				r(x + 1, 13, 2, 12, IVORY)
			_house(3, 8, 13, 9)
			stroke(18, 12, 26, 4, 3, DARK)
			stroke(18, 12, 26, 4, 1, GOLD)
			r(26, 7, 1, 9, INK)
			r(25, 15, 3, 3, GOLD)
			r(12, 23, 8, 2, "83eee6")
		"airport":
			slab(6, 5, 20, 24, DARK)
			r(8, 6, 16, 21, METAL)
			for i in range(8, 24, 4):
				r(15, i, 2, 2, IVORY)
			r(11, 8, 2, 16, IVORY)
			r(19, 8, 2, 16, IVORY)
			r(13, 15, 6, 2, IVORY)
			slab(3, 4, 10, 6, ramp[2])
			r(5, 5, 5, 2, ramp[3])
		"relay":
			slab(7, 21, 18, 6, DARK)
			stroke(9, 22, 15, 8, 3, INK)
			stroke(20, 22, 15, 8, 3, INK)
			stroke(10, 22, 16, 8, 1, IVORY)
			stroke(21, 22, 16, 8, 1, IVORY)
			oval(16, 9, 5, 5, INK)
			oval(16, 9, 4, 4, GOLD)
			oval(15, 8, 2, 2, IVORY)
			for x in [6, 24]:
				r(x, 5, 2, 8, ramp[1])
				r(x - 3 if x == 6 else x + 3, 7, 2, 4, ramp[1])
	slab(20, 23, 11, 8, ramp[1])
	r(22, 24, 7, 4, ramp[2])
	r(22, 24, 7, 1, ramp[3])


## Tile artwork has transparent corners. Lay it over the local biome, not a
## black checkerboard. Roads borrow their edges from the actual neighbours.
func _paint_supplied(tex, sprite, owner, mask, frame, m, pos, pack):
	var sea = sprite in ["water", "reef", "port", "bridge", "shoal"]
	var vertical = false
	if sprite == "bridge":
		var w = int(m.w)
		var connected = (
			pos >= w
			and pos + w < m.tiles.size()
			and pack.terrain[m.tiles[pos - w]].sprite == "road"
			and pack.terrain[m.tiles[pos + w]].sprite == "road"
		)
		vertical = connected or mask & 5 != 0 and mask & 10 == 0
	var key = [
		"art",
		sprite,
		0 if owner < 0 else Edition.teams[owner],
		mask,
		frame if sprite == "water" else 0,
		vertical
	]
	if cache.has(key):
		return cache[key]
	var terrain = "water" if sea else "grass"
	var ground = _image(Edition.tile(terrain, -1))
	var under = ground.get_region(Rect2i(21, 21, 86, 86))
	under.resize(112, 112, Image.INTERPOLATE_NEAREST)
	if not sea:
		_tone(under, Color("b2d87f"), .57)
	var dst = Image.create(112, 112, false, Image.FORMAT_RGBA8)
	dst.fill(Color("197fc5") if sea else Color("8fce55"))
	dst.blend_rect(under, Rect2i(0, 0, 112, 112), Vector2i.ZERO)
	if sprite in ["grass", "water", "wood", "road", "shoal", "river"]:
		var tile = _image(tex)
		var size = 112
		var crop = 8
		if sprite in ["water", "grass", "road", "shoal", "river"]:
			size = 98
			crop = 15
		var inset = (2 * frame) if sprite == "water" else 0
		var fg = tile.get_region(Rect2i(crop + inset, crop, size, size))
		fg.resize(112, 112, Image.INTERPOLATE_NEAREST)
		if sprite == "grass":
			_tone(fg, Color("b2d87f"), .65)
		if sprite == "water":
			_tone(fg, Color("3395cb"), .28)
		if sprite == "road":
			for i in 4:
				if not (mask & (1 << i)):
					var block = [
						Rect2i(28, 0, 56, 32),
						Rect2i(80, 28, 32, 56),
						Rect2i(28, 80, 56, 32),
						Rect2i(0, 28, 32, 56)
					][i]
					fg.blit_rect(under, block, block.position)
		dst.blend_rect(fg, Rect2i(0, 0, 112, 112), Vector2i.ZERO)
	else:
		var fg = _image(tex)
		fg.resize(112, 112, Image.INTERPOLATE_NEAREST)
		if vertical:
			fg.rotate_90(CLOCKWISE)
		dst.blend_rect(fg, Rect2i(0, 0, 112, 112), Vector2i.ZERO)
	cache[key] = ImageTexture.create_from_image(dst)
	return cache[key]


func _tone(image, hue, amount):
	var filter = Image.create(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8)
	filter.fill(Color(hue, amount))
	image.blend_rect(filter, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i.ZERO)


func _image(tex):
	var image = tex.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	return image
