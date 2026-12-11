class_name DesertTerrain
extends Node3D
## Builds the desert around the highway: mesas, valleys, dry riverbeds and the
## gravel and dirt tracks that cross them.
##
## The terrain is one height field on a regular grid, sampled from pure
## functions of `(x, z)` and a fixed seed, so the same seed always builds the
## same desert. The flat highway corridor is preserved: inside `corridor_width`
## the grid is exactly `ground_level`, and it blends into the desert over
## `corridor_blend` metres outside it. The scene's ground box still carries the
## car across the corridor, and the boundary walls close the taller desert.
##
## The grid is meshed in square chunks, each with its own triangle collider.
## Track ribbons are drawn on top of the grid after the tracks are carved into
## it. `get_height()`, `get_normal()`, `is_on_road()` and
## `get_scrub_density()` are the read side other world scripts build on.

enum TrackSurface { GRAVEL, DIRT }

@export_group("World")
## Total width along X, in metres. The scene's side walls must match.
@export var world_width: float = 1000.0
## Total length along Z, in metres. Matches the highway.
@export var world_length: float = 4000.0
## Height of the flat ground the highway sits on. The scene's ground collision
## top is at 2.0.
@export var ground_level: float = 2.0
## Grid spacing, in metres. Lower is smoother and slower to build.
@export var cell_size: float = 5.0
## Side length of one mesh and collision chunk, in metres.
@export var chunk_size: float = 250.0
@export var terrain_seed: int = 1337

@export_group("Highway Corridor")
## Flat width kept at `ground_level` for the highway. Matches the width of the
## scene's ground box, so the car never meets a step at the road edge.
@export var corridor_width: float = 250.0
## Distance outside the corridor over which the desert rises to its height.
@export var corridor_blend: float = 90.0

@export_group("Plains")
@export var plains_amplitude: float = 13.0
@export var plains_frequency: float = 0.0016
@export var ridge_amplitude: float = 5.0
@export var ridge_frequency: float = 0.006
@export var detail_amplitude: float = 1.4
@export var detail_frequency: float = 0.02

@export_group("Mesas")
## How many mesas are attempted. Mesas that cannot fit clear of the corridor
## are skipped.
@export var mesa_count: int = 34
@export var mesa_radius_min: float = 70.0
@export var mesa_radius_max: float = 210.0
## Height of a mesa top above the corridor ground, in metres.
@export var mesa_height_min: float = 22.0
@export var mesa_height_max: float = 68.0
## Fraction of the radius that is flat on top, before the cliff starts.
@export_range(0.2, 0.9) var mesa_plateau: float = 0.58
## How ragged the cliff edge is, as a fraction of the radius.
@export var mesa_edge_warp: float = 0.22
## Depth of the eroded gullies cut into the cliff face, in metres.
@export var mesa_rim_roughness: float = 2.4

@export_group("Valleys")
@export var valley_depth: float = 10.0
@export var valley_frequency: float = 0.0009

@export_group("Riverbeds")
@export var riverbed_count: int = 2
@export var riverbed_width: float = 80.0
@export var riverbed_depth: float = 7.0

@export_group("Tracks")
## Gravel and dirt tracks per side of the highway. The first track of each side
## is gravel, the rest are dirt.
@export var tracks_per_side: int = 2
@export var gravel_width: float = 7.5
@export var dirt_width: float = 5.5
## Spacing of the track stations along the centreline, in metres.
@export var track_step: float = 6.0
## Distance over which the terrain blends from a track bench back to the desert.
@export var track_blend: float = 9.0
## Steepest gradient a track may follow, as a fraction.
@export var max_track_grade: float = 0.14
## How far the track surface sits above the carved terrain, in metres.
@export var road_lift: float = 0.04

@export_group("Materials")
@export var sand_color: Color = Color(0.78, 0.68, 0.52)
@export var dirt_color: Color = Color(0.55, 0.42, 0.31)
@export var gravel_color: Color = Color(0.6, 0.56, 0.49)
@export var rock_color: Color = Color(0.42, 0.36, 0.32)
@export var sandstone_color: Color = Color(0.66, 0.44, 0.32)
@export var sediment_color: Color = Color(0.83, 0.77, 0.63)
@export var mesa_top_color: Color = Color(0.7, 0.5, 0.36)
@export var gravel_road_color: Color = Color(0.52, 0.48, 0.42)
@export var dirt_road_color: Color = Color(0.44, 0.34, 0.25)
@export var rut_color: Color = Color(0.32, 0.24, 0.17)
## Frequency of the sand / dirt / gravel patches painted into the vertices.
@export var color_frequency: float = 0.004
@export var gravel_frequency: float = 0.009
## Slope at which exposed rock starts to replace the sand, as `1 - normal.y`.
@export var rock_slope_min: float = 0.22
@export var rock_slope_max: float = 0.48

var _cols: int = 0
var _rows: int = 0
var _cell_x: float = 1.0
var _cell_z: float = 1.0
var _heights: PackedFloat32Array = PackedFloat32Array()
var _road_mask: PackedByteArray = PackedByteArray()
var _mesas: Array[Dictionary] = []
var _beds: Array[Dictionary] = []
var _tracks: Array[Dictionary] = []
var _built: bool = false

var _rng := RandomNumberGenerator.new()
var _plains_noise := FastNoiseLite.new()
var _ridge_noise := FastNoiseLite.new()
var _valley_noise := FastNoiseLite.new()
var _detail_noise := FastNoiseLite.new()
var _warp_noise := FastNoiseLite.new()
var _rim_noise := FastNoiseLite.new()
var _bed_noise := FastNoiseLite.new()
var _color_noise := FastNoiseLite.new()
var _gravel_noise := FastNoiseLite.new()
var _scrub_noise := FastNoiseLite.new()

var _terrain_material: StandardMaterial3D
var _gravel_road_material: StandardMaterial3D
var _dirt_road_material: StandardMaterial3D
var _rut_material: StandardMaterial3D


func _ready() -> void:
	build()


## Builds the whole desert once. Safe to call from other world scripts before
## they read a height.
func build() -> void:
	if _built:
		return
	_built = true

	_init_noise()
	_init_materials()
	_init_grid()
	_rng.seed = terrain_seed
	_init_mesas()
	_init_riverbeds()
	_sample_heights()
	_build_tracks()
	_carve_tracks()
	_build_chunks()
	_build_road_meshes()


## Height of the terrain at a world position, bilinearly interpolated from the
## finished grid. Includes the corridor, the mesas and the carved tracks.
func get_height(x: float, z: float) -> float:
	if _heights.is_empty():
		build()
	if _heights.is_empty():
		return ground_level

	var column := clampf((x + world_width * 0.5) / _cell_x, 0.0, float(_cols))
	var row := clampf((z + world_length * 0.5) / _cell_z, 0.0, float(_rows))
	var i := mini(int(column), _cols - 1)
	var j := mini(int(row), _rows - 1)
	var tx := column - float(i)
	var tz := row - float(j)
	var stride := _cols + 1

	var h00 := _heights[j * stride + i]
	var h10 := _heights[j * stride + i + 1]
	var h01 := _heights[(j + 1) * stride + i]
	var h11 := _heights[(j + 1) * stride + i + 1]

	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)


## Unit normal of the terrain at a world position, from the sampled heights.
func get_normal(x: float, z: float) -> Vector3:
	var step := _cell_x
	if step <= 0.0:
		return Vector3.UP

	var left := get_height(x - step, z)
	var right := get_height(x + step, z)
	var back := get_height(x, z - step)
	var front := get_height(x, z + step)

	return Vector3(left - right, 2.0 * step, back - front).normalized()


## Whether a world position is inside a track bench or its surface.
func is_on_road(x: float, z: float) -> bool:
	if _road_mask.is_empty():
		return false

	var i := clampi(int(round((x + world_width * 0.5) / _cell_x)), 0, _cols)
	var j := clampi(int(round((z + world_length * 0.5) / _cell_z)), 0, _rows)

	return _road_mask[j * (_cols + 1) + i] != 0


## How likely vegetation is at a world position, `0..1`. Dry riverbeds are the
## greenest ground, open plains are in between and bare slopes are last.
func get_scrub_density(x: float, z: float) -> float:
	if _heights.is_empty():
		build()

	var fertility := 0.5 + 0.5 * _scrub_noise.get_noise_2d(x, z)

	return clampf(fertility + 0.45 * _riverbed_mask(x, z), 0.0, 1.0)


func _init_noise() -> void:
	_configure_noise(_plains_noise, plains_frequency, 4, FastNoiseLite.FRACTAL_FBM)
	_configure_noise(_ridge_noise, ridge_frequency, 3, FastNoiseLite.FRACTAL_FBM)
	_configure_noise(_valley_noise, valley_frequency, 3, FastNoiseLite.FRACTAL_FBM)
	_configure_noise(_detail_noise, detail_frequency, 3, FastNoiseLite.FRACTAL_FBM)
	_configure_noise(_warp_noise, 0.008, 2, FastNoiseLite.FRACTAL_FBM)
	_configure_noise(_rim_noise, 0.03, 3, FastNoiseLite.FRACTAL_RIDGED)
	_configure_noise(_bed_noise, 0.01, 2, FastNoiseLite.FRACTAL_FBM)
	_configure_noise(_color_noise, color_frequency, 3, FastNoiseLite.FRACTAL_FBM)
	_configure_noise(_gravel_noise, gravel_frequency, 2, FastNoiseLite.FRACTAL_FBM)
	_configure_noise(_scrub_noise, 0.0022, 3, FastNoiseLite.FRACTAL_FBM)


func _configure_noise(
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


func _init_materials() -> void:
	_terrain_material = StandardMaterial3D.new()
	_terrain_material.albedo_color = Color.WHITE
	_terrain_material.vertex_color_use_as_albedo = true
	_terrain_material.roughness = 0.96
	_terrain_material.metallic_specular = 0.18
	_terrain_material.cull_mode = BaseMaterial3D.CULL_DISABLED

	_gravel_road_material = _make_road_material(gravel_road_color)
	_dirt_road_material = _make_road_material(dirt_road_color)
	_rut_material = _make_road_material(rut_color)


func _make_road_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.98
	material.metallic_specular = 0.1
	material.cull_mode = BaseMaterial3D.CULL_DISABLED

	return material


func _init_grid() -> void:
	_cols = maxi(2, int(round(world_width / maxf(cell_size, 0.5))))
	_rows = maxi(2, int(round(world_length / maxf(cell_size, 0.5))))
	_cell_x = world_width / float(_cols)
	_cell_z = world_length / float(_rows)

	_heights = PackedFloat32Array()
	_heights.resize((_cols + 1) * (_rows + 1))
	_road_mask = PackedByteArray()
	_road_mask.resize((_cols + 1) * (_rows + 1))


## Places mesa discs clear of the corridor. Each one is a flat top inside
## `mesa_plateau` of its radius and a steep, weathered cliff out to the radius.
func _init_mesas() -> void:
	var corridor_edge: float = corridor_width * 0.5
	var outer_limit: float = world_width * 0.5 - 20.0

	for index in mesa_count:
		var side: float = -1.0 if index % 2 == 0 else 1.0
		var radius: float = _rng.randf_range(mesa_radius_min, mesa_radius_max)
		var center_min: float = corridor_edge + 40.0 + radius * mesa_plateau
		var center_max: float = outer_limit - radius * 0.55
		if center_max <= center_min:
			continue

		_mesas.append({
			"x": side * _rng.randf_range(center_min, center_max),
			"z": _rng.randf_range(
				-world_length * 0.5 + radius,
				world_length * 0.5 - radius
			),
			"radius": radius,
			"top": ground_level + _rng.randf_range(mesa_height_min, mesa_height_max),
		})


## A dry wash on each side, meandering along Z. The bed is a smooth trough and
## its sediment shows through the vertex colours.
func _init_riverbeds() -> void:
	var corridor_edge: float = corridor_width * 0.5
	var outer_limit: float = world_width * 0.5 - 60.0

	for index in riverbed_count:
		var side: float = -1.0 if index % 2 == 0 else 1.0
		var inner: float = minf(corridor_edge + 120.0, outer_limit - 40.0)
		var outer: float = maxf(outer_limit - 60.0, inner + 1.0)
		_beds.append({
			"x": side * _rng.randf_range(inner, outer),
			"amplitude": _rng.randf_range(25.0, 60.0),
			"frequency": _rng.randf_range(0.0009, 0.0016),
			"phase": _rng.randf_range(0.0, TAU),
			"width": riverbed_width * _rng.randf_range(0.8, 1.25),
		})


func _sample_heights() -> void:
	var stride := _cols + 1

	for j in _rows + 1:
		var z := -world_length * 0.5 + float(j) * _cell_z
		for i in _cols + 1:
			var x := -world_width * 0.5 + float(i) * _cell_x
			_heights[j * stride + i] = _apply_corridor(_natural_height(x, z), x)


func _natural_height(x: float, z: float) -> float:
	var height := ground_level

	height += _plains_noise.get_noise_2d(x, z) * plains_amplitude
	height += absf(_ridge_noise.get_noise_2d(x, z)) * ridge_amplitude
	height -= valley_depth * maxf(0.0, -_valley_noise.get_noise_2d(x, z))
	height -= riverbed_depth * _riverbed_mask(x, z)

	for mesa: Dictionary in _mesas:
		height = _apply_mesa(height, x, z, mesa)

	# Fine relief last, so mesa tops and cliffs are both textured.
	height += _detail_noise.get_noise_2d(x, z) * detail_amplitude

	return height


func _apply_mesa(height: float, x: float, z: float, mesa: Dictionary) -> float:
	var dx: float = x - float(mesa["x"])
	var dz: float = z - float(mesa["z"])
	var distance := sqrt(dx * dx + dz * dz)
	var radius: float = mesa["radius"]

	if distance >= radius * 1.25:
		return height

	# The warped edge keeps the cliffs from reading as circles.
	distance += _warp_noise.get_noise_2d(x, z) * mesa_edge_warp * radius
	if distance >= radius:
		return height

	var flat: float = radius * mesa_plateau
	var weight := 1.0 - smoothstep(flat, radius, distance)
	var top: float = mesa["top"] + _detail_noise.get_noise_2d(x, z) * 0.8
	var cliff := weight * (1.0 - weight) * 4.0
	top += _rim_noise.get_noise_2d(x, z) * mesa_rim_roughness * cliff

	if top <= height:
		return height

	return lerpf(height, top, weight)


func _riverbed_mask(x: float, z: float) -> float:
	var mask := 0.0

	for bed: Dictionary in _beds:
		var center: float = bed["x"] \
			+ sin(z * float(bed["frequency"]) + float(bed["phase"])) * float(bed["amplitude"]) \
			+ _bed_noise.get_noise_2d(0.0, z) * 30.0
		var width: float = bed["width"]
		var distance := absf(x - center)
		mask = maxf(mask, 1.0 - smoothstep(width * 0.25, width * 0.6, distance))

	return mask


## Keeps the strip under the highway exactly flat, then blends the desert in
## over `corridor_blend` metres so the car never meets a wall of terrain.
func _apply_corridor(height: float, x: float) -> float:
	var outside := absf(x) - corridor_width * 0.5
	if outside <= 0.0:
		return ground_level

	return lerpf(ground_level, height, smoothstep(0.0, corridor_blend, outside))


func _build_tracks() -> void:
	for side: float in [-1.0, 1.0]:
		for variant in tracks_per_side:
			var points := _make_track(side, variant)
			if points.size() < 2:
				continue

			var surface: int = TrackSurface.GRAVEL if variant == 0 else TrackSurface.DIRT
			var width: float = gravel_width if surface == TrackSurface.GRAVEL else dirt_width
			_tracks.append({
				"points": _grade_track(points),
				"width": width,
				"surface": surface,
			})


## A wandering line of control points from the corridor edge outward, sampled
## with a Catmull-Rom spline so the bends are smooth.
func _make_track(side: float, variant: int) -> PackedVector3Array:
	var corridor_edge: float = corridor_width * 0.5
	var outer := world_width * 0.5 - 55.0
	var start_z := _rng.randf_range(-world_length * 0.36, world_length * 0.36)
	var phase := _rng.randf_range(0.0, TAU) + float(variant) * 2.1
	var swings := _rng.randf_range(1.4, 2.6)
	var wander := _rng.randf_range(90.0, 190.0)
	var start_x := side * (corridor_edge + 6.0)
	var end_x := side * (outer - _rng.randf_range(0.0, 50.0))
	var z_limit := world_length * 0.46
	var control_count := 9
	var controls: Array[Vector3] = []

	for index in control_count:
		var t := float(index) / float(control_count - 1)
		var x := lerpf(start_x, end_x, t)
		x += side * sin(t * PI) * _rng.randf_range(-15.0, 15.0)
		var z := start_z + sin(t * PI * swings + phase) * wander * sin(t * PI)
		controls.append(Vector3(x, 0.0, clampf(z, -z_limit, z_limit)))

	return _sample_spline(controls)


func _sample_spline(controls: Array[Vector3]) -> PackedVector3Array:
	var points := PackedVector3Array()
	if controls.size() < 2:
		return points

	for index in range(controls.size() - 1):
		var p0: Vector3 = controls[maxi(index - 1, 0)]
		var p1: Vector3 = controls[index]
		var p2: Vector3 = controls[index + 1]
		var p3: Vector3 = controls[mini(index + 2, controls.size() - 1)]
		var spans := maxi(1, int(ceil(p1.distance_to(p2) / track_step)))

		for span in spans:
			points.append(_catmull_rom(p0, p1, p2, p3, float(span) / float(spans)))

	points.append(controls[controls.size() - 1])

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


## Samples the terrain under the sampled centreline, smooths the bumps out and
## limits the climb so no stretch is steeper than `max_track_grade`.
func _grade_track(points: PackedVector3Array) -> PackedVector3Array:
	var graded := points

	for index in graded.size():
		var point := graded[index]
		point.y = get_height(point.x, point.z)
		graded[index] = point

	var window := maxi(1, int(round(30.0 / maxf(track_step, 0.5))))
	var smoothed := graded

	for index in graded.size():
		var total := 0.0
		var samples := 0
		var first := maxi(0, index - window)
		var last := mini(graded.size(), index + window + 1)
		for other in range(first, last):
			total += graded[other].y
			samples += 1
		var point := smoothed[index]
		point.y = total / float(maxi(samples, 1))
		smoothed[index] = point

	var max_step := max_track_grade * track_step
	for index in range(1, smoothed.size()):
		var point := smoothed[index]
		var previous := smoothed[index - 1].y
		point.y = clampf(point.y, previous - max_step, previous + max_step)
		smoothed[index] = point

	return smoothed


func _carve_tracks() -> void:
	for track: Dictionary in _tracks:
		var points: PackedVector3Array = track["points"]
		var width: float = track["width"]
		_carve_track(points, width)


## Cuts a flat bench for the track into the grid, with a blend so the shoulder
## climbs gently into the surrounding desert instead of ending in a cut face.
func _carve_track(points: PackedVector3Array, width: float) -> void:
	var bench := width * 0.5 + 1.5
	var reach := bench + track_blend
	var stride := _cols + 1

	for index in range(points.size() - 1):
		var a := points[index]
		var b := points[index + 1]
		var min_x := minf(a.x, b.x) - reach
		var max_x := maxf(a.x, b.x) + reach
		var min_z := minf(a.z, b.z) - reach
		var max_z := maxf(a.z, b.z) + reach

		var i0 := maxi(0, int(floor((min_x + world_width * 0.5) / _cell_x)))
		var i1 := mini(_cols, int(ceil((max_x + world_width * 0.5) / _cell_x)))
		var j0 := maxi(0, int(floor((min_z + world_length * 0.5) / _cell_z)))
		var j1 := mini(_rows, int(ceil((max_z + world_length * 0.5) / _cell_z)))

		for j in range(j0, j1 + 1):
			var z := -world_length * 0.5 + float(j) * _cell_z
			for i in range(i0, i1 + 1):
				var x := -world_width * 0.5 + float(i) * _cell_x
				var hit := _segment_hit(x, z, a, b)
				var distance: float = hit.x
				if distance > reach:
					continue

				var target := lerpf(a.y, b.y, hit.y)
				var weight := 1.0 - smoothstep(bench, reach, distance)
				var cell := j * stride + i
				_heights[cell] = lerpf(_heights[cell], target, weight)
				if distance <= bench:
					_road_mask[cell] = 1


## Distance from `(x, z)` to the segment `a..b`, and how far along it the
## closest point lies, packed as `Vector2(distance, t)`.
func _segment_hit(x: float, z: float, a: Vector3, b: Vector3) -> Vector2:
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var length_squared := ab.length_squared()
	var t := 0.0

	if length_squared > 0.0001:
		t = clampf(Vector2(x - a.x, z - a.z).dot(ab) / length_squared, 0.0, 1.0)

	var closest := Vector2(a.x, a.z) + ab * t

	return Vector2(Vector2(x, z).distance_to(closest), t)


func _build_chunks() -> void:
	var chunks_x := maxi(1, int(ceil(world_width / chunk_size)))
	var chunks_z := maxi(1, int(ceil(world_length / chunk_size)))

	for chunk_z in chunks_z:
		var row_start := int(round(float(chunk_z) * float(_rows) / float(chunks_z)))
		var row_end := int(round(float(chunk_z + 1) * float(_rows) / float(chunks_z)))
		for chunk_x in chunks_x:
			var col_start := int(round(float(chunk_x) * float(_cols) / float(chunks_x)))
			var col_end := int(round(float(chunk_x + 1) * float(_cols) / float(chunks_x)))
			_build_chunk(col_start, col_end, row_start, row_end)


func _build_chunk(col_start: int, col_end: int, row_start: int, row_end: int) -> void:
	var span_x := col_end - col_start
	var span_z := row_end - row_start
	if span_x < 1 or span_z < 1:
		return

	var vert_cols := span_x + 1
	var vert_rows := span_z + 1
	var vertex_count := vert_cols * vert_rows
	var stride := _cols + 1
	var vertices := PackedVector3Array()
	vertices.resize(vertex_count)
	var normals := PackedVector3Array()
	normals.resize(vertex_count)
	var colors := PackedColorArray()
	colors.resize(vertex_count)

	var index := 0
	for j in range(row_start, row_end + 1):
		var z := -world_length * 0.5 + float(j) * _cell_z
		for i in range(col_start, col_end + 1):
			var x := -world_width * 0.5 + float(i) * _cell_x
			var height := _heights[j * stride + i]
			var normal := _grid_normal(i, j)
			vertices[index] = Vector3(x, height, z)
			normals[index] = normal
			colors[index] = _vertex_color(x, z, height, normal)
			index += 1

	var indices := PackedInt32Array()
	var faces := PackedVector3Array()
	var inner := corridor_width * 0.5 - 2.0

	for j in span_z:
		for i in span_x:
			var x0 := -world_width * 0.5 + float(col_start + i) * _cell_x
			var x1 := x0 + _cell_x
			# The highway's own flat strip and ground box cover the corridor.
			if absf(x0) <= inner and absf(x1) <= inner:
				continue

			var a := j * vert_cols + i
			var b := a + 1
			var c := a + vert_cols
			var d := c + 1

			indices.append(a)
			indices.append(b)
			indices.append(c)
			indices.append(b)
			indices.append(d)
			indices.append(c)

			faces.append(vertices[a])
			faces.append(vertices[b])
			faces.append(vertices[c])
			faces.append(vertices[b])
			faces.append(vertices[d])
			faces.append(vertices[c])

	if indices.is_empty():
		return

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _terrain_material
	add_child(instance)

	var body := StaticBody3D.new()
	body.set_meta(TireSurface.SURFACE_KEY, TireSurface.Kind.DIRT)
	var shape := CollisionShape3D.new()
	var concave := ConcavePolygonShape3D.new()
	concave.set_faces(faces)
	shape.shape = concave
	body.add_child(shape)
	add_child(body)


func _grid_normal(i: int, j: int) -> Vector3:
	var stride := _cols + 1
	var left := _heights[j * stride + maxi(i - 1, 0)]
	var right := _heights[j * stride + mini(i + 1, _cols)]
	var back := _heights[maxi(j - 1, 0) * stride + i]
	var front := _heights[mini(j + 1, _rows) * stride + i]

	var normal := Vector3(
		(left - right) / (2.0 * _cell_x),
		1.0,
		(back - front) / (2.0 * _cell_z)
	)

	return normal.normalized()


## Gradual vertex colours instead of texture regions: sand, dirt, gravel,
## sandstone, exposed rock and riverbed sediment blend through noise, height
## and slope, so no two areas meet in a hard line.
func _vertex_color(x: float, z: float, height: float, normal: Vector3) -> Color:
	var slope := 1.0 - normal.y
	var rock := smoothstep(rock_slope_min, rock_slope_max, slope)
	var high := smoothstep(ground_level + 10.0, ground_level + 34.0, height)

	var color := sand_color
	var patch := _color_noise.get_noise_2d(x, z)
	color = color.lerp(dirt_color, smoothstep(-0.15, 0.45, patch))

	var gravel := smoothstep(0.25, 0.65, _gravel_noise.get_noise_2d(x, z))
	color = color.lerp(gravel_color, gravel * 0.7)
	color = color.lerp(mesa_top_color, high * 0.45)
	color = color.lerp(sandstone_color if high > 0.35 else rock_color, rock)

	var sediment := _riverbed_mask(x, z) * (1.0 - high)
	color = color.lerp(sediment_color, sediment * 0.8)

	var shade := 0.92 + 0.14 * (0.5 + 0.5 * _detail_noise.get_noise_2d(x, z))

	return Color(color.r * shade, color.g * shade, color.b * shade)


func _build_road_meshes() -> void:
	for track: Dictionary in _tracks:
		var points: PackedVector3Array = track["points"]
		var width: float = track["width"]
		var surface: int = track["surface"]

		if surface == TrackSurface.DIRT:
			_build_road_ribbon(points, width, road_lift, 0.0, _dirt_road_material)
			var ruts := width * 0.3
			_build_road_ribbon(points, 0.5, road_lift + 0.004, -ruts, _rut_material)
			_build_road_ribbon(points, 0.5, road_lift + 0.004, ruts, _rut_material)
		else:
			_build_road_ribbon(points, width, road_lift, 0.0, _gravel_road_material)


func _build_road_ribbon(
	points: PackedVector3Array,
	width: float,
	lift: float,
	offset: float,
	material: Material
) -> void:
	var count := points.size()
	if count < 2:
		return

	var half := width * 0.5
	var laterals := PackedVector3Array()
	laterals.resize(count)

	for index in count:
		var previous := points[maxi(index - 1, 0)]
		var following := points[mini(index + 1, count - 1)]
		var direction := following - previous
		direction.y = 0.0
		if direction.length_squared() < 0.0001:
			direction = Vector3.FORWARD
		direction = direction.normalized()
		laterals[index] = Vector3(-direction.z, 0.0, direction.x)

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	for index in count - 1:
		var center_a := points[index]
		var center_b := points[index + 1]
		var lateral_a := laterals[index]
		var lateral_b := laterals[index + 1]

		var a := center_a + lateral_a * (offset - half)
		var b := center_a + lateral_a * (offset + half)
		var c := center_b + lateral_b * (offset - half)
		var d := center_b + lateral_b * (offset + half)
		a.y = center_a.y + lift
		b.y = center_a.y + lift
		c.y = center_b.y + lift
		d.y = center_b.y + lift

		_add_quad(surface, a, b, c, d)

	var mesh := surface.commit()
	if mesh == null:
		return

	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	add_child(instance)


func _add_quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var normal := (c - a).cross(b - a)
	if normal.length_squared() < 0.000001:
		normal = Vector3.UP
	else:
		normal = normal.normalized()
	if normal.y < 0.0:
		normal = -normal

	_add_vertex(surface, a, normal)
	_add_vertex(surface, b, normal)
	_add_vertex(surface, c, normal)
	_add_vertex(surface, b, normal)
	_add_vertex(surface, d, normal)
	_add_vertex(surface, c, normal)


func _add_vertex(surface: SurfaceTool, vertex: Vector3, normal: Vector3) -> void:
	surface.set_normal(normal)
	surface.add_vertex(vertex)
