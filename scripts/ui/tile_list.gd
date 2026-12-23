class_name TileList
extends RefCounted
## Fills a grid with tiles and keeps the ones that still look the same, so a change
## to one hero or item doesn't rebuild the whole collection.

var _grid: Container
var _tiles := {}   # key -> {"look": Array, "tile": Control}


func _init(grid: Container) -> void:
	_grid = grid


## key_of(item): what identifies the item, such as its uid.
## look_of(item): everything the tile shows. When it changes, make(item) builds a new tile.
func fill(items: Array, key_of: Callable, look_of: Callable, make: Callable) -> void:
	var old := _tiles
	_tiles = {}
	var order: Array[Control] = []
	for item in items:
		var key = key_of.call(item)
		var look: Array = look_of.call(item)
		var tile: Control = _reuse(old.get(key), look)
		if tile == null:
			tile = make.call(item)
			_grid.add_child(tile)
		_tiles[key] = {"look": look, "tile": tile}
		order.append(tile)
	_remove_others(order)
	for i in order.size():
		if order[i].get_index() != i:
			_grid.move_child(order[i], i)


func _reuse(known, look: Array) -> Control:
	if known == null or known["look"] != look:
		return null
	var tile = known["tile"]
	if not is_instance_valid(tile) or tile.is_queued_for_deletion():
		return null
	return tile


func _remove_others(keep: Array[Control]) -> void:
	var kept := {}
	for tile in keep:
		kept[tile] = true
	for c in _grid.get_children():
		if not kept.has(c):
			c.hide()
			_grid.move_child(c, -1)
			c.queue_free()
