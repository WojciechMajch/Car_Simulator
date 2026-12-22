class_name IslandHeightfield
extends RefCounted
## The island's height field: one grid sampled from the basin floor, the mountain
## masses and the perimeter range, with every road and camp bench carved into it.
##
## The playable world is a desert basin enclosed by a continuous mountain range.
## The traced outline is where that range stands: it is turned into a signed
## distance field (positive inside the basin, negative into the rock) by
## rasterising the outline and running a chamfer distance transform, so the foot
## of the range costs a table lookup per sample instead of a distance check
## against every segment of the outline.
## `get_height()`, `get_normal()`, `basin_distance()`, `is_on_road()` and
## `is_in_camp()` are the read side the terrain, road, camp and scatter builders
## share.

enum Surface { PAVED, GRAVEL, DIRT, OFFROAD }

## Distance between two height samples, in metres. It divides both world axes
## evenly so chunks line up with the grid.
var cell_size: float = 12.5

var layout: IslandLayout
var width: float = 8000.0
var depth: float = 5000.0
var terrain_seed: int = 20261208

## Height of the open desert basin floor, in metres.
var plateau_level: float = 48.0
var plains_amplitude: float = 15.0
var ridge_amplitude: float = 6.0
var valley_depth: float = 14.0
var wash_depth: float = 5.0
var detail_amplitude: float = 1.8

## The perimeter range.
##
## Its foot line sits `rim_inset` metres outside the basin outline. It is kept
## small on purpose: the outline already comes within about 80 m of the edge of
## the world at the south-east spit, and the range needs that ground to stand on.
## From the foot the ground climbs through an apron of talus and then a face
## steeper than 45 degrees all the way to the crest, so neither a car nor a walker
## can leave the basin over the mountains.
var rim_inset: float = 30.0
## Horizontal run of the talus apron inside the foot line, in metres.
var rim_apron: float = 260.0
## Height the apron gains at the foot, in metres.
var rim_apron_rise: float = 32.0
## Crest height above the basin floor, in metres. The range varies across its
## whole spread, so some sections are dramatically taller than others.
var rim_crest_min: float = 240.0
var rim_crest_max: float = 470.0
## Horizontal run from the foot to the crest, as a fraction of the crest height.
## At 0.6 the face is never gentler than about 50 degrees, which is what makes it
## impassable; raising it towards 1.0 produces climbable hillsides.
var rim_cliff_ratio: float = 0.6
## How far the far side of the range falls away again, as a fraction of the
## crest, so the skyline is a ridge and not the flat top of a hill.
var rim_back_drop: float = 0.5
var rim_back_drop_run: float = 220.0
## Rock relief cut into the face, in metres. Kept small: anything larger can carve
## a ledge wide enough to walk a route up.
var rim_crag: float = 5.0

var road_step: float = 8.0
var road_smooth_metres: float = 72.0
## Narrowest embankment beside a road bed, in metres.
const EMBANKMENT_MIN := 6.0
## Length of the ramp over which a lesser road meets a better one's height.
const PIN_RAMP := 60.0
const SEGMENT_CELL := 50.0
var camp_blend: float = 45.0

## Dunes: soft, asymmetric sand waves whose crests run across the wind. They rise
## in the dune sea (coast zone) and in patches of the western desert.
var dune_height: float = 7.0
var dune_wavelength: float = 110.0
var dune_wind: Vector2 = Vector2(0.8, 0.6)

## Dry lakes: closed hollows of the basin floor filled flat to `lake_level`, a
## salt and clay pan with a crack pattern (drawn by the terrain shader). Only
## hollows of at least `lake_min_points` grid points whose surrounding roads and
## camps all lie `lake_freeboard` above the pan become lakes.
var lake_level: float = 43.0
var lake_min_points: int = 600
var lake_freeboard: float = 0.8
var salt_color: Color = Color(0.93, 0.89, 0.8)
## Pan weight per grid point, `0..1`: 1 on the pan, softer on its shore.
var playa: PackedFloat32Array = PackedFloat32Array()
## Centre and size (grid points) of each dry lake.
var dry_lakes: Array[Dictionary] = []

# The terrain palette. These are albedos, not the final picture: a desert that
# is lit by a warm low sun and a bright sky turns anything above about 0.75
# luminance into white. The sand is therefore a mid golden yellow, the washes a
# dusty beige, and the rock a dark warm grey-brown, so the sunlit result stays
# sun-baked instead of looking like snow.
var sand_color: Color = Color(0.82, 0.6, 0.36)
var dirt_color: Color = Color(0.62, 0.42, 0.28)
var gravel_color: Color = Color(0.66, 0.58, 0.46)
var rock_color: Color = Color(0.28, 0.24, 0.21)
var sandstone_color: Color = Color(0.76, 0.46, 0.34)
var sediment_color: Color = Color(0.88, 0.74, 0.54)
var mesa_top_color: Color = Color(0.8, 0.56, 0.36)
var highland_color: Color = Color(0.66, 0.44, 0.34)
## The perimeter range: weathered grey-brown stone, darker than the basin floor, so
## the wall behind the flats reads as rock and never as snow.
var wall_rock_color: Color = Color(0.62, 0.5, 0.48)
var rock_slope_min: float = 0.2
var rock_slope_max: float = 0.46
## Low-poly mountains (docs/ART_STYLE.md): steep ground is laid onto planes of
## `facet_stride` cells, so slopes show large flat triangles. The heights
## themselves change, so meshes, collision and props all agree.
var facet_stride: int = 3
var facet_slope_min: float = 0.12
var facet_slope_full: float = 0.3

var cols: int = 0
var rows: int = 0
var cell_x: float = 1.0
var cell_z: float = 1.0
var heights: PackedFloat32Array = PackedFloat32Array()
## Signed distance to the foot of the perimeter range per grid point, in metres:
## positive inside the playable basin, negative once the ground is rock.
var basin: PackedFloat32Array = PackedFloat32Array()
var road_mask: PackedByteArray = PackedByteArray()
var camp_mask: PackedByteArray = PackedByteArray()
var roads: Array[Dictionary] = []
var camps: Array[Dictionary] = []
## Flattened building sites from the layout, with their pad `height`.
var sites: Array[Dictionary] = []
var mountains: Array[Dictionary] = []
## The biome zones, which colour the basin floor. Colour only: the heights never
## read them.
var zones: IslandZones

var _built: bool = false
## Rows of the height grid one worker task samples.
const ROW_BAND := 25
## Depth of the ravine below the end of a `cliff_end` road.
const CLIFF_DROP := 26.0
# Road carving state; see `_build_and_carve_roads()`.
var _uncut_heights: PackedFloat32Array = PackedFloat32Array()
var _carve_weight: PackedFloat32Array = PackedFloat32Array()
# Distance from each grid point to the nearest road's level bed, in metres.
var _bed_gap: PackedFloat32Array = PackedFloat32Array()
var _segment_grid: Dictionary = {}
var _plains_noise := FastNoiseLite.new()
var _ridge_noise := FastNoiseLite.new()
var _valley_noise := FastNoiseLite.new()
var _wash_noise := FastNoiseLite.new()
var _detail_noise := FastNoiseLite.new()
var _warp_noise := FastNoiseLite.new()
var _rim_noise := FastNoiseLite.new()
var _mountain_noise := FastNoiseLite.new()
var _perimeter_noise := FastNoiseLite.new()
var _crag_noise := FastNoiseLite.new()
var _color_noise := FastNoiseLite.new()
var _gravel_noise := FastNoiseLite.new()
var _scrub_noise := FastNoiseLite.new()
var _dune_noise := FastNoiseLite.new()


## Sets the field up from a layout. Must be called before `build()`.
func configure(
	layout_data: IslandLayout,
	world_width: float,
	world_depth: float,
	sample_size: float,
	seed_value: int
) -> void:
	layout = layout_data
	width = world_width
	depth = world_depth
	cell_size = maxf(sample_size, 2.0)
	terrain_seed = seed_value


func build() -> void:
	if _built:
		return
	if layout == null:
		push_error("IslandHeightfield: no layout configured.")
		return
	_built = true

	_init_noise()
	_init_grid()
	if zones == null:
		zones = IslandZones.new(terrain_seed)
	_prepare_mountains()
	_build_basin_field()
	_sample_natural_heights()
	_flatten_camps()
	_facet_mountains()
	_flatten_sites()
	_blend_portals()
	# Before the roads, so the tracks through the passes are graded on the pass
	# floor and keep their own bed.
	for path in layout.passes:
		_carve_pass(_spline(path))
	_build_and_carve_roads()
	_restore_pads()
	_cut_cliffs()
	_fill_dry_lakes()


# Follow the lowest climbable profile from both mouths. Smooth the
# saddle between them without cutting down the peaks on either side.
func _carve_pass(path: PackedVector3Array) -> void:
	for i in path.size():
		path[i].y = get_surface_height(path[i].x, path[i].z)
	for direction: int in [1, -1]:
		for step in range(1, path.size()):
			var i: int = step if direction == 1 else path.size() - 1 - step
			var prev := path[i - direction]
			var run := Vector2(path[i].x - prev.x, path[i].z - prev.z).length()
			path[i].y = minf(path[i].y, prev.y + run * 0.11)
	path = _smooth_heights(path, 8)

	# Overlapping cuts vary in width and flank pitch. No road mask,
	# paving or separate collision is added to the terrain.
	var original := heights.duplicate()
	var nearest := PackedFloat32Array()
	nearest.resize(heights.size())
	nearest.fill(INF)
	var half := Vector2(width, depth) * 0.5
	var spacing := Vector2(cell_x, cell_z)
	var reach := ceili(175.0 / cell_size)
	for k in path.size() - 1:
		var point := path[k]
		var next := path[k + 1]
		var center := Vector2(point.x, point.z)
		var grid := Vector2i((center + half) / spacing)
		for j in range(maxi(0, grid.y - reach), mini(rows, grid.y + reach) + 1):
			for i in range(maxi(0, grid.x - reach), mini(cols, grid.x + reach) + 1):
				var cell := j * (cols + 1) + i
				var pos := Vector2(i, j) * spacing - half
				var hit := _segment_hit(pos.x, pos.y, point, next)
				if hit.x >= 175.0 or hit.x >= nearest[cell]:
					continue
				nearest[cell] = hit.x
				var floor_width := 47.0 + 12.0 * _warp_noise.get_noise_2d(pos.x, pos.y)
				var wall := 145.0 + 30.0 * _crag_noise.get_noise_2d(pos.x, pos.y)
				var weight := 1.0 - smoothstep(floor_width, wall, hit.x)
				var along := float(k) + hit.y
				weight *= smoothstep(0.0, 12.0, minf(along, path.size() - 1 - along))
				var floor_y := lerpf(point.y, next.y, hit.y) + 0.0007 * hit.x * hit.x
				floor_y += _warp_noise.get_noise_2d(pos.x, pos.y) * 1.6
				heights[cell] = lerpf(original[cell], floor_y, weight)


## Interpolated terrain height at a world position, in metres.
func get_height(x: float, z: float) -> float:
	if heights.is_empty():
		return plateau_level

	var column := clampf((x + width * 0.5) / cell_x, 0.0, float(cols))
	var row := clampf((z + depth * 0.5) / cell_z, 0.0, float(rows))
	var i := mini(int(column), cols - 1)
	var j := mini(int(row), rows - 1)
	var tx := column - float(i)
	var tz := row - float(j)
	var stride := cols + 1

	var h00 := heights[j * stride + i]
	var h10 := heights[j * stride + i + 1]
	var h01 := heights[(j + 1) * stride + i]
	var h11 := heights[(j + 1) * stride + i + 1]

	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)


## Unit normal of the terrain at a world position.
func get_normal(x: float, z: float) -> Vector3:
	var step := maxf(cell_x, 1.0)
	var left := get_height(x - step, z)
	var right := get_height(x + step, z)
	var back := get_height(x, z - step)
	var front := get_height(x, z + step)

	return Vector3(left - right, 2.0 * step, back - front).normalized()


## Signed distance to the foot of the perimeter range, in metres. Positive inside
## the playable basin, zero at the foot, negative inside the mountains.
func basin_distance(x: float, z: float) -> float:
	if basin.is_empty():
		return -1.0
	var i := clampi(int(round((x + width * 0.5) / cell_x)), 0, cols)
	var j := clampi(int(round((z + depth * 0.5) / cell_z)), 0, rows)

	return basin[j * (cols + 1) + i]


func is_on_road(x: float, z: float) -> bool:
	if road_mask.is_empty():
		return false
	var i := clampi(int(round((x + width * 0.5) / cell_x)), 0, cols)
	var j := clampi(int(round((z + depth * 0.5) / cell_z)), 0, rows)

	return road_mask[j * (cols + 1) + i] != 0


## How much a point is part of a dry lake pan, `0..1`.
func playa_weight(x: float, z: float) -> float:
	if Vector2((x - 650.0) / 625.0, (z + 240.0) / 380.0).length() < 0.7:
		return 1.0
	if playa.is_empty():
		return 0.0
	var i := clampi(int(round((x + width * 0.5) / cell_x)), 0, cols)
	var j := clampi(int(round((z + depth * 0.5) / cell_z)), 0, rows)

	return playa[j * (cols + 1) + i]


func is_in_camp(x: float, z: float) -> bool:
	if camp_mask.is_empty():
		return false
	var i := clampi(int(round((x + width * 0.5) / cell_x)), 0, cols)
	var j := clampi(int(round((z + depth * 0.5) / cell_z)), 0, rows)

	return camp_mask[j * (cols + 1) + i] != 0


## How likely sparse desert vegetation is at a point, `0..1`. Dry washes are the
## greenest ground and bare mountain rock the barest.
func get_scrub_density(x: float, z: float) -> float:
	var fertility := 0.5 + 0.5 * _scrub_noise.get_noise_2d(x, z)
	var height := get_height(x, z)
	var barren := smoothstep(plateau_level + 60.0, plateau_level + 170.0, height)

	return clampf(fertility * 0.75 + 0.45 * _wash_mask(x, z) - barren * 0.55, 0.0, 1.0)


## Vertex colour of the terrain at a point: sand, dirt, gravel, sandstone and
## exposed rock blended by noise, height and slope, plus wash sediment, and the
## darker layered stone of the perimeter range.
func get_vertex_color(x: float, z: float, height: float, normal: Vector3) -> Color:
	var slope := 1.0 - normal.y
	var rock := smoothstep(rock_slope_min, rock_slope_max, slope)
	var high := smoothstep(plateau_level + 45.0, plateau_level + 165.0, height)

	if zones == null:
		zones = IslandZones.new(terrain_seed)

	# The basin floor takes its colour from the zone it lies in; the dirt, gravel
	# and wash patches stay as a lighter touch on top of it.
	var floor_color: Color = zones.ground_color(x, z)
	var color := floor_color
	color = color.lerp(dirt_color, smoothstep(0.1, 0.7, _color_noise.get_noise_2d(x, z)) * 0.25)
	var gravel := smoothstep(0.3, 0.8, _gravel_noise.get_noise_2d(x, z))
	color = color.lerp(gravel_color, gravel * 0.25)
	# Washes are a lighter shade of the zone's own ground, not a separate yellow.
	color = color.lerp(floor_color.lightened(0.12), _wash_mask(x, z) * 0.4)

	# The mountains are a different material from the flats: sun-baked sandstone
	# on top, darker grey-brown rock on the faces, so the two read apart at a
	# distance without a hard line between them.
	color = color.lerp(mesa_top_color.lerp(floor_color, 0.4), high * 0.6)
	color = color.lerp(sandstone_color if high > 0.35 else highland_color, rock * 0.9)
	color = color.lerp(highland_color, high * 0.3)

	# The perimeter range is its own material: weathered grey-brown rock with
	# horizontal sandstone ledges, so the wall enclosing the basin reads as
	# layered, eroded stone instead of a pale hill.
	var wall := smoothstep(60.0, -140.0, basin_distance(x, z))
	var strata := 0.5 + 0.5 * sin(height * 0.11 + _color_noise.get_noise_2d(x, z) * 3.0)
	color = color.lerp(wall_rock_color, wall * (0.35 + 0.45 * rock))
	color = color.lerp(sediment_color, wall * rock * strata * 0.3)

	var shade := 0.9 + 0.1 * (0.5 + 0.5 * _detail_noise.get_noise_2d(x, z))

	# Dry lake pans are pale salt and clay; alpha carries the pan weight
	# inverted (1 = ordinary ground) so the terrain shader can crack the pan.
	var pan := playa_weight(x, z)
	color = color.lerp(salt_color, pan * 0.85)

	return Color(color.r * shade, color.g * shade, color.b * shade, 1.0 - pan)


## Height of the rendered terrain surface under a world position: the same
## triangle the chunk meshes draw and the collision shape uses, not the smooth
## bilinear interpolation of `get_height()`.
##
## The road ribbons sit a couple of centimetres above this, so they follow the
## ground that actually carries the wheels instead of the pre-carve road line.
## That is what stops the asphalt from dipping under the terrain in the bends.
func get_surface_height(x: float, z: float) -> float:
	if heights.is_empty():
		return plateau_level

	var column := clampf((x + width * 0.5) / cell_x, 0.0, float(cols))
	var row := clampf((z + depth * 0.5) / cell_z, 0.0, float(rows))
	var i := mini(int(column), cols - 1)
	var j := mini(int(row), rows - 1)
	var tx := column - float(i)
	var tz := row - float(j)
	var stride := cols + 1

	var h00 := heights[j * stride + i]
	var h10 := heights[j * stride + i + 1]
	var h01 := heights[(j + 1) * stride + i]
	var h11 := heights[(j + 1) * stride + i + 1]

	# The chunk meshes split each quad along the same diagonal: (i, j) to
	# (i + 1, j + 1).
	if tx + tz <= 1.0:
		return h00 + (h10 - h00) * tx + (h01 - h00) * tz

	return h11 + (h01 - h11) * (1.0 - tx) + (h10 - h11) * (1.0 - tz)


func _init_noise() -> void:
	_configure(_plains_noise, 0.00055, 4, FastNoiseLite.FRACTAL_FBM)
	_configure(_ridge_noise, 0.0016, 3, FastNoiseLite.FRACTAL_FBM)
	_configure(_valley_noise, 0.00042, 3, FastNoiseLite.FRACTAL_FBM)
	_configure(_wash_noise, 0.0011, 3, FastNoiseLite.FRACTAL_RIDGED)
	_configure(_detail_noise, 0.03, 2, FastNoiseLite.FRACTAL_FBM)
	_configure(_warp_noise, 0.004, 2, FastNoiseLite.FRACTAL_FBM)
	_configure(_rim_noise, 0.02, 3, FastNoiseLite.FRACTAL_RIDGED)
	_configure(_mountain_noise, 0.002, 3, FastNoiseLite.FRACTAL_RIDGED)
	_configure(_perimeter_noise, 0.0008, 3, FastNoiseLite.FRACTAL_RIDGED)
	_configure(_crag_noise, 0.008, 2, FastNoiseLite.FRACTAL_RIDGED)
	_configure(_color_noise, 0.0035, 3, FastNoiseLite.FRACTAL_FBM)
	_configure(_gravel_noise, 0.008, 2, FastNoiseLite.FRACTAL_FBM)
	_configure(_scrub_noise, 0.0009, 3, FastNoiseLite.FRACTAL_FBM)
	_configure(_dune_noise, 0.0035, 2, FastNoiseLite.FRACTAL_FBM)
	_dune_noise.seed = terrain_seed + 515


func _configure(
	noise: FastNoiseLite,
	frequency: float,
	octaves: int,
	fractal: int
) -> void:
	noise.seed = terrain_seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	noise.fractal_type = fractal
	noise.fractal_octaves = octaves


func _init_grid() -> void:
	cols = maxi(4, int(round(width / cell_size)))
	rows = maxi(4, int(round(depth / cell_size)))
	cell_x = width / float(cols)
	cell_z = depth / float(rows)

	var count := (cols + 1) * (rows + 1)
	heights = PackedFloat32Array()
	heights.resize(count)
	basin = PackedFloat32Array()
	basin.resize(count)
	road_mask = PackedByteArray()
	road_mask.resize(count)
	camp_mask = PackedByteArray()
	camp_mask.resize(count)


func _prepare_mountains() -> void:
	mountains.clear()
	for entry: Dictionary in layout.mountains:
		var rotation := deg_to_rad(float(entry["rotation"]))
		var rx: float = entry["rx"]
		var rz: float = entry["rz"]
		mountains.append({
			"x": float(entry["x"]),
			"z": float(entry["z"]),
			"rx": rx,
			"rz": rz,
			"height": float(entry["height"]),
			"plateau": float(entry["plateau"]),
			"roughness": float(entry["roughness"]),
			"sharpness": float(entry["sharpness"]),
			"warp": 0.3,
			"cos": cos(rotation),
			"sin": sin(rotation),
			"reach": maxf(rx, rz) * 1.45,
		})


## Rasterises the traced basin outline, then runs a two-pass chamfer distance
## transform so every grid point knows its signed distance to the foot of the
## perimeter range.
##
## The outline is where the coast used to be. Inside it lies the playable basin;
## the distance is then pushed outwards by `rim_inset`, which is where the rock
## begins. A missing outline leaves the whole world inside the range rather than
## leaving an edge a vehicle could drive off.
func _build_basin_field() -> void:
	var points := layout.basin
	basin.fill(-1.0)
	if points.size() < 3:
		push_error("IslandHeightfield: no basin outline in the layout, so the perimeter range has nowhere to stand.")
		return

	var stride := cols + 1
	var inside := PackedByteArray()
	inside.resize(heights.size())
	var crossings: Array[float] = []

	for j in rows + 1:
		var z := -depth * 0.5 + float(j) * cell_z
		crossings.clear()
		for index in points.size():
			var a := points[index]
			var b := points[(index + 1) % points.size()]
			if (a.y <= z and b.y > z) or (b.y <= z and a.y > z):
				var t := (z - a.y) / (b.y - a.y)
				crossings.append(a.x + (b.x - a.x) * t)

		if crossings.is_empty():
			continue
		crossings.sort()
		var pair := 0
		while pair + 1 < crossings.size():
			var first := maxi(0, int(ceil((crossings[pair] + width * 0.5) / cell_x)))
			var last := mini(cols, int(floor((crossings[pair + 1] + width * 0.5) / cell_x)))
			for i in range(first, last + 1):
				inside[j * stride + i] = 1
			pair += 2

	var distance := PackedFloat32Array()
	distance.resize(inside.size())
	distance.fill(1.0e9)

	for j in rows + 1:
		for i in cols + 1:
			if i == 0 or i == cols or j == 0 or j == rows:
				continue
			var index := j * stride + i
			var value := inside[index]
			if inside[index - 1] != value or inside[index + 1] != value:
				distance[index] = 0.0
			elif inside[index - stride] != value or inside[index + stride] != value:
				distance[index] = 0.0

	var diagonal := sqrt(cell_x * cell_x + cell_z * cell_z)

	for j in rows + 1:
		for i in cols + 1:
			var index := j * stride + i
			var best := distance[index]
			if i > 0:
				best = minf(best, distance[index - 1] + cell_x)
				if j > 0:
					best = minf(best, distance[index - stride - 1] + diagonal)
				if j < rows:
					best = minf(best, distance[index + stride - 1] + diagonal)
			if j > 0:
				best = minf(best, distance[index - stride] + cell_z)
			distance[index] = best

	for j in range(rows, -1, -1):
		for i in range(cols, -1, -1):
			var index := j * stride + i
			var best := distance[index]
			if i < cols:
				best = minf(best, distance[index + 1] + cell_x)
				if j > 0:
					best = minf(best, distance[index - stride + 1] + diagonal)
				if j < rows:
					best = minf(best, distance[index + stride + 1] + diagonal)
			if j < rows:
				best = minf(best, distance[index + stride] + cell_z)
			distance[index] = best

	# Positive inside the basin, negative in the rock, with zero on the foot line
	# `rim_inset` metres outside the outline: the offset is added to the signed
	# distance, so it pushes the foot outwards and never eats playable ground.
	for index in basin.size():
		basin[index] = distance[index] if inside[index] == 1 else -distance[index]
		basin[index] += rim_inset


func _sample_natural_heights() -> void:
	# Each row depends on nothing but the noise and the basin field, so the rows
	# are sampled on all cores and joined here.
	var lines: Array[PackedFloat32Array] = []
	lines.resize(rows + 1)
	var bands := ceili(float(rows + 1) / ROW_BAND)
	var group := WorkerThreadPool.add_group_task(_sample_band.bind(lines), bands, 5, true)
	WorkerThreadPool.wait_for_group_task_completion(group)
	heights.clear()
	for line in lines:
		heights.append_array(line)


func _sample_band(band: int, lines: Array[PackedFloat32Array]) -> void:
	var field := thread_copy()
	for j in range(band * ROW_BAND, mini((band + 1) * ROW_BAND, rows + 1)):
		field._sample_row(j, lines)


## A copy for one worker thread to read from. Threads that call into the same
## height field fight over its reference count and its noise objects, which cost
## more than the work itself. The large arrays are shared, not copied.
func thread_copy() -> IslandHeightfield:
	var copy := IslandHeightfield.new()
	for property: Dictionary in get_property_list():
		if not int(property["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			continue
		var value: Variant = get(property["name"])
		if value is FastNoiseLite:
			value = (value as FastNoiseLite).duplicate()
		elif value is IslandZones:
			value = IslandZones.new(terrain_seed)
		copy.set(property["name"], value)
	copy.mountains = mountains.duplicate(true)
	return copy


func _sample_row(j: int, lines: Array[PackedFloat32Array]) -> void:
	var stride := cols + 1
	var line := PackedFloat32Array()
	line.resize(stride)
	var z := -depth * 0.5 + float(j) * cell_z
	for i in stride:
		line[i] = _natural_height(-width * 0.5 + float(i) * cell_x, z, basin[j * stride + i])

	for mass: Dictionary in mountains:
		var reach: float = mass.reach
		var row := (float(mass.z) + depth * 0.5) / cell_z
		if j < floori(row - reach / cell_z) or j >= ceili(row + reach / cell_z):
			continue
		var col := (float(mass.x) + width * 0.5) / cell_x
		for i in range(maxi(0, floori(col - reach / cell_x)), mini(cols + 1, ceili(col + reach / cell_x))):
			line[i] = _apply_mountain(line[i], i * cell_x - width * 0.5, z, mass)

	# Cut the meandering gorge through the southern divide.
	var channel := -420.0 + sin(z * 0.003) * 195.0 + sin(z * 0.009) * 36.0
	var gorge := smoothstep(450.0, 900.0, z) * (1.0 - smoothstep(1770.0, 2180.0, z))
	for i in stride:
		var x := i * cell_x - width * 0.5
		var bank := smoothstep(32.0, 135.0, absf(x - channel))
		line[i] = lerpf(line[i], plateau_level - 33.0, gorge * (1.0 - bank))
		# The north-west saddle climbs between the red peaks.
		var saddle := Vector2((x + 2940) / 1840.0, (z + 1980) / 1580.0)
		line[i] += (1.0 - smoothstep(0.06, 1.0, saddle.length())) * 105
		var shore := Vector2((x - 650.0) / 625.0, (z + 240.0) / 380.0).length()
		line[i] = lerpf(lake_level, line[i], smoothstep(0.7, 1.16, shore))
	lines[j] = line


## The natural ground: the basin floor and its own mountain masses, plus whatever
## the perimeter range adds at this point.
func _natural_height(x: float, z: float, foot_distance: float) -> float:
	var inland := _inland_height(x, z)
	# Dunes only on the open floor: not on the mountains, not at the range.
	var open := 1.0 - smoothstep(plateau_level + 12.0, plateau_level + 30.0, inland)
	open *= smoothstep(60.0, 260.0, foot_distance)
	return inland + _dune_height(x, z) * open + _rim_rise(x, z, foot_distance)


## Height of the dunes at a point, in metres. Crests run across the wind; each
## wave rises gently on the windward side and drops faster on the lee side, and
## the crest lines wander and change height with noise.
func _dune_height(x: float, z: float) -> float:
	var w := zones.weights(x, z)
	var patch := smoothstep(0.05, 0.35, _dune_noise.get_noise_2d(x * 0.25, z * 0.25))
	var mask := clampf(w.w + w.x * patch, 0.0, 1.0)
	if mask <= 0.001:
		return 0.0

	var wind := dune_wind.normalized()
	var along := (x * wind.x + z * wind.y) / dune_wavelength
	along += _dune_noise.get_noise_2d(x, z) * 0.9
	var phase := fposmod(along, 1.0)
	var profile := 0.0
	if phase < 0.72:
		profile = smoothstep(0.0, 0.72, phase)
	else:
		profile = 1.0 - smoothstep(0.72, 1.0, phase)
	var size := 0.55 + 0.45 * (0.5 + 0.5 * _dune_noise.get_noise_2d(z * 0.7 + 300.0, x * 0.7))

	return profile * dune_height * size * mask


## Height the perimeter range adds to the ground at a point, in metres.
##
## Inside the basin it is nothing until the apron, where the floor tips gently up
## into the foot of the range. Past the foot line the face climbs on a concave
## curve and keeps climbing to the crest, and past the crest the far side falls
## away again so the skyline is a ridge rather than the top of a hill. The face is
## steeper than 45 degrees everywhere, which is what keeps cars and walkers in.
func _rim_rise(x: float, z: float, foot_distance: float) -> float:
	var rise := 0.0

	if foot_distance < rim_apron:
		var apron := 1.0 - clampf(foot_distance / maxf(rim_apron, 1.0), 0.0, 1.0)
		rise += rim_apron_rise * apron * apron

	if foot_distance >= 0.0:
		return rise

	var crest := _rim_crest(x, z)
	var run := maxf(crest * rim_cliff_ratio, 1.0)
	var beyond := -foot_distance
	var climb := clampf(beyond / run, 0.0, 1.0)
	# A flared foot under a straight face: the first few metres read as scree at
	# the base of a cliff instead of a hillside a car could carry speed up.
	rise += crest * (0.25 * pow(climb, 0.35) + 0.75 * climb)

	# Broken rock on the face, small enough that it cannot carve a ledge wide
	# enough to walk a route up.
	rise += _crag_noise.get_noise_2d(x, z) * rim_crag * 4.0 * climb * (1.0 - climb)

	if beyond > run:
		var back := clampf((beyond - run) / maxf(rim_back_drop_run, 1.0), 0.0, 1.0)
		rise -= crest * rim_back_drop * back * back

	return rise


## Crest height of the range above the basin floor at a point, in metres.
##
## Two scales of ridged noise: broad stretches that are dramatically taller than
## their neighbours, and tighter peaks and saddles along the top. The crest never
## falls to `rim_crest_min`, so there is no low point in the ring to cross.
func _rim_crest(x: float, z: float) -> float:
	var broad := _perimeter_noise.get_noise_2d(x * 2.6, z * 2.6)
	var detail := _perimeter_noise.get_noise_2d(x, z)
	var mix := clampf(0.5 + 0.32 * broad + 0.18 * detail, 0.0, 1.0)

	return lerpf(rim_crest_min, rim_crest_max, mix)


func _inland_height(x: float, z: float) -> float:
	var height := plateau_level
	height += _plains_noise.get_noise_2d(x, z) * plains_amplitude
	height += absf(_ridge_noise.get_noise_2d(x, z)) * ridge_amplitude
	height -= valley_depth * maxf(0.0, -_valley_noise.get_noise_2d(x, z))
	height -= wash_depth * _wash_mask(x, z)

	# Mountain footprints are rasterised separately to avoid testing every
	# formation at every sample.
	var wash := absf(x + 420.0 - sin(z * 0.003) * 195.0 - sin(z * 0.009) * 36.0)
	var canyon := smoothstep(450.0, 1300.0, z) * (1.0 - smoothstep(1820.0, 2340.0, z))
	height -= (1.0 - smoothstep(22.0, 130.0, wash)) * (6.0 + canyon * 38.0)

	height += _detail_noise.get_noise_2d(x, z) * detail_amplitude

	return height


## Raises the ground into one elliptical mountain mass. The flat top, the warp,
## the ridged peak noise and the eroded rim noise all come from the mountain's
## own parameters, so every formation keeps its own silhouette.
func _apply_mountain(height: float, x: float, z: float, mountain: Dictionary) -> float:
	var dx := x - float(mountain["x"])
	var dz := z - float(mountain["z"])
	var reach: float = mountain["reach"]
	if absf(dx) > reach or absf(dz) > reach:
		return height

	var cos_r: float = mountain["cos"]
	var sin_r: float = mountain["sin"]
	var local_x := dx * cos_r + dz * sin_r
	var local_z := -dx * sin_r + dz * cos_r
	var rx: float = mountain["rx"]
	var rz: float = mountain["rz"]
	var distance := sqrt((local_x / rx) * (local_x / rx) + (local_z / rz) * (local_z / rz))
	distance *= 1.0 + _warp_noise.get_noise_2d(x, z) * float(mountain["warp"])
	if distance >= 1.0:
		return height

	var plateau: float = mountain["plateau"]
	var weight := 1.0 - smoothstep(plateau, 1.0, distance)
	weight = pow(weight, float(mountain["sharpness"]))

	var ridge := 0.5 + 0.5 * _mountain_noise.get_noise_2d(x, z)
	var peak: float = float(mountain["height"]) * (0.68 + 0.32 * ridge)
	var top := plateau_level + peak
	var face := weight * (1.0 - weight) * 4.0
	top += _rim_noise.get_noise_2d(x, z) * float(mountain["roughness"]) * face

	if top <= height:
		return height

	return lerpf(height, top, weight)


func _wash_mask(x: float, z: float) -> float:
	return smoothstep(0.55, 0.95, _wash_noise.get_noise_2d(x, z))


## Lays steep ground onto planar triangles `facet_stride` cells wide, split on
## the same diagonal as the chunk meshes. Flat ground, camps and sites keep
## their heights; roads are carved afterwards, so they stay smooth.
func _facet_mountains() -> void:
	var k: int = maxi(1, facet_stride)
	if k == 1:
		return
	var stride := cols + 1
	var source := heights.duplicate()
	var span := float(k) * cell_x
	for cj in range(0, rows, k):
		var j1: int = mini(cj + k, rows)
		for ci in range(0, cols, k):
			var i1: int = mini(ci + k, cols)
			var ha := source[cj * stride + ci]
			var hb := source[cj * stride + i1]
			var hc := source[j1 * stride + ci]
			var hd := source[j1 * stride + i1]
			var rise := maxf(maxf(absf(hb - ha), absf(hc - ha)), maxf(absf(hd - hb), absf(hd - hc)))
			var weight := smoothstep(facet_slope_min, facet_slope_full, rise / span)
			if weight <= 0.0:
				continue
			for j in range(cj, j1 + 1):
				var v := float(j - cj) / float(j1 - cj)
				for i in range(ci, i1 + 1):
					var index := j * stride + i
					if camp_mask[index] != 0:
						continue
					var u := float(i - ci) / float(i1 - ci)
					var planar := ha + (hb - ha) * u + (hc - ha) * v if u + v <= 1.0 \
						else hd + (hc - hd) * (1.0 - u) + (hb - hd) * (1.0 - v)
					heights[index] = lerpf(source[index], planar, weight)


func _flatten_camps() -> void:
	camps.clear()
	for entry: Dictionary in layout.camps:
		var x := float(entry["x"])
		var z := float(entry["z"])
		var radius := float(entry["radius"])
		var target := _mean_height(x, z, radius * 0.75)

		camps.append({
			"name": String(entry["name"]),
			"x": x,
			"z": z,
			"radius": radius,
			"height": target,
			"access": String(entry["access"]),
			"advantage": String(entry["advantage"]),
		})

		_apply_pad(x, z, radius, radius + camp_blend, target)
		_mark(camp_mask, x, z, radius + camp_blend * 0.6)


## Levels each building site like a camp pad and keeps scatter and props off
## it. Roads are carved afterwards, so a site never changes a road.
func _flatten_sites() -> void:
	sites.clear()
	for entry: Dictionary in layout.sites:
		var x := float(entry["x"])
		var z := float(entry["z"])
		var radius := float(entry["radius"])
		# A pad cut into the foot of a slope names its height; others take the mean.
		var target: float = entry["pad_height"] if not is_nan(entry["pad_height"]) else _mean_height(x, z, radius * 0.75)
		var site := entry.duplicate()
		site["height"] = target
		sites.append(site)
		# A cliff edge keeps its drop: the road's own bed is the only level ground.
		if entry["kind"] != "cliff_end":
			_apply_pad(x, z, radius, radius + float(entry["blend"]), target)
		# Half a cell more, so the mask (read at the nearest grid point) covers
		# the whole pad.
		_mark(camp_mask, x, z, radius + cell_x * 0.5)


# Carry the hillside over the buried ends of the rock meshes, keeping
# the road and gallery floor flat all the way through each opening.
func _blend_portals() -> void:
	for site: Dictionary in sites:
		if site.kind not in ["tunnel", "mine", "bunker", "sealed_tunnel"]:
			continue
		var through: bool = site.kind == "tunnel"
		var yaw := deg_to_rad(float(site.rotation))
		var reach := 470 if through else 148
		var center := Vector2(site.x, site.z)
		var grid := (center + Vector2(width, depth) * 0.5) / Vector2(cell_x, cell_z)
		var radius := ceili(reach / cell_size)
		for j in range(maxi(0, int(grid.y) - radius), mini(rows, int(grid.y) + radius)):
			for i in range(maxi(0, int(grid.x) - radius), mini(cols, int(grid.x) + radius)):
				# Site space: +Z faces out of the opening.
				var offset := Vector2((i - grid.x) * cell_x, (j - grid.y) * cell_z)
				var local := offset.rotated(yaw)
				var x := local.x
				var z := local.y
				var index := j * (cols + 1) + i
				var noise := _warp_noise.get_noise_2d(offset.x + center.x, offset.y + center.y)
				var rise: float
				if through:
					var taper := 1.0 - smoothstep(230, reach, absf(x))
					var ridge := absf(z + 0.13 * x) / (100.0 + absf(x) * 0.35)
					rise = smoothstep(36, 195, absf(x)) * (1.0 - smoothstep(0.18, 1.0, ridge + noise * 0.2))
					rise *= taper * (165 + noise * 65)
				else:
					var taper := 1.0 - smoothstep(64, reach, Vector2(x, z).length())
					rise = smoothstep(32, 71, absf(x)) * (1.0 - smoothstep(-30, 12, z))
					rise = maxf(rise, smoothstep(75, 110, -z))
					rise *= taper * (58 + noise * 25)
				if rise > 0.0:
					heights[index] = maxf(heights[index], float(site.height) + rise)


# A road's embankment reaches over the rim of the pads beside it, and its graded
# bed rarely has the pad's own height. Level the pads again, at the height of the
# road that serves them, everywhere but on the road's own bed.
func _restore_pads() -> void:
	var half := Vector2(width, depth) * 0.5
	for pad: Dictionary in camps + sites:
		if pad.get("kind", "") in ["tunnel", "sealed_tunnel", "cliff_end", "mine", "bunker"]:
			continue
		var center := Vector2(pad["x"], pad["z"])
		var road_height := _road_height_near(center, float(pad["radius"]) + 5.0)
		if not is_nan(road_height):
			pad["height"] = road_height
		var inner := float(pad["radius"]) + cell_size
		var outer := inner + 25.0
		var low := Vector2i(((center + half - Vector2(outer, outer)) / Vector2(cell_x, cell_z)).floor())
		var high := Vector2i(((center + half + Vector2(outer, outer)) / Vector2(cell_x, cell_z)).ceil())
		for j in range(maxi(0, low.y), mini(rows, high.y) + 1):
			for i in range(maxi(0, low.x), mini(cols, high.x) + 1):
				var index := j * (cols + 1) + i
				var distance := (Vector2(i * cell_x, j * cell_z) - half).distance_to(center)
				var weight := 1.0 - smoothstep(inner, outer, distance)
				weight *= smoothstep(0.0, cell_size, _bed_gap[index])
				heights[index] = lerpf(heights[index], float(pad["height"]), weight)


# A road that ends at a cliff: past its last metre the ground drops to a ravine
# floor, `CLIFF_DROP` below the road. Back from the edge nothing moves.
func _cut_cliffs() -> void:
	var half := Vector2(width, depth) * 0.5
	for site: Dictionary in sites:
		if site["kind"] != "cliff_end":
			continue
		var at := Vector2(site["x"], site["z"])
		var road_height := _road_height_near(at, 10.0)
		if not is_nan(road_height):
			site["height"] = road_height
		var yaw := deg_to_rad(float(site["rotation"]))
		var out := -Vector2(sin(yaw), cos(yaw))
		for j in range(maxi(0, floori((at.y + half.y - 220.0) / cell_z)), mini(rows, ceili((at.y + half.y + 220.0) / cell_z)) + 1):
			for i in range(maxi(0, floori((at.x + half.x - 220.0) / cell_x)), mini(cols, ceili((at.x + half.x + 220.0) / cell_x)) + 1):
				var offset := Vector2(i * cell_x, j * cell_z) - half - at
				var along := offset.dot(out)
				var weight := smoothstep(5.0, 16.0, along) * (1.0 - smoothstep(110.0, 210.0, along))
				weight *= 1.0 - smoothstep(55.0, 140.0, absf(offset.dot(out.orthogonal())))
				var index := j * (cols + 1) + i
				heights[index] = lerpf(heights[index], minf(heights[index], float(site["height"]) - CLIFF_DROP), weight)


# Bed height of the nearest road whose level bed comes within `reach` metres of a
# point, or NAN.
func _road_height_near(at: Vector2, reach: float) -> float:
	var best := reach
	var height := NAN
	for entry: Vector2i in _segment_grid.get(Vector2i((at / SEGMENT_CELL).floor()), []):
		var road: Dictionary = roads[entry.x]
		var points: PackedVector3Array = road["points"]
		var hit := _segment_hit(at.x, at.y, points[entry.y], points[entry.y + 1])
		if hit.x - float(road["flat"]) < best:
			best = hit.x - float(road["flat"])
			height = lerpf(points[entry.y].y, points[entry.y + 1].y, hit.y)
	return height


func find_site(site_name: String) -> Dictionary:
	for site: Dictionary in sites:
		if String(site["name"]) == site_name:
			return site
	return {}


func _mean_height(x: float, z: float, radius: float) -> float:
	var total := get_height(x, z)
	var samples := 1
	for ring in 2:
		var ring_radius := radius * (0.45 + 0.55 * float(ring))
		for step in 12:
			var angle := TAU * float(step) / 12.0
			total += get_height(x + cos(angle) * ring_radius, z + sin(angle) * ring_radius)
			samples += 1

	return total / float(samples)


func _apply_pad(x: float, z: float, inner: float, outer: float, target: float) -> void:
	var stride := cols + 1
	var i0 := maxi(0, int(floor((x - outer + width * 0.5) / cell_x)))
	var i1 := mini(cols, int(ceil((x + outer + width * 0.5) / cell_x)))
	var j0 := maxi(0, int(floor((z - outer + depth * 0.5) / cell_z)))
	var j1 := mini(rows, int(ceil((z + outer + depth * 0.5) / cell_z)))

	for j in range(j0, j1 + 1):
		var cz := -depth * 0.5 + float(j) * cell_z
		for i in range(i0, i1 + 1):
			var cx := -width * 0.5 + float(i) * cell_x
			var distance := Vector2(cx - x, cz - z).length()
			if distance >= outer:
				continue
			var weight := 1.0 - smoothstep(inner, outer, distance)
			var index := j * stride + i
			heights[index] = lerpf(heights[index], target, weight)


func _mark(mask: PackedByteArray, x: float, z: float, radius: float) -> void:
	var stride := cols + 1
	var i0 := maxi(0, int(floor((x - radius + width * 0.5) / cell_x)))
	var i1 := mini(cols, int(ceil((x + radius + width * 0.5) / cell_x)))
	var j0 := maxi(0, int(floor((z - radius + depth * 0.5) / cell_z)))
	var j1 := mini(rows, int(ceil((z + radius + depth * 0.5) / cell_z)))

	for j in range(j0, j1 + 1):
		var cz := -depth * 0.5 + float(j) * cell_z
		for i in range(i0, i1 + 1):
			var cx := -width * 0.5 + float(i) * cell_x
			if Vector2(cx - x, cz - z).length() <= radius:
				mask[j * stride + i] = 1


## Grades and carves every road one at a time, best surface first.
##
## The order is the point. The highway is graded and cut first, then the gravel
## roads, then the dirt and the trails, each against the ground the better road
## has already cut, and each pinned to the height of any better road it meets, so
## a lesser road climbs to the highway instead of driving a step through it.
##
## The cut itself is composed, not stacked: every grid point remembers the
## strongest pull any road has on it and the height that road wants, and its
## final height is the untouched ground blended toward that one target. A later
## road can therefore never dig into a better road's bed where they cross, which
## used to leave the highway ribbon under the terrain at junctions.
func _build_and_carve_roads() -> void:
	roads.clear()
	var entries: Array[Dictionary] = layout.roads.duplicate()
	entries.sort_custom(_road_comes_first)
	# The highway leads the other paved roads: its bed decides at every junction.
	if not layout.highway.is_empty():
		entries.push_front(layout.highway)

	_uncut_heights = heights.duplicate()
	_carve_weight = PackedFloat32Array()
	_carve_weight.resize(heights.size())
	_carve_weight.fill(0.0)
	_bed_gap.resize(heights.size())
	_bed_gap.fill(INF)
	_segment_grid.clear()

	for entry: Dictionary in entries:
		var control := _spline(_control_points(entry))
		if control.size() < 2:
			continue

		var width_value := float(entry["width"])
		var max_grade := float(entry["max_grade"])
		var points := _grade(control, max_grade)
		var flat := _flat_radius(width_value)
		_pin_to_earlier_roads(points, width_value * 0.5)
		if not roads.is_empty():
			points = _limit_grade(points, max_grade)
		var surface_name := String(entry["surface"])

		var road := {
			"name": String(entry["name"]),
			"surface": _surface_index(surface_name),
			"width": width_value,
			"points": points,
			"bench": width_value * 0.5 + 1.5,
			"flat": flat,
			"blend": float(entry["blend"]),
			"paved": surface_name == "paved",
			"highway": entry == layout.highway,
		}
		roads.append(road)
		_carve_road(road)
		_index_road_segments(roads.size() - 1)


## Half-width of the flattened road bed, in metres. The terrain is drawn and
## collides as flat triangles on a `cell_size` grid, so the triangles under a
## road edge have corners up to one cell diagonal away from it. A bed only as wide
## as the road leaves those corners at the height of the hillside, which tilts the
## driving surface and lifts it metres off the road line on a steep slope; the bed
## therefore reaches one cell diagonal past the road edge.
func _flat_radius(road_width: float) -> float:
	return road_width * 0.5 + cell_size * 1.42


func _road_comes_first(a: Dictionary, b: Dictionary) -> bool:
	var first := _surface_index(String(a["surface"]))
	var second := _surface_index(String(b["surface"]))
	return first < second or (first == second and String(a["name"]) < String(b["name"]))


func _control_points(entry: Dictionary) -> PackedVector3Array:
	var points := PackedVector3Array()
	var source: PackedVector2Array = entry["points"]
	for point in source:
		points.append(Vector3(point.x, 0.0, point.y))

	return points


func _spline(control: PackedVector3Array) -> PackedVector3Array:
	var points := PackedVector3Array()
	if control.size() < 2:
		return points

	for index in range(control.size() - 1):
		var p0: Vector3 = control[maxi(index - 1, 0)]
		var p1: Vector3 = control[index]
		var p2: Vector3 = control[index + 1]
		var p3: Vector3 = control[mini(index + 2, control.size() - 1)]
		if control[0] == control[-1]:
			if index == 0:
				p0 = control[-2]
			if index == control.size() - 2:
				p3 = control[1]
		var spans := maxi(1, int(ceil(p1.distance_to(p2) / road_step)))
		for span in spans:
			points.append(_catmull_rom(p0, p1, p2, p3, float(span) / float(spans)))

	points.append(control[control.size() - 1])

	return points


func _catmull_rom(
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	p3: Vector3,
	t: float
) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t

	return 0.5 * (
		2.0 * p1
		+ (-p0 + p2) * t
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)


## Samples the ground under a road, smooths the bumps out and limits the climb
## so no stretch is steeper than the surface's maximum grade.
##
## The grade limit runs forwards and backwards, so a climb is spread over both
## ends of a slope instead of piling up into a kink at the top, and a short
## second smoothing pass rounds off what is left of the corners.
func _grade(points: PackedVector3Array, max_grade: float) -> PackedVector3Array:
	var graded := points

	for index in graded.size():
		var point := graded[index]
		point.y = get_height(point.x, point.z)
		graded[index] = point

	var window := maxi(1, int(round(road_smooth_metres / maxf(road_step, 1.0))))
	graded = _smooth_heights(graded, window)
	graded = _limit_grade(graded, max_grade)
	# Grade both approaches from the fixed portal elevation. The two
	# smoothing samples and the terrain stencil must fit outside the bore.
	for site: Dictionary in sites:
		if site.kind != "tunnel":
			continue
		var center := Vector2(site.x, site.z)
		var flat := 90.0 + 2.0 * (road_step + cell_size)
		for index in graded.size():
			var point := graded[index]
			var run := maxf(0.0, Vector2(point.x, point.z).distance_to(center) - flat)
			var rise := max_grade * run
			point.y = clampf(point.y, site.height - rise, site.height + rise)
			graded[index] = point
	graded = _smooth_heights(graded, 2)
	graded = _limit_grade(graded, max_grade)

	return graded


func _smooth_heights(points: PackedVector3Array, window: int) -> PackedVector3Array:
	var smoothed := points.duplicate()
	for index in points.size():
		var total := 0.0
		var samples := 0
		for other in range(maxi(0, index - window), mini(points.size(), index + window + 1)):
			total += points[other].y
			samples += 1
		var point := smoothed[index]
		point.y = total / float(maxi(samples, 1))
		smoothed[index] = point

	return smoothed


## Clamps the climb between neighbouring points to `max_grade`, in both
## directions, using the real horizontal distance between them.
func _limit_grade(points: PackedVector3Array, max_grade: float) -> PackedVector3Array:
	var limited := points
	for pass_index in 2:
		var forward := pass_index == 0
		var count := limited.size()
		for step in range(1, count):
			var index := step if forward else count - 1 - step
			var previous_index := index - 1 if forward else index + 1
			var point := limited[index]
			var previous := limited[previous_index]
			var run := Vector2(point.x - previous.x, point.z - previous.z).length()
			var max_step := max_grade * maxf(run, 0.01)
			point.y = clampf(point.y, previous.y - max_step, previous.y + max_step)
			limited[index] = point

	return limited


## Pulls a road's heights toward any better road it meets, over a ramp of about
## 60 m, so both carve the same height where they cross.
func _pin_to_earlier_roads(points: PackedVector3Array, half_width: float) -> void:
	if roads.is_empty():
		return

	for index in points.size():
		var point := points[index]
		var key := Vector2i(int(floor(point.x / SEGMENT_CELL)), int(floor(point.z / SEGMENT_CELL)))
		if not _segment_grid.has(key):
			continue

		var best_influence := 0.0
		var best_height := point.y
		for entry: Vector2i in _segment_grid[key]:
			var other: Dictionary = roads[entry.x]
			var other_points: PackedVector3Array = other["points"]
			var a := other_points[entry.y]
			var b := other_points[entry.y + 1]
			var hit := _segment_hit(point.x, point.z, a, b)
			var reach: float = float(other["flat"]) + half_width
			var influence := 1.0 - smoothstep(reach, reach + PIN_RAMP, hit.x)
			if influence > best_influence:
				best_influence = influence
				best_height = lerpf(a.y, b.y, hit.y)

		if best_influence > 0.0:
			point.y = lerpf(point.y, best_height, best_influence)
			points[index] = point


func _index_road_segments(road_index: int) -> void:
	var road := roads[road_index]
	var points: PackedVector3Array = road["points"]
	var reach: float = float(road["flat"]) + PIN_RAMP + 20.0
	for index in range(points.size() - 1):
		var a := points[index]
		var b := points[index + 1]
		var i0 := int(floor((minf(a.x, b.x) - reach) / SEGMENT_CELL))
		var i1 := int(floor((maxf(a.x, b.x) + reach) / SEGMENT_CELL))
		var j0 := int(floor((minf(a.z, b.z) - reach) / SEGMENT_CELL))
		var j1 := int(floor((maxf(a.z, b.z) + reach) / SEGMENT_CELL))
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				var key := Vector2i(i, j)
				if not _segment_grid.has(key):
					_segment_grid[key] = []
				(_segment_grid[key] as Array).append(Vector2i(road_index, index))


## Cuts a flat bed for a road into the grid, then blends an embankment back into
## the untouched ground so the road never ends in a cut face.
##
## The embankment is about 6 m where the road sits close to the ground and widens
## with the height it has to make up (up to the road's `blend`), so a deep cut
## gets a slope rather than a cliff. A grid point keeps the strongest pull of any
## road; see `_build_and_carve_roads()`.
func _carve_road(road: Dictionary) -> void:
	var points: PackedVector3Array = road["points"]
	var flat: float = road["flat"]
	var blend: float = road["blend"]
	var mask_radius := maxf(float(road["bench"]), float(road["width"]) * 0.5 + cell_size * 0.5)
	# Keep the entire supporting grid untouched. Outside it, spread highway
	# cuts across several cells so a small height difference cannot make a lip.
	var wide: bool = road["highway"]
	var reach := flat + (maxf(blend, 105.0) if wide else blend)
	var stride := cols + 1

	var nearest := PackedFloat32Array()
	nearest.resize(heights.size())
	nearest.fill(INF)
	# What earlier, better roads already pull: a lesser road never overrides it.
	var taken := _carve_weight.duplicate()
	for index in range(points.size() - 1):
		var a := points[index]
		var b := points[index + 1]
		var nearby: Array[Dictionary] = []
		for site in sites:
			if Vector2(a.x - site.x, a.z - site.z).length() < reach + site.radius + 65.0:
				nearby.append(site)
		var min_x := minf(a.x, b.x) - reach
		var max_x := maxf(a.x, b.x) + reach
		var min_z := minf(a.z, b.z) - reach
		var max_z := maxf(a.z, b.z) + reach

		var i0 := maxi(0, int(floor((min_x + width * 0.5) / cell_x)))
		var i1 := mini(cols, int(ceil((max_x + width * 0.5) / cell_x)))
		var j0 := maxi(0, int(floor((min_z + depth * 0.5) / cell_z)))
		var j1 := mini(rows, int(ceil((max_z + depth * 0.5) / cell_z)))

		for j in range(j0, j1 + 1):
			var z := -depth * 0.5 + float(j) * cell_z
			for i in range(i0, i1 + 1):
				var x := -width * 0.5 + float(i) * cell_x
				var hit := _segment_hit(x, z, a, b)
				var distance: float = hit.x
				if distance > reach:
					continue

				var cell := j * stride + i
				if distance >= nearest[cell]:
					continue
				nearest[cell] = distance
				_bed_gap[cell] = minf(_bed_gap[cell], distance - flat)
				var target := lerpf(a.y, b.y, hit.y)
				var rise := absf(_uncut_heights[cell] - target)
				var embankment := clampf(EMBANKMENT_MIN + rise * 1.5, EMBANKMENT_MIN, maxf(blend, EMBANKMENT_MIN))
				var weight := 1.0 - smoothstep(flat, flat + embankment, distance)
				if wide and distance > flat:
					# Keep existing building pads and tunnel portals anchored.
					var influence := 1.0
					for site in nearby:
						var gap := Vector2(x - site.x, z - site.z).length() - float(site.radius)
						if site.kind == "tunnel":
							gap = absf(z - site.z) - 100.0
						influence = minf(influence, smoothstep(cell_size, 50.0, gap))
					var taper := smoothstep(flat, reach, distance)
					weight = lerpf(weight, 1.0 - taper * taper, influence)
				if weight > taken[cell]:
					_carve_weight[cell] = weight
					heights[cell] = lerpf(_uncut_heights[cell], target, weight)
				if distance <= mask_radius:
					road_mask[cell] = 1


## Distance from `(x, z)` to the segment `a..b`, and how far along it the closest
## point lies, packed as `Vector2(distance, t)`.
func _segment_hit(x: float, z: float, a: Vector3, b: Vector3) -> Vector2:
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var length_squared := ab.length_squared()
	var t := 0.0

	if length_squared > 0.0001:
		t = clampf(Vector2(x - a.x, z - a.z).dot(ab) / length_squared, 0.0, 1.0)

	var closest := Vector2(a.x, a.z) + ab * t

	return Vector2(Vector2(x, z).distance_to(closest), t)


func _surface_index(name: String) -> int:
	match name:
		"paved":
			return Surface.PAVED
		"gravel":
			return Surface.GRAVEL
		"dirt":
			return Surface.DIRT
		_:
			return Surface.OFFROAD


## Fills every closed hollow of the basin floor below `lake_level` that is big
## enough and keeps its roads and camps dry: the hollow becomes a flat pan at
## `lake_level`. Mesh and collision both come from these heights.
func _fill_dry_lakes() -> void:
	var count := heights.size()
	playa = PackedFloat32Array()
	playa.resize(count)
	playa.fill(0.0)
	dry_lakes.clear()

	var stride := cols + 1
	var visited := PackedByteArray()
	visited.resize(count)
	visited.fill(0)
	for start in count:
		if visited[start] != 0 or not _is_lake_low(start):
			continue
		var group := PackedInt32Array()
		var stack := PackedInt32Array([start])
		visited[start] = 1
		while not stack.is_empty():
			var at := stack[stack.size() - 1]
			stack.resize(stack.size() - 1)
			group.append(at)
			var i := at % stride
			var j := at / stride
			for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var ni := i + step.x
				var nj := j + step.y
				if ni < 0 or nj < 0 or ni > cols or nj > rows:
					continue
				var next := nj * stride + ni
				if visited[next] == 0 and _is_lake_low(next):
					visited[next] = 1
					stack.append(next)
		if _lake_acceptable(group):
			_fill_lake(group)


func _is_lake_low(index: int) -> bool:
	return heights[index] < lake_level and basin[index] > 0.0 and road_mask[index] == 0


func _lake_acceptable(group: PackedInt32Array) -> bool:
	if group.size() < lake_min_points:
		return false
	var stride := cols + 1
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for cell in group:
		var x := -width * 0.5 + float(cell % stride) * cell_x
		var z := -depth * 0.5 + float(cell / stride) * cell_z
		low = Vector2(minf(low.x, x), minf(low.y, z))
		high = Vector2(maxf(high.x, x), maxf(high.y, z))

	var reach := 30.0
	for road: Dictionary in roads:
		for point: Vector3 in road["points"]:
			if point.x < low.x - reach or point.x > high.x + reach or point.z < low.y - reach or point.z > high.y + reach:
				continue
			if point.y < lake_level + lake_freeboard:
				return false
	# Never flood an already graded building pad or the gorge floor.
	for site: Dictionary in sites:
		var center := Vector2(site.x, site.z)
		if center.distance_to(center.clamp(low, high)) < float(site.radius) + reach:
			return false
	if low.y < 1850 and high.y > 770 and low.x < -160 and high.x > -690:
		return false
	for camp: Dictionary in camps:
		var radius: float = camp["radius"]
		var cx: float = camp["x"]
		var cz: float = camp["z"]
		if cx < low.x - radius - reach or cx > high.x + radius + reach or cz < low.y - radius - reach or cz > high.y + radius + reach:
			continue
		if float(camp["height"]) < lake_level + lake_freeboard:
			return false
	return true


func _fill_lake(group: PackedInt32Array) -> void:
	var stride := cols + 1
	var centre := Vector2.ZERO
	for cell in group:
		heights[cell] = lake_level
		playa[cell] = 1.0
		centre += Vector2(-width * 0.5 + float(cell % stride) * cell_x, -depth * 0.5 + float(cell / stride) * cell_z)
	# The shore: the ring of points just above the pan takes a lighter salt crust.
	for cell in group:
		var i := cell % stride
		var j := cell / stride
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var ni := i + step.x
			var nj := j + step.y
			if ni < 0 or nj < 0 or ni > cols or nj > rows:
				continue
			var next := nj * stride + ni
			if playa[next] < 1.0 and heights[next] < lake_level + 1.5:
				playa[next] = maxf(playa[next], 0.45)
	centre /= float(group.size())
	dry_lakes.append({"x": centre.x, "z": centre.y, "points": group.size()})
