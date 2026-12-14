extends "res://presentation/pixels.gd"
## Small, cached, frame-addressable hit sprites. No particles advance in the background.
const Edition = preload("res://core/edition.gd")
const FRAMES = 13
const PALETTES = {
	"land": ["902b33", "de4d36", "ff8f2d", "ffe062", "fffabb"],
	"sea": ["1761a6", "379ad1", "5ed8ed", "bcffff", "ffffff"],
	"sky": ["853f64", "dd4461", "ff974c", "ffee77", "ffffff"]
}
var sprites = {}


func frame(domain, elapsed):
	var n = clampi(floori(elapsed * FRAMES), 0, FRAMES - 1)
	if Edition.enabled:
		var sequence = [1, 1, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4]
		if domain == "sea":
			sequence = [1, 2, 2, 5, 5, 5, 5, 5, 5, 5, 4, 4, 4]
		elif domain == "sky":
			sequence = [1, 6, 6, 6, 6, 2, 2, 3, 3, 3, 4, 4, 4]
		return Edition.picture("vfx/" + str(sequence[n]))
	var key = [domain, n]
	if sprites.has(key):
		return sprites[key]
	start(0)
	var t = n / float(FRAMES - 1)
	var wet = domain == "sea"
	ramp = PALETTES[domain]
	if n < 3:
		_flash(n)
	if n >= 1:
		_bloom(t, wet)
	if n > 2:
		_trails(t, wet)
	var img = texture()
	sprites[key] = img
	return img


func _flash(n):
	for k in 8:
		var ray = Vector2.from_angle(k * TAU / 8.0) * ((7 if k % 2 else 12) + n * 2)
		stroke(15, 15, 15 + roundi(ray.x), 15 + roundi(ray.y), 3, ramp[2])
		stroke(16, 16, 16 + roundi(ray.x), 16 + roundi(ray.y), 1, ramp[4])
	oval(16, 16, 6, 6, ramp[3])
	oval(16, 16, 4, 4, LIGHT)


func _bloom(t, wet):
	# Rounded lobes with a dark rim, lighter upper edge and irregular delayed centers.
	for layer in 3:
		for k in 7:
			var a = k * TAU / 7.0 - 1.3
			var shift = Vector2.from_angle(a) * ((3 + k % 3) + t * 5.0)
			var x = 16 + roundi(shift.x)
			var y = 17 + roundi(shift.y - t * (7 if wet else 4))
			var age = clampf((t - 0.032 * (k % 3)) * 1.08, 0, 1)
			var radius = roundi((6 + (k % 3)) * sin(pow(age, 0.69) * PI)) - layer
			if radius <= 0:
				continue
			var smoke = t > 0.53 + (k % 3) * 0.07
			var shade = ["44455c", "767988", "c0b59f"][layer] if smoke and not wet else ramp[layer]
			oval(x, y - layer, radius, radius, shade)
			if layer == 2:
				r(x - radius + 1, y - radius - 1, radius, 1, "e0d6c3" if smoke and not wet else ramp[4])
	if t < 0.60:
		var size = maxi(1, roundi(9 * sin(t * PI / 0.72)))
		oval(16, 16, size, size, ramp[2])
		for k in 4:
			var off = Vector2.from_angle(k * TAU / 4.0 + 0.7) * size * 0.6
			var x = 16 + roundi(off.x)
			var y = 16 + roundi(off.y)
			oval(x, y, maxi(1, size - 4), maxi(1, size - 4), ramp[3])
		oval(16, 15, maxi(1, size - 2), maxi(1, size - 3), ramp[4])


func _trails(t, wet):
	for k in 15:
		var ray = Vector2.from_angle(k * TAU / 15.0)
		var reach = (9 + k % 7) * (0.50 + t * 0.84)
		var pos = Vector2(16, 16) + ray * reach
		pos.y -= (12 if wet else 5) * sin(t * PI)
		var edge = 2 if t < 0.68 else 1
		if t > 0.80 and k % 2:
			continue
		r(roundi(pos.x), roundi(pos.y), edge, edge, ramp[2 + k % 3])
	if wet:
		var half = roundi(6 + t * 9)
		r(16 - half, 23, half * 2, 1, ramp[4])
		r(16 - half + 4, 25, half, 1, ramp[3])
