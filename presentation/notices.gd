extends "res://presentation/ink.gd"
## The same notices are shipped with the downloads, including offline builds.
const LABELS = ["关于本作", "Godot 引擎", "引擎依赖", "中文字体", "音乐制作"]
const FILES = [
	"ABOUT.txt",
	"Godot-LICENSE.txt",
	"Godot-COPYRIGHT.txt",
	"NotoSansSC-OFL.txt",
	"GeneralUser-GS.txt"
]
var driver
var page = 0
var paper = RichTextLabel.new()


static func available() -> bool:
	return FileAccess.file_exists("res://licenses/ABOUT.txt")


func _ready():
	driver = get_parent()
	init_face()
	paper.position = Vector2(77, 225)
	paper.size = Vector2(1125, 412)
	paper.selection_enabled = true
	paper.bbcode_enabled = false
	paper.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	paper.add_theme_color_override("default_color", WHITE)
	paper.add_theme_constant_override("line_separation", 5)
	paper.add_theme_font_override("normal_font", regular)
	add_child(paper)


func on_text(point: Vector2) -> bool:
	return paper.get_rect().has_point(point)


func open(index: int):
	page = posmod(index, FILES.size())
	paper.add_theme_font_size_override("normal_font_size", 21 if page == 0 else 17)
	paper.text = FileAccess.get_file_as_string("res://licenses/" + FILES[page])
	paper.get_v_scroll_bar().value = 0
	paper.scroll_to_line.call_deferred(0)
	queue_redraw()


func scroll_text(direction: int):
	paper.get_v_scroll_bar().value += direction * 293


func close():
	driver.display(driver.front)


func act(cmd):
	match cmd:
		"next", "right":
			open(page + 1)
		"prev", "left":
			open(page - 1)
		"up":
			scroll_text(-1)
		"down", "accept":
			scroll_text(1)
		"pause", "back":
			close()


func _draw():
	hitboxes.clear()
	background()
	txt(54, 51, "制作与许可", 34, CREAM, 1)
	var version = ProjectSettings.get_setting("application/config/version", "")
	txt(306, 56, "群岛战棋   /   破晓前线    v" + version, 20, AQUA, 1)
	button(1056, 26, 174, 50, "返回  " + key_text("Esc"), "back", close)
	for n in LABELS.size():
		button(50 + n * 238, 125, 226, 51, LABELS[n], str(n), open.bind(n), n == page)
	card(48, 199, 1184, 460, Color("0c2137f5"), EDGE, false, 7)
	txt(54, 695, "离线可查   /   " + FILES[page], 18, DIM)
	button(902, 675, 157, 46, "上翻", "up", scroll_text.bind(-1), false, AQUA, 17)
	button(1072, 675, 157, 46, "下翻", "down", scroll_text.bind(1), false, AQUA, 17)
	hints([["← →", "切换文档"], ["↑ ↓", "翻阅"], ["Esc", "返回"]])
