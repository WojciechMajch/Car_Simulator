class_name IslandClouds
extends Node3D
## Low-poly clouds: chunky faceted meshes high over the island that drift
## slowly with the wind and wrap around. Fog does not touch them, so they stay
## white against the pastel sky (docs/ART_STYLE.md).

const P := preload("res://scripts/art/art_palette.gd")

@export_range(0, 80, 1) var cloud_count: int = 64
@export_range(100.0, 1500.0, 10.0, "suffix:m") var altitude: float = 300.0
@export var wind := Vector2(3.5, 1.2)
## Half extent of the cloud field around the island centre; beyond the map, so
## clouds also sit over the horizon.
@export var field_half := Vector2(6500.0, 5000.0)

var _rng := RandomNumberGenerator.new()
var _clouds: Array[MeshInstance3D] = []


func build(seed_value: int) -> void:
	_rng.seed = seed_value
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 1.0
	material.disable_fog = true
	material.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	var shapes: Array[ArrayMesh] = []
	for i in 6:
		shapes.append(_cloud_mesh())
	for i in cloud_count:
		var cloud := MeshInstance3D.new()
		cloud.name = "Cloud%d" % i
		cloud.mesh = shapes[i % shapes.size()]
		cloud.material_override = material
		cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var size := _rng.randf_range(1.1, 2.4)
		cloud.scale = Vector3(size, size * _rng.randf_range(0.8, 1.1), size)
		cloud.rotation.y = _rng.randf_range(0.0, TAU)
		cloud.position = Vector3(_rng.randf_range(-field_half.x, field_half.x),
			altitude + _rng.randf_range(-60.0, 140.0), _rng.randf_range(-field_half.y, field_half.y))
		add_child(cloud)
		_clouds.append(cloud)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var step := Vector3(wind.x, 0.0, wind.y) * delta
	for cloud: MeshInstance3D in _clouds:
		var at := cloud.position + step
		at.x = wrapf(at.x, -field_half.x, field_half.x)
		at.z = wrapf(at.z, -field_half.y, field_half.y)
		cloud.position = at


## A row of puffs, the bottom cut flat.
func _cloud_mesh() -> ArrayMesh:
	var st := IslandMeshes.begin()
	var puffs := _rng.randi_range(4, 7)
	var length := 0.0
	for i in puffs:
		var radius := _rng.randf_range(18.0, 34.0) * (1.0 - absf(i - puffs * 0.5) / puffs * 0.6)
		var center := Vector3(length, radius * 0.25, _rng.randf_range(-10.0, 10.0))
		IslandMeshes.add_blob(st, _rng, center, Vector3(radius, radius * 0.7, radius * 0.85), 0.22,
			P.color(P.SKY_HORIZON), P.color(P.CLOUD))
		length += radius * _rng.randf_range(0.9, 1.3)
	var arrays := st.commit_to_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		vertices[i] = Vector3(vertices[i].x - length * 0.5, maxf(vertices[i].y, 0.0), vertices[i].z)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
