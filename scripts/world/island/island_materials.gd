class_name IslandMaterials
extends RefCounted
## Loads the island's look from `res://resources/materials/`.
##
## The world scripts used to build every material in code. The stylized look now
## lives in `.tres` files that can be tuned in the inspector; each loader falls
## back to the old code-built material when a file is missing, so the island
## still builds without them.

const TERRAIN := "res://resources/materials/island_terrain.tres"
const ROAD_ASPHALT := "res://resources/materials/road_asphalt.tres"
const ROAD_GRAVEL := "res://resources/materials/road_gravel.tres"
const ROAD_DIRT := "res://resources/materials/road_dirt.tres"
const ROAD_RUT := "res://resources/materials/road_rut.tres"
const ROAD_SHOULDER := "res://resources/materials/road_shoulder.tres"
const PROP_TOON := "res://resources/materials/prop_toon.tres"

static var _cache: Dictionary = {}


## The material at `path`, or `fallback` if it cannot be loaded.
static func load_or(path: String, fallback: Material) -> Material:
	if _cache.has(path):
		return _cache[path]
	if ResourceLoader.exists(path):
		var material := load(path) as Material
		if material != null:
			_cache[path] = material
			return material
	push_warning("IslandMaterials: %s missing, using the built-in fallback." % path)

	return fallback


## A prop material with the subtle toon shading of `prop_toon.tres`, in the given
## colour. Without the template it is a plain `StandardMaterial3D`.
static func prop(color: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var template := load_or(PROP_TOON, null) as StandardMaterial3D
	var material: StandardMaterial3D
	if template != null:
		material = template.duplicate() as StandardMaterial3D
		# The toon band edge is as soft as the roughness; below about 0.5 the
		# shading turns into a hard cel line, which is more than this look wants.
		material.roughness = maxf(roughness, template.roughness)
	else:
		material = StandardMaterial3D.new()
		material.roughness = roughness
	material.albedo_color = color
	if metallic > 0.0:
		material.metallic = metallic
		material.metallic_specular = 0.35

	return material
