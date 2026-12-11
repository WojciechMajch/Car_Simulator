extends WorldEnvironment
## Sets up the desert atmosphere: a low, warm sun with long shadows, a pale
## dust-hazed sky, and aerial perspective fog with a little ground haze in the
## valleys.
##
## The project had an empty `WorldEnvironment` and a shadowless direction light,
## so this is one component that fills both in from a single place. Nothing here
## is weather or a day/night cycle: the sun elevation and azimuth are exports, so
## a later time-of-day system can drive them, but for now the scene is fixed at
## late-afternoon daylight.

@export var sun: DirectionalLight3D
## Keep the `environment` resource assigned in the scene instead of building one
## from the exports below. The island uses this with
## `res://resources/environment/island_environment.tres`; only the sun is then
## placed from here. Off by default, so scenes without a resource are unchanged.
@export var use_assigned_environment: bool = false

@export_group("Sun")
## Degrees above the horizon. Low values give the long shadows.
@export var sun_elevation_degrees: float = 22.0
@export var sun_azimuth_degrees: float = 125.0
## Warm late-afternoon sunlight, kept away from a saturated orange.
@export var sun_color: Color = Color(1.0, 0.9, 0.76)
@export var sun_energy: float = 1.35
@export var shadow_max_distance: float = 400.0

@export_group("Sky")
@export var sky_top_color: Color = Color(0.2, 0.35, 0.56)
@export var sky_horizon_color: Color = Color(0.79, 0.72, 0.6)
@export var ground_horizon_color: Color = Color(0.66, 0.56, 0.44)
@export var ground_bottom_color: Color = Color(0.36, 0.29, 0.23)
@export var ambient_energy: float = 0.9

@export_group("Fog")
@export var fog_color: Color = Color(0.8, 0.72, 0.58)
@export var fog_light_energy: float = 0.8
## Exponential density. About `0.0009` shows the first mesas but hides the far
## end of the map.
@export var fog_density: float = 0.0009
@export var fog_aerial_perspective: float = 0.35
@export var fog_sun_scatter: float = 0.25
## Height of the mist layer above the ground, in metres.
@export var fog_height: float = 6.0
@export var fog_height_density: float = 0.03

@export_group("Look")
@export var tonemap_exposure: float = 1.0
## Pulled below 1 so the sandstone stays dusty rather than orange.
@export var color_saturation: float = 0.9
@export var color_contrast: float = 1.02


func _ready() -> void:
	if not (use_assigned_environment and environment != null):
		_apply_environment()
	_apply_sun()


func _apply_environment() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = sky_top_color
	sky_material.sky_horizon_color = sky_horizon_color
	sky_material.sky_curve = 0.12
	sky_material.ground_horizon_color = ground_horizon_color
	sky_material.ground_bottom_color = ground_bottom_color
	sky_material.ground_curve = 0.05
	sky_material.sun_angle_max = 12.0
	sky_material.sun_curve = 0.06

	var sky := Sky.new()
	sky.sky_material = sky_material

	var world := Environment.new()
	world.background_mode = Environment.BG_SKY
	world.sky = sky
	world.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	world.ambient_light_sky_contribution = 1.0
	world.ambient_light_energy = ambient_energy
	world.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	world.tonemap_mode = Environment.TONE_MAPPER_ACES
	world.tonemap_exposure = tonemap_exposure
	world.tonemap_white = 6.0

	world.fog_enabled = true
	world.fog_light_color = fog_color
	world.fog_light_energy = fog_light_energy
	world.fog_density = fog_density
	world.fog_aerial_perspective = fog_aerial_perspective
	world.fog_sky_affect = 0.25
	world.fog_sun_scatter = fog_sun_scatter
	world.fog_height = fog_height
	world.fog_height_density = fog_height_density

	world.adjustment_enabled = true
	world.adjustment_saturation = color_saturation
	world.adjustment_contrast = color_contrast

	environment = world


func _apply_sun() -> void:
	if sun == null:
		push_warning("DesertAtmosphere has no sun to place.")
		return

	sun.rotation_degrees = Vector3(-sun_elevation_degrees, sun_azimuth_degrees, 0.0)
	sun.light_color = sun_color
	sun.light_energy = sun_energy
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = shadow_max_distance
	sun.shadow_bias = 0.04
	sun.shadow_blur = 1.5
