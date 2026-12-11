class_name TireSurface
extends RefCounted

enum Kind { ASPHALT, DIRT, GRASS }

## Query-only surfaces mirror visual road ribbons without changing wheel support.
const QUERY_LAYER: int = 1 << 19
const SURFACE_KEY: StringName = &"tire_surface"


## Use the same query for physical grip and the dust/mark material. The
## sampled point can sit slightly above the solid terrain on a road ribbon.
static func sample(
	space: PhysicsDirectSpaceState3D, query: PhysicsRayQueryParameters3D,
	point: Vector3, normal: Vector3, collider: CollisionObject3D
) -> Dictionary:
	var kind: Kind = Kind.ASPHALT
	if is_instance_valid(collider):
		kind = collider.get_meta(SURFACE_KEY, Kind.ASPHALT)
	query.from = point + normal * 0.24
	query.to = point - normal * 0.04
	var hit: Dictionary = space.intersect_ray(query)
	if not hit.is_empty():
		kind = hit.collider.get_meta(SURFACE_KEY, kind)
		point = hit.position
		normal = hit.normal
		if normal.dot(query.from - point) < 0.0:
			normal = -normal
	return {"kind": kind, "point": point, "normal": normal}


static func add_proxy(parent: Node3D, shape: Shape3D, kind: Kind) -> void:
	if shape == null:
		return

	var mesh_shape := shape as ConcavePolygonShape3D
	if mesh_shape != null:
		mesh_shape.backface_collision = true

	var proxy := StaticBody3D.new()
	proxy.collision_layer = QUERY_LAYER
	proxy.collision_mask = 0
	proxy.set_meta(SURFACE_KEY, kind)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	proxy.add_child(collider)
	parent.add_child(proxy)
