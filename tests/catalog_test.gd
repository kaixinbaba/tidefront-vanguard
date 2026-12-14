extends SceneTree
const Catalog = preload("res://core/catalog.gd")


func _init():
	var pack = Catalog.stock()
	var problem = Catalog.validate(pack)
	if problem:
		printerr("INVALID ", problem)
		quit(1)
		return
	print("PACK OK ", pack.maps.size(), " maps · ", pack.units.size(), " units")
	quit(0)
