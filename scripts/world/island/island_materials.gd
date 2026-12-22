class_name IslandMaterials
extends RefCounted
## Loads the island's look from `res://resources/materials/`.
##
## The world scripts used to build every material in code. The stylized look now
## lives in `.tres` files that can be tuned in the inspector; each loader falls
## back to the old code-built material when a file is missing, so the island
## still builds without them.

const TERRAIN := "res://resources/materials/island_terrain.tres"
const ROAD_CONCRETE := "res://resources/materials/road_concrete.tres"
const ROAD_GRAVEL := "res://resources/materials/road_gravel.tres"
const ROAD_DIRT := "res://resources/materials/road_dirt.tres"
const ROAD_RUT := "res://resources/materials/road_rut.tres"
const ROAD_SHOULDER := "res://resources/materials/road_shoulder.tres"
const LOWPOLY := "res://resources/materials/lowpoly.tres"
## Low-poly material with rust faces from vertex alpha, for sheet metal and wrecks.
const LOWPOLY_RUST := "res://resources/materials/lowpoly_rust.tres"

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


## A prop material in the given colour: the shared low-poly material
## (`lowpoly.tres`) tinted and snapped to the palette (docs/ART_STYLE.md).
## Without it, a plain `StandardMaterial3D`. Roughness and metallic only apply
## to that fallback: the low-poly look has no shiny metal.
static func prop(color: Color, roughness: float, metallic: float = 0.0) -> Material:
	var key := "prop:%s" % color.to_html()
	if _cache.has(key):
		return _cache[key]
	var template := load_or(LOWPOLY, null) as ShaderMaterial
	var material: Material
	if template != null:
		var shaded := template.duplicate() as ShaderMaterial
		shaded.set_shader_parameter(&"tint", color)
		shaded.set_shader_parameter(&"snap_to_palette", true)
		material = shaded
	else:
		var plain := StandardMaterial3D.new()
		plain.albedo_color = color
		plain.roughness = roughness
		plain.metallic = metallic
		material = plain
	_cache[key] = material
	return material
