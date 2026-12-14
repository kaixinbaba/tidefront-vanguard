extends RefCounted
## Embedded PNGs travel with the content pack and the save. Never load arbitrary resource paths.
const Pairs = preload("res://core/matchups.gd")
const MAX_BYTES = 196608
const ICONS = ["blue_png", "red_png"]
const FIELDS = {"terrain": ["tile_png"], "commanders": ["portrait_png"], "units": ICONS + Pairs.SHEETS}
static var _textures = {}


static func _be32(bytes: PackedByteArray, at: int) -> int:
	return bytes[at] * 16777216 + bytes[at + 1] * 65536 + bytes[at + 2] * 256 + bytes[at + 3]


static func _decode(bytes: PackedByteArray, key = ""):
	if bytes.size() < 33 or bytes.size() > MAX_BYTES:
		return null
	if bytes.slice(0, 16).hex_encode() != "89504e470d0a1a0a0000000d49484452":
		return null
	var w = _be32(bytes, 16)
	var h = _be32(bytes, 20)
	if key in Pairs.SHEETS:
		if h < 16 or h > 128 or w < h * 2 or w > h * 16 or w % h != 0:
			return null
	elif key in ICONS and w == h * 2:
		if h < 16 or h > 128:
			return null
	elif w != h or w < 16 or w > 256:
		return null
	var image = Image.new()
	if image.load_png_from_buffer(bytes) != OK or image.get_width() != w or image.get_height() != h:
		return null
	return image


static func import_local(path: String, key = "") -> String:
	if path.get_extension().to_lower() != "png":
		return ""
	var f = FileAccess.open(path, FileAccess.READ)
	if not f or f.get_length() > MAX_BYTES:
		return ""
	var image = _decode(f.get_buffer(f.get_length()), key)
	if not image:
		return ""
	# Re-encode pixels only, excluding metadata and ancillary PNG chunks.
	var buffer = image.save_png_to_buffer()
	if buffer.size() > MAX_BYTES:
		return ""
	return Marshalls.raw_to_base64(buffer)


static func validate(group: String, row: Dictionary) -> bool:
	for key in FIELDS.get(group, []):
		if not row.has(key):
			continue
		var value = row[key]
		if not value is String or value.length() > MAX_BYTES * 4 / 3 or value.length() % 4 != 0:
			return false
		if (
			not value.begins_with("iVBORw0KGgo")
			or not RegEx.create_from_string("^[A-Za-z0-9+/]+={0,2}$").search(value)
		):
			return false
		if not _decode(Marshalls.base64_to_raw(value), key):
			return false
	return true


static func get_texture(row: Dictionary, key: String, frame = 0):
	if not row.has(key):
		return null
	var value = row[key]
	if not _textures.has(value):
		var image = _decode(Marshalls.base64_to_raw(value), key)
		if not image:
			return null
		if _textures.size() >= 64:
			_textures.erase(_textures.keys()[0])
		_textures[value] = {"sheet": ImageTexture.create_from_image(image), "idle": []}
	var entry = _textures[value]
	var size = entry.sheet.get_height()
	# A two-frame file may also be used as a combat strip. Only cut it for map icons.
	if key in ICONS and entry.sheet.get_width() == 2 * size:
		if entry.idle.is_empty():
			for i in 2:
				var cell = AtlasTexture.new()
				cell.atlas = entry.sheet
				cell.region = Rect2(i * size, 0, size, size)
				cell.filter_clip = true
				entry.idle.append(cell)
		return entry.idle[posmod(frame, 2)]
	return entry.sheet
