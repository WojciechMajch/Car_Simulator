class_name IslandTerrain
extends Node3D
## Meshes and collides the island height field in square chunks, with a coarse
## far mesh for the distance.
##
## Each chunk is one `ArrayMesh` and one box of triangles for the vehicle: docile
## enough for `VehicleBody3D`-style contact and cheap enough to build at load. The
## far mesh is a low-resolution surface that takes over beyond `lod_distance`, so
## the full 8 x 5 km island does not need every chunk in view at once.
##
## Two things here matter for what the player sees. First, every chunk is placed
## at its own centre and stores its vertices relative to that centre: a terrain
## instance sitting at the world origin takes its visibility range from the
## island origin, so all 160 chunks would fade together and the ground would
## disappear under the camera instead of with distance. Second, the chunks and
## the far mesh never overlap: the chunks end exactly where the far mesh begins,
## because a hand-over that overlaps draws two nearly coplanar surfaces into the
## same depth and flickers. The far mesh is tiled for the same reason as the
## chunks, so each tile is culled by its own distance and not by the distance to
## the middle of the island. A far tile is the same size as a chunk and starts
## from the same corner, so the two are the same patch of ground with the same
## origin: the engine shows exactly one of them, with no overlap band between them
## and no hole either.

var heightfield: IslandHeightfield

var chunk_size: float = 500.0
## Distance at which the chunk meshes hand over to the far mesh, in metres.
var lod_distance: float = 2600.0
## Sample spacing of the far mesh, in metres.
var far_cell_size: float = 50.0

var _material: Material
var _preview: bool = false


## Builds the meshes and their collision.
##
## `preview` leaves out the runtime distance culling. The editor camera obeys the
## same visibility ranges as the game camera, so an editor view pulled back far
## enough to see the whole island hides every chunk mesh: the perimeter range
## would then be a coarse far tile or nothing at all. The editor therefore draws
## the full detail everywhere, and only the bake and the game build the LOD.
func build(field: IslandHeightfield, preview: bool = false) -> void:
	if field == null:
		push_error("IslandTerrain: no height field.")
		return

	heightfield = field
	_preview = preview
	chunk_size = maxf(chunk_size, field.cell_size * 4.0)
	_make_material()
	_build_chunks()
	if not _preview:
		_build_far_mesh()


func _make_material() -> void:
	var fallback := StandardMaterial3D.new()
	fallback.albedo_color = Color.WHITE
	fallback.vertex_color_use_as_albedo = true
	fallback.vertex_color_is_srgb = true
	fallback.roughness = 1.0
	fallback.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material = IslandMaterials.load_or(IslandMaterials.TERRAIN, fallback)


func _build_chunks() -> void:
	var chunks_x := maxi(1, int(ceil(heightfield.width / chunk_size)))
	var chunks_z := maxi(1, int(ceil(heightfield.depth / chunk_size)))

	for chunk_z in chunks_z:
		var row_start := int(round(float(chunk_z) * float(heightfield.rows) / float(chunks_z)))
		var row_end := int(round(float(chunk_z + 1) * float(heightfield.rows) / float(chunks_z)))
		for chunk_x in chunks_x:
			var col_start := int(round(float(chunk_x) * float(heightfield.cols) / float(chunks_x)))
			var col_end := int(round(float(chunk_x + 1) * float(heightfield.cols) / float(chunks_x)))
			_build_chunk(chunk_x, chunk_z, col_start, col_end, row_start, row_end)


func _build_chunk(
	chunk_x: int,
	chunk_z: int,
	col_start: int,
	col_end: int,
	row_start: int,
	row_end: int
) -> void:
	var span_x := col_end - col_start
	var span_z := row_end - row_start
	if span_x < 1 or span_z < 1:
		return

	# Centre of the chunk, in world space. The mesh and its collision are built
	# around this point so the instance has a meaningful transform.
	var origin := Vector3(
		-heightfield.width * 0.5 + (float(col_start) + float(span_x) * 0.5) * heightfield.cell_x,
		0.0,
		-heightfield.depth * 0.5 + (float(row_start) + float(span_z) * 0.5) * heightfield.cell_z
	)

	var vert_cols := span_x + 1
	var vert_rows := span_z + 1
	var vertex_count := vert_cols * vert_rows
	var stride := heightfield.cols + 1
	var vertices := PackedVector3Array()
	vertices.resize(vertex_count)
	var normals := PackedVector3Array()
	normals.resize(vertex_count)
	var colors := PackedColorArray()
	colors.resize(vertex_count)

	var index := 0
	for j in range(row_start, row_end + 1):
		var z := -heightfield.depth * 0.5 + float(j) * heightfield.cell_z
		for i in range(col_start, col_end + 1):
			var x := -heightfield.width * 0.5 + float(i) * heightfield.cell_x
			var height := heightfield.heights[j * stride + i]
			var normal := _grid_normal(i, j)
			vertices[index] = Vector3(x - origin.x, height, z - origin.z)
			normals[index] = normal
			colors[index] = heightfield.get_vertex_color(x, z, height, normal)
			index += 1

	var indices := PackedInt32Array()
	var faces := PackedVector3Array()

	for j in span_z:
		for i in span_x:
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
	instance.name = "Chunk_%d_%d" % [chunk_x, chunk_z]
	instance.mesh = mesh
	instance.material_override = _material
	instance.position = origin
	# Road decals project onto this layer as well as the default one.
	instance.layers = 1 | IslandDetails.DECAL_LAYER
	# The chunks stop exactly where the far tiles start; see the note at the top.
	# In the editor there are no far tiles and nothing is culled.
	if not _preview:
		instance.visibility_range_end = lod_distance
		instance.visibility_range_end_margin = 0.0
		instance.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	add_child(instance)

	var body := StaticBody3D.new()
	body.name = "ChunkBody_%d_%d" % [chunk_x, chunk_z]
	body.set_meta(TireSurface.SURFACE_KEY, TireSurface.Kind.DIRT)
	body.position = origin
	var shape := CollisionShape3D.new()
	var concave := ConcavePolygonShape3D.new()
	concave.set_faces(faces)
	shape.shape = concave
	body.add_child(shape)
	add_child(body)


## One quad per `far_cell_size` grid step, sampled from the same height field as
## the chunks, cut into tiles so each one can be hidden on its own distance.
func _build_far_mesh() -> void:
	var cells_x := maxi(2, int(round(heightfield.width / far_cell_size)))
	var cells_z := maxi(2, int(round(heightfield.depth / far_cell_size)))
	var cell := Vector2(
		heightfield.width / float(cells_x),
		heightfield.depth / float(cells_z)
	)
	# One far tile per terrain chunk, on the same grid, so the two LODs never
	# cover the same ground at the same time.
	var tile_cells := maxi(1, int(round(chunk_size / far_cell_size)))
	var tiles_x := maxi(1, int(ceil(float(cells_x) / float(tile_cells))))
	var tiles_z := maxi(1, int(ceil(float(cells_z) / float(tile_cells))))

	for tile_z in tiles_z:
		var row_start := tile_z * tile_cells
		var row_end := mini(row_start + tile_cells, cells_z)
		for tile_x in tiles_x:
			var col_start := tile_x * tile_cells
			var col_end := mini(col_start + tile_cells, cells_x)
			_build_far_tile(tile_x, tile_z, col_start, col_end, row_start, row_end, cell)


func _build_far_tile(
	tile_x: int,
	tile_z: int,
	col_start: int,
	col_end: int,
	row_start: int,
	row_end: int,
	cell: Vector2
) -> void:
	var span_x := col_end - col_start
	var span_z := row_end - row_start
	if span_x < 1 or span_z < 1:
		return

	var origin := Vector3(
		-heightfield.width * 0.5 + (float(col_start) + float(span_x) * 0.5) * cell.x,
		0.0,
		-heightfield.depth * 0.5 + (float(row_start) + float(span_z) * 0.5) * cell.y
	)

	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var stride := span_x + 1

	for j in range(row_start, row_end + 1):
		var z := -heightfield.depth * 0.5 + float(j) * cell.y
		for i in range(col_start, col_end + 1):
			var x := -heightfield.width * 0.5 + float(i) * cell.x
			var height := heightfield.get_height(x, z)
			var normal := heightfield.get_normal(x, z)
			vertices.append(Vector3(x - origin.x, height, z - origin.z))
			normals.append(normal)
			colors.append(heightfield.get_vertex_color(x, z, height, normal))

	for j in span_z:
		for i in span_x:
			var a := j * stride + i
			var b := a + 1
			var c := a + stride
			var d := c + 1
			indices.append(a)
			indices.append(b)
			indices.append(c)
			indices.append(b)
			indices.append(d)
			indices.append(c)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var instance := MeshInstance3D.new()
	instance.name = "TerrainFar_%d_%d" % [tile_x, tile_z]
	instance.mesh = mesh
	instance.material_override = _material
	instance.position = origin
	# Road decals project onto this layer as well as the default one.
	instance.layers = 1 | IslandDetails.DECAL_LAYER
	instance.visibility_range_begin = lod_distance
	instance.visibility_range_begin_margin = 0.0
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


func _grid_normal(i: int, j: int) -> Vector3:
	var stride := heightfield.cols + 1
	var left := heightfield.heights[j * stride + maxi(i - 1, 0)]
	var right := heightfield.heights[j * stride + mini(i + 1, heightfield.cols)]
	var back := heightfield.heights[maxi(j - 1, 0) * stride + i]
	var front := heightfield.heights[mini(j + 1, heightfield.rows) * stride + i]

	var normal := Vector3(
		(left - right) / (2.0 * heightfield.cell_x),
		1.0,
		(back - front) / (2.0 * heightfield.cell_z)
	)

	return normal.normalized()
