extends SceneTree
## Create editable copies with the same writers and validators as the game's workshop.
const C = preload("res://core/catalog.gd")
const Manifest = preload("res://workshop/manifest.gd")
const Matrix = preload("res://workshop/damage_table.gd")
const Army = preload("res://workshop/roster_table.gd")
const Tables = preload("res://workshop/command_table.gd")
const Workshop = preload("res://workshop/document.gd")
const Book = preload("res://workshop/campaign_book.gd")


func _init():
	var args = OS.get_cmdline_user_args()
	if (
		not C.Edition.enabled
		or args.size() != 2
		or args[0] != "--kit"
		or not args[1].is_absolute_path()
	):
		printerr("Use -- --kit /new/absolute/path in the staged project")
		quit(1)
		return
	var folder = args[1].simplify_path()
	if DirAccess.dir_exists_absolute(folder) or DirAccess.make_dir_recursive_absolute(folder) != OK:
		printerr("Use a fresh directory")
		quit(1)
		return
	var failure = write_kit(folder)
	if failure:
		printerr("FAIL ", failure)
		quit(1)
		return
	print("VANGUARD KIT OK csv=7 JSON=2")
	quit(0)


func write_kit(folder):
	var doc = Workshop.new()
	doc.open(C.stock())
	var data = doc.data
	for name in ["Vanguard.json", "Three-Islands.json"]:
		var path = folder.path_join(name)
		var source = data.duplicate(true)
		if name == "Three-Islands.json":
			var custom = Workshop.new()
			custom.open(source)
			var result = Book.starter(custom)
			if result:
				return result
			source = custom.data
			source.name = "破晓前线 · 三关样板"
		if C.validate(source) or C.save_json(path, source) or C.validate(C.load_json(path)):
			return name
	var issue = _army(folder, doc)
	if issue:
		return issue
	return _people(folder, doc)


func _army(folder, doc):
	var data = doc.data
	var roster = folder.path_join("units.csv")
	if Army.export_file(roster, data.units):
		return "units.csv"
	var read = Army.inspect_file(roster, doc)
	if read.error or read.count:
		return "units.csv reimport failed"
	for full in [true, false]:
		var path = folder.path_join("matchups.csv" if full else "overrides.csv")
		if Matrix.export_file(path, data.units, full):
			return path
		var result = Matrix.inspect_file(path, data.units)
		if result.error or (not full and result.count):
			return "matchups roundtrip"
	return ""


func _people(folder, doc):
	var data = doc.data
	for group in Tables.HEADERS:
		var path = folder.path_join(group + ".csv")
		if Tables.export_file(path, group, data[group]):
			return path
		var result = Tables.inspect_file(path, group, doc)
		if result.error or result.count:
			return group
	var manifest = Manifest.snapshot(data)
	for prices in [true, false]:
		var path = folder.path_join("prices.csv" if prices else "inventory.csv")
		var expectation = {"units": manifest.units} if prices else manifest
		if Manifest.save(path, manifest, prices) or Manifest.read(path).get("data") != expectation:
			return path
	return ""
