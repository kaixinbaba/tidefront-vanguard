extends RefCounted
## A little 32-pixel drawing surface. All terrain and units share these ramps.
const INK = Color("182a40")
const DARK = Color("293f58")
const METAL = Color("536c83")
const GLINT = Color("b8d5d9")
const IVORY = Color("fff6cc")
const GOLD = Color("ffcb46")
const LIGHT = Color("fffff5")
const TEAMS = [
	[Color("143276"), Color("195bc2"), Color("328bff"), Color("8bdeff")],
	[Color("862545"), Color("ce3643"), Color("ff6243"), Color("ffad70")],
	[Color("5c5866"), Color("847981"), Color("b5ac9a"), Color("f4e8c7")]
]
var canvas: Image
var ramp: Array


func start(side: int):
	canvas = Image.create(32, 32, false, Image.FORMAT_RGBA8)
	ramp = TEAMS[2 if side < 0 else side]


func r(x: int, y: int, w: int, h: int, color):
	if w < 1 or h < 1:
		return
	var area = Rect2i(x, y, w, h).intersection(Rect2i(0, 0, 32, 32))
	if area.has_area():
		canvas.fill_rect(area, Color(color))


func p(x: int, y: int, color):
	if x >= 0 and x < 32 and y >= 0 and y < 32:
		canvas.set_pixel(x, y, Color(color))


func slab(x: int, y: int, w: int, h: int, color, edge = INK):
	r(x + 1, y, w - 2, h, edge)
	r(x, y + 1, w, h - 2, edge)
	r(x + 1, y + 1, w - 2, h - 2, color)


func oval(x: int, y: int, rx: int, ry: int, color):
	for i in range(-ry, ry + 1):
		var half = roundi(rx * sqrt(maxf(0, 1.0 - float(i * i) / float(ry * ry))))
		r(x - half, y + i, half * 2 + 1, 1, color)


func stroke(x: int, y: int, x2: int, y2: int, width: int, color):
	var n = maxi(1, maxi(absi(x2 - x), absi(y2 - y)))
	for i in n + 1:
		r(roundi(lerpf(x, x2, float(i) / n)), roundi(lerpf(y, y2, float(i) / n)), width, width, color)


func cone(x: int, y: int, half: int, h: int, color):
	for i in h:
		var a = roundi(float(i + 1) * half / h)
		r(x - a, y + i, a * 2 + 1, 1, color)


func texture() -> ImageTexture:
	return ImageTexture.create_from_image(canvas)
