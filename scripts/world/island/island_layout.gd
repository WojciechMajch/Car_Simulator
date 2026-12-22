class_name IslandLayout
extends RefCounted
## Reads the island geography from `data/island_layout.json`.
##
## The basin outline, mountain masses and camp sites are stored in
## reference-drawing pixels so they can be compared with the drawing and nudged
## by hand. Everything the loader hands back is world metres. Roads and the
## highway are authored in metres because they are not part of the drawing.

const DEFAULT_PATH := "res://data/island_layout.json"

var width: float = 8000.0
var depth: float = 5000.0
var image_size: Vector2 = Vector2(1124.0, 622.0)

## The outline of the playable basin. The perimeter range stands just outside it.
var basin: PackedVector2Array = PackedVector2Array()
var mountains: Array[Dictionary] = []
var camps: Array[Dictionary] = []
## Flat building sites (junkyards and points of interest), authored in world metres.
var sites: Array[Dictionary] = []
var roads: Array[Dictionary] = []
var highway: Dictionary = {}
var passes: Array[PackedVector3Array] = []


static func load_from_file(path: String = DEFAULT_PATH) -> IslandLayout:
	if not FileAccess.file_exists(path):
		push_error("IslandLayout: layout file not found at %s" % path)
		return null

	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("IslandLayout: layout file %s is empty" % path)
		return null

	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("IslandLayout: %s is not a JSON object" % path)
		return null

	var layout := IslandLayout.new()
	layout._read(parsed)
	return layout


## Converts a point on the reference drawing to world metres.
func pixel_to_world(pixel: Vector2) -> Vector2:
	var u := pixel.x / maxf(image_size.x, 1.0)
	var v := pixel.y / maxf(image_size.y, 1.0)
	return Vector2((u - 0.5) * width, (v - 0.5) * depth)


func _read(data: Dictionary) -> void:
	var world: Dictionary = data.get("world", {})
	width = _number(world.get("width"), 8000.0)
	depth = _number(world.get("depth"), 5000.0)
	image_size = _vector2(world.get("image_size"), Vector2(1124.0, 622.0))

	basin = PackedVector2Array()
	for entry in data.get("basin_pixels", []):
		basin.append(pixel_to_world(_vector2(entry, Vector2.ZERO)))

	mountains = _read_mountains(data.get("mountains", []))
	camps = _read_camps(data.get("camps", []))
	sites = _read_sites(data.get("sites", []))
	highway = _read_road(data.get("highway", {}))
	roads = _read_roads(data.get("roads", []))
	passes.clear()
	for route in data.get("passes", []):
		var path := PackedVector3Array()
		for entry in route:
			var point := _vector2(entry, Vector2.ZERO)
			path.append(Vector3(point.x, 0.0, point.y))
		if path.size() >= 2:
			passes.append(path)


func _read_mountains(source: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry in source:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var data: Dictionary = entry
		var center := pixel_to_world(_vector2(data.get("px"), Vector2.ZERO))
		var radii := _vector2(data.get("radius_px"), Vector2(40.0, 30.0))
		var half_x := absf(radii.x) * width / maxf(image_size.x, 1.0)
		var half_z := absf(radii.y) * depth / maxf(image_size.y, 1.0)
		result.append({
			"name": String(data.get("name", "Mountain")),
			"x": center.x,
			"z": center.y,
			"rx": maxf(half_x, 20.0),
			"rz": maxf(half_z, 20.0),
			"height": _number(data.get("height"), 200.0),
			"plateau": clampf(_number(data.get("plateau"), 0.3), 0.02, 0.9),
			"rotation": _number(data.get("rotation"), 0.0),
			"roughness": _number(data.get("roughness"), 8.0),
			"sharpness": maxf(_number(data.get("sharpness"), 1.2), 0.5),
		})
	return result


func _read_camps(source: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry in source:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var data: Dictionary = entry
		var center := pixel_to_world(_vector2(data.get("px"), Vector2.ZERO))
		result.append({
			"name": String(data.get("name", "Camp")),
			"x": center.x,
			"z": center.y,
			"radius": _number(data.get("radius"), 85.0),
			"access": String(data.get("access", "dirt")),
			"advantage": String(data.get("advantage", "")),
		})
	return result


func _read_sites(source: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry in source:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var data: Dictionary = entry
		result.append({
			"name": String(data.get("name", "Site")),
			# Empty for junkyard pads; a POI kind ("diner", "checkpoint", ...) otherwise.
			"kind": String(data.get("kind", "")),
			"x": _number(data.get("x"), 0.0),
			"z": _number(data.get("z"), 0.0),
			"rotation": _number(data.get("rotation"), 0.0),
			"radius": maxf(_number(data.get("radius"), 50.0), 5.0),
			"blend": maxf(_number(data.get("blend"), 30.0), 1.0),
			"pad_height": _number(data.get("height"), NAN),
		})
	return result


func _read_roads(source: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry in source:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var road := _read_road(entry)
		if not road.is_empty():
			result.append(road)
	return result


func _read_road(data: Dictionary) -> Dictionary:
	if data.is_empty():
		return {}

	var points: PackedVector2Array = PackedVector2Array()
	for entry in data.get("points", []):
		points.append(_vector2(entry, Vector2.ZERO))
	if points.is_empty():
		for entry in data.get("points_px", []):
			points.append(pixel_to_world(_vector2(entry, Vector2.ZERO)))

	return {
		"name": String(data.get("name", "Road")),
		"surface": String(data.get("surface", "dirt")),
		"width": _number(data.get("width"), 6.0),
		"max_grade": _number(data.get("max_grade"), 0.14),
		"blend": _number(data.get("blend"), 22.0),
		"points": points,
	}


func _number(value: Variant, fallback: float) -> float:
	if typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT:
		return float(value)
	return fallback


func _vector2(value: Variant, fallback: Vector2) -> Vector2:
	if typeof(value) != TYPE_ARRAY:
		return fallback
	var list: Array = value
	if list.size() < 2:
		return fallback
	return Vector2(_number(list[0], fallback.x), _number(list[1], fallback.y))
