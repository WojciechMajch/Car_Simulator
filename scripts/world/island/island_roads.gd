class_name IslandRoads
extends Node3D
## Draws every road in the height field: the paved highway, the gravel service
## roads, the dirt tracks with their wheel ruts and the narrow off-road trails.
##
## The benches are already cut into the terrain by `IslandHeightfield`; this only
## lays the driving surface on top, so a wheel never meets a step at the edge.

var heightfield: IslandHeightfield
## How far each surface sits above the ground under it, in metres. Every surface
## has its own step, so where two roads cross exactly one of them is on top
## instead of both being drawn into the same depth.
var paved_lift: float = 0.02
var gravel_lift: float = 0.03
var dirt_lift: float = 0.04
var rut_lift: float = 0.055

var _asphalt: StandardMaterial3D
var _gravel: StandardMaterial3D
var _dirt: StandardMaterial3D
var _rut: StandardMaterial3D

@export_group("Look")
var asphalt_color: Color = Color(0.17, 0.17, 0.18)
var gravel_color: Color = Color(0.46, 0.4, 0.32)
var dirt_color: Color = Color(0.45, 0.35, 0.26)
var rut_color: Color = Color(0.32, 0.24, 0.17)


func build(field: IslandHeightfield) -> void:
	if field == null:
		push_error("IslandRoads: no height field.")
		return

	heightfield = field
	_make_materials()

	for road: Dictionary in field.roads:
		_build_road(road)


func _make_materials() -> void:
	_asphalt = _make_material(asphalt_color)
	_gravel = _make_material(gravel_color)
	_dirt = _make_material(dirt_color)
	_rut = _make_material(rut_color)


func _make_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.98
	material.metallic_specular = 0.1
	material.cull_mode = BaseMaterial3D.CULL_DISABLED

	return material


func _build_road(road: Dictionary) -> void:
	var points: PackedVector3Array = road["points"]
	var width: float = road["width"]
	var surface: int = road["surface"]

	match surface:
		IslandHeightfield.Surface.PAVED:
			_add_ribbon(points, width, paved_lift, 0.0, _asphalt)
		IslandHeightfield.Surface.GRAVEL:
			_add_ribbon(points, width, gravel_lift, 0.0, _gravel)
		_:
			_add_ribbon(points, width, dirt_lift, 0.0, _dirt)
			var ruts := width * 0.3
			_add_ribbon(points, 0.5, rut_lift, -ruts, _rut)
			_add_ribbon(points, 0.5, rut_lift, ruts, _rut)


## Lays a flat strip along the road centreline. `offset` moves it sideways, used
## for the two wheel ruts of a dirt track.
func _add_ribbon(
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
		# Follow the ground that actually carries the wheels: the bench carved into
		# the height field, sampled as the rendered triangle rather than the road
		# spline, plus this surface's lift. The ribbon is then always a little proud
		# of the terrain instead of sinking through it on a crest or a bend.
		a.y = heightfield.get_surface_height(a.x, a.z) + lift
		b.y = heightfield.get_surface_height(b.x, b.z) + lift
		c.y = heightfield.get_surface_height(c.x, c.z) + lift
		d.y = heightfield.get_surface_height(d.x, d.z) + lift

		_add_quad(surface, a, b, c, d)

	var mesh := surface.commit()
	if mesh == null:
		return

	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	add_child(instance)

	# Ribbons are rendered just above the physical terrain. A dedicated query
	# shape identifies the topmost visible surface for smoke color and marks.
	if material != _rut:
		var kind: TireSurface.Kind = (
			TireSurface.Kind.ASPHALT if material == _asphalt else TireSurface.Kind.DIRT
		)
		TireSurface.add_proxy(instance, mesh.create_trimesh_shape(), kind)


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
