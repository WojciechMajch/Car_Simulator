class_name IslandAtmosphere
extends Node3D
## Moving air over the desert, around whatever camera is active:
## - heat shimmer: a full-screen pass that makes distant ground near the horizon
##   waver (`heat_shimmer.gdshader`),
## - dust motes: small specks of sand drifting with the wind close to the camera,
## - sand clouds: large, faint veils of blown sand rolling over the ground.
##
## All of it is visual only and switchable: `set_heat_shimmer()` and
## `set_dust()`, or the matching exports on `IslandWorld`. The particles keep
## their world positions (`local_coords` off), the emitters just follow the
## camera, so the wind carries the dust past the player.

const SHIMMER_MATERIAL := "res://resources/materials/heat_shimmer.tres"
const DUST_MATERIAL := "res://resources/materials/dust_particle.tres"
const CLOUD_MATERIAL := "res://resources/materials/sand_cloud.tres"
const DUST_PROCESS := "res://resources/particles/dust_motes.tres"
const CLOUD_PROCESS := "res://resources/particles/sand_clouds.tres"

var heightfield: IslandHeightfield

var _shimmer: MeshInstance3D
var _motes: GPUParticles3D
var _clouds: GPUParticles3D


func build(field: IslandHeightfield, heat_shimmer: bool, dust: bool) -> void:
	heightfield = field

	var shimmer_material := IslandMaterials.load_or(SHIMMER_MATERIAL, null)
	if shimmer_material != null:
		var quad := QuadMesh.new()
		quad.size = Vector2(1.0, 1.0)
		_shimmer = MeshInstance3D.new()
		_shimmer.name = "HeatShimmer"
		_shimmer.mesh = quad
		_shimmer.material_override = shimmer_material
		_shimmer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# The quad is placed by its shader, never by its transform: keep the
		# culler from ever dropping it.
		_shimmer.extra_cull_margin = 16384.0
		add_child(_shimmer)

	_motes = _make_particles("DustMotes", DUST_PROCESS, DUST_MATERIAL, 420, 7.0, 1.0)
	_clouds = _make_particles("SandClouds", CLOUD_PROCESS, CLOUD_MATERIAL, 26, 14.0, 1.0)

	set_heat_shimmer(heat_shimmer)
	set_dust(dust)


func set_heat_shimmer(enabled: bool) -> void:
	if _shimmer != null:
		_shimmer.visible = enabled


func set_dust(enabled: bool) -> void:
	for particles in [_motes, _clouds]:
		if particles != null:
			particles.emitting = enabled
			particles.visible = enabled


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var at := camera.global_position
	if _motes != null:
		_motes.global_position = at
	if _clouds != null and heightfield != null:
		_clouds.global_position = Vector3(at.x, heightfield.get_height(at.x, at.z) + 2.0, at.z)


func _make_particles(
	node_name: String, process_path: String, material_path: String, amount: int,
	lifetime: float, quad_size: float
) -> GPUParticles3D:
	var process := IslandMaterials.load_or(process_path, null)
	var material := IslandMaterials.load_or(material_path, null)
	if process == null or material == null:
		return null

	var quad := QuadMesh.new()
	quad.size = Vector2(quad_size, quad_size)
	quad.material = material

	var particles := GPUParticles3D.new()
	particles.name = node_name
	particles.amount = amount
	particles.lifetime = lifetime
	particles.preprocess = lifetime
	particles.local_coords = false
	particles.process_material = process
	particles.draw_pass_1 = quad
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.visibility_aabb = AABB(Vector3(-150.0, -40.0, -150.0), Vector3(300.0, 80.0, 300.0))
	add_child(particles)
	return particles
