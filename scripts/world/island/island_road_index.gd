class_name IslandRoadIndex
extends RefCounted
## Exact distance from a point to the island's road surfaces.
##
## `IslandHeightfield.is_on_road()` reads a mask on the 12.5 m height grid, which
## is right for keeping scatter off the road bench but too coarse to stand a post
## a metre beside the asphalt. This indexes every road segment in a coarse grid,
## so `clearance()` is a handful of segment checks instead of a walk over every
## road.

var cell: float = 25.0
## Grid cell -> Array of `[road_index, a, b, half_width]`.
var _grid: Dictionary = {}
var roads: Array[Dictionary] = []


func build(field: IslandHeightfield) -> void:
	roads = field.roads
	_grid.clear()
	for road_index in roads.size():
		var road := roads[road_index]
		var points: PackedVector3Array = road["points"]
		var half_width: float = float(road["width"]) * 0.5
		for index in range(points.size() - 1):
			var a := points[index]
			var b := points[index + 1]
			var reach := half_width + 40.0
			var i0 := int(floor((minf(a.x, b.x) - reach) / cell))
			var i1 := int(floor((maxf(a.x, b.x) + reach) / cell))
			var j0 := int(floor((minf(a.z, b.z) - reach) / cell))
			var j1 := int(floor((maxf(a.z, b.z) + reach) / cell))
			for j in range(j0, j1 + 1):
				for i in range(i0, i1 + 1):
					var key := Vector2i(i, j)
					if not _grid.has(key):
						_grid[key] = []
					(_grid[key] as Array).append([road_index, a, b, half_width])


## Distance from the point to the nearest road edge, in metres; negative on the
## road. Roads in `ignore` are skipped. Returns `INF` when no road is within a
## grid cell.
func clearance(x: float, z: float, ignore: int = -1) -> float:
	var key := Vector2i(int(floor(x / cell)), int(floor(z / cell)))
	if not _grid.has(key):
		return INF

	var best := INF
	var p := Vector2(x, z)
	for entry: Array in _grid[key]:
		if int(entry[0]) == ignore:
			continue
		var a3: Vector3 = entry[1]
		var b3: Vector3 = entry[2]
		var a := Vector2(a3.x, a3.z)
		var b := Vector2(b3.x, b3.z)
		var ab := b - a
		var t := 0.0
		if ab.length_squared() > 0.0001:
			t = clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var distance := p.distance_to(a + ab * t) - float(entry[3])
		best = minf(best, distance)

	return best
