extends RefCounted
## Keep a destination intact if the write fails, including while exporting large rosters.
const MAX_BYTES = 524288


static func write(path: String, lines: Array) -> String:
	if path.get_extension().to_lower() != "csv":
		return "请使用 .csv 扩展名"
	var temp = path + ".%d-%d.tmp" % [OS.get_process_id(), Time.get_ticks_usec()]
	var f = FileAccess.open(temp, FileAccess.WRITE)
	if not f:
		return "无法写入此目录"
	for line in lines:
		f.store_csv_line(PackedStringArray(line))
	f.flush()
	var ok = f.get_error() == OK and f.get_length() <= MAX_BYTES
	f.close()
	var scratch = ProjectSettings.globalize_path(temp)
	if not ok or DirAccess.rename_absolute(scratch, ProjectSettings.globalize_path(path)) != OK:
		DirAccess.remove_absolute(scratch)
		return "写入 CSV 失败"
	return ""


static func text(name):
	# Keep user-supplied names as text in spreadsheet applications. The stable ID is separate.
	var first = name.strip_edges().left(1)
	return "'" + name if first in ["=", "+", "-", "@", "'"] or name.begins_with("\t") else name


static func decode(name):
	if name.begins_with("'") and text(name.substr(1)) == name:
		return name.substr(1)
	return name
