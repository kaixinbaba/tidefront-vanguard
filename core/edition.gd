extends RefCounted
## The handoff is optional. A standard checkout, workshop exports and saved
## matches stay usable without the local media directory.
const INDEX = "res://content/vanguard.json"
const ROOT = "res://assets/vanguard/"
const OLD = {
	"tender": "coach",
	"kite": "wasp",
	"skiff": "coral",
	"otter": "scout",
	"mason": "ranger",
	"halo": "manta",
	"dock": "ferryboat"
}
static var data: Dictionary = _load_index()
static var enabled := not data.is_empty()
static var teams := [1, 2]
static var _textures := {}
static var _bounds := {}
static var _masks := {}


static func _load_index() -> Dictionary:
	if FileAccess.file_exists(INDEX):
		var contents = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
		if contents is Dictionary and contents.has("people"):
			return contents
	return {}


static func faction(co, fallback = 1) -> int:
	if not enabled or not co is Dictionary or co.is_empty():
		return fallback
	var value = co.get("nation")
	if (value is float or value is int) and int(value) in [1, 2, 3, 4, 5]:
		return int(value)
	var p = int(co.get("portrait", 0)) % 19
	return int(data.people[p][2])


static func ultimate(co) -> bool:
	return co.get("single_ultimate", false) and not co.get("super_skill", "")


static func pair(first, second) -> Array:
	var a = faction(first, 1)
	var b = faction(second, 2)
	if b == a:
		b = 2 if a == 1 else 1
	return [a, b]


static func label(n: int, short_name = false) -> String:
	if not enabled:
		return "湛蓝" if n == 1 else "朱红"
	return data.factions[n - 1][1 if short_name else 0]


static func shade(n: int) -> Color:
	return Color(data.factions[n - 1][2])


static func tune(num: int) -> String:
	return data.music.keys()[clampi(num, 1, 47) - 1] if enabled else "harbor"


static func picture(key: String) -> Texture2D:
	if not enabled:
		return null
	if not _textures.has(key):
		var path = ROOT + key + ".png"
		if not ResourceLoader.exists(path):
			return null
		_textures[key] = load(path)
	return _textures[key]


static func face(co, kind = "avatar") -> Texture2D:
	var p = int(co.get("portrait", 0)) if co is Dictionary else int(co)
	return picture(kind + "/" + str(posmod(p, 19)))


static func flag(n: int) -> Texture2D:
	return picture("flag/" + str(n))


## Frame selection precedes mirroring, so the order remains correct for either side.
static func figure(sprite: String, side: int, kind: String, frame = 0) -> Texture2D:
	if not enabled:
		return null
	var id = OLD.get(sprite, sprite)
	if not id in data.units:
		return null
	var n: int = teams[side]
	var path = "units/%d/%s_%s" % [n, id, kind]
	var sheet = picture(path)
	if not sheet:
		return null
	var h = sheet.get_height()
	var count = int(sheet.get_width() / h)
	var index = posmod(int(frame), count)
	var flip = bool(data.factions[n - 1][3]) != (side == 1)
	if count == 1 and not flip:
		return sheet
	var key = "%s:%d:%d" % [path, index, int(flip)]
	if not _textures.has(key):
		if flip:
			var cropped = sheet.get_image().get_region(Rect2i(h * index, 0, h, h))
			cropped.flip_x()
			_textures[key] = ImageTexture.create_from_image(cropped)
		else:
			var slice = AtlasTexture.new()
			slice.atlas = sheet
			slice.region = Rect2(h * index, 0, h, h)
			slice.filter_clip = true
			_textures[key] = slice
	return _textures[key]


static func bust(co) -> Rect2:
	var key = int(co.portrait) % 19
	if key not in _bounds:
		var tex = face(co, "art")
		var rect = tex.get_image().get_used_rect()
		var width = clampi(roundi(rect.size.y * .60), 384, tex.get_width())
		var x = clampi(roundi(rect.get_center().x - width * .5), 0, tex.get_width() - width)
		_bounds[key] = Rect2(x, maxi(0, rect.position.y - 14), width, width)
	return _bounds[key]


## A single alpha silhouette is reused for the outline of every visible piece
## in this pose. Identical pieces share their texture across all boards.
static func silhouette(icon):
	if DisplayServer.get_name() == "headless":
		return icon
	var key = icon.get_instance_id()
	if not _masks.has(key):
		var src = icon.get_image()
		if not src or src.is_empty():
			return icon
		if src.is_compressed():
			src.decompress()
		var result = Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
		var white = result.duplicate()
		white.fill(Color.WHITE)
		result.blit_rect_mask(white, src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i.ZERO)
		if _masks.size() >= 512:
			_masks.clear()
		_masks[key] = ImageTexture.create_from_image(result)
	return _masks[key]


static func tile(sprite: String, side: int) -> Texture2D:
	if not enabled or sprite not in data.terrain:
		return null
	var suffix = ""
	if sprite in ["hq", "factory", "airport", "port", "city", "silo", "relay", "turret"]:
		suffix = "_" + str(0 if side < 0 else teams[side])
	return picture("tiles/" + sprite + suffix)


## Only call this on built-in copy. Keep names and dialogue supplied by players intact.
static func ui(text: String) -> String:
	if not enabled:
		return text
	return (
		text
		. replace("湛蓝方", "一方")
		. replace("朱红方", "二方")
		. replace("湛蓝", "一方")
		. replace("朱红", "二方")
		. replace("蓝方", "一方")
		. replace("红方", "二方")
		. replace("蓝胜岔路", "一方岔路")
		. replace("主灯塔", "总部")
		. replace("夺灯塔", "夺总部")
		. replace("灯塔", "总部")
		. replace("装配站", "工厂")
		. replace("船坞", "港口")
		. replace("飞行坪", "机场")
		. replace("内置群岛", "内置内容包")
	)
