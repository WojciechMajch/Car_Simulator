extends SceneTree
## Renders the art-style preview (docs/art/style_preview.png): faceted terrain
## and mesas, acacias, cacti, dry bushes, rocks, a rusty wreck, barrels, water
## and low-poly clouds, all on resources/materials/lowpoly.tres with the colours
## of ArtPalette, under the light and fog values of docs/ART_STYLE.md.
## Run windowed: godot --path . --resolution 1280x720 -s tools/render_style_preview.gd

const OUT := "res://docs/art/style_preview.png"
const P := preload("res://scripts/art/art_palette.gd")

var _rng := RandomNumberGenerator.new()
var _material: ShaderMaterial
var _rust: ShaderMaterial


func _initialize() -> void:
	_rng.seed = 7
	_material = load("res://resources/materials/lowpoly.tres") as ShaderMaterial
	_rust = _material.duplicate() as ShaderMaterial
	_rust.set_shader_parameter(&"rust_from_alpha", true)
	var world := Node3D.new()
	root.add_child(world)
	_environment(world)
	_add(world, _terrain(), _material)
	_add(world, _water(), _material)
	var st := IslandMeshes.begin()
	for spot: Vector3 in [Vector3(-14, 0, -6), Vector3(9, 0, -16), Vector3(-30, 0, -30)]:
		_acacia(st, _ground(spot), _rng.randf_range(0.9, 1.3))
	for spot: Vector3 in [Vector3(-4, 0, 2), Vector3(14, 0, -4), Vector3(-20, 0, 6), Vector3(3, 0, -24)]:
		_saguaro(st, _ground(spot))
	for i in 14:
		var spot := _ground(Vector3(_rng.randf_range(-30, 25), 0, _rng.randf_range(-30, 10)))
		IslandMeshes.add_blob(st, _rng, spot + Vector3(0, 0.3, 0), Vector3(0.8, 0.5, 0.8) * _rng.randf_range(0.6, 1.3), 0.3,
			P.color(P.DRY_BUSH), P.color(P.DRY_GRASS))
	for i in 9:
		var spot := _ground(Vector3(_rng.randf_range(-30, 25), 0, _rng.randf_range(-30, 10)))
		var size := _rng.randf_range(0.6, 2.4)
		IslandMeshes.add_blob(st, _rng, spot + Vector3(0, size * 0.3, 0), Vector3(size, size * 0.7, size * 0.9), 0.35,
			P.color(P.ROCK_DARK), P.color(P.MESA))
	for cloud: Vector3 in [Vector3(-60, 55, -160), Vector3(40, 70, -200), Vector3(110, 60, -150)]:
		for puff in 4:
			IslandMeshes.add_blob(st, _rng, cloud + Vector3(puff * 9 - 13, _rng.randf_range(-2, 3), 0),
				Vector3(10, 6, 6) * _rng.randf_range(0.7, 1.2), 0.25, P.color(P.SKY_HORIZON), P.color(P.CLOUD))
	_add(world, st.commit(), _material)
	var wreck := MeshInstance3D.new()
	wreck.mesh = SalvageMeshes.wreck(0, 2, 3)
	wreck.material_override = _rust
	wreck.position = _ground(Vector3(4, 0, -6))
	wreck.rotation.y = 0.7
	world.add_child(wreck)
	for i in 3:
		var barrel := MeshInstance3D.new()
		barrel.mesh = IslandMeshes.barrel(P.color([P.PAINT_RED, P.PAINT_BLUE, P.PAINT_YELLOW][i]))
		barrel.material_override = _material
		barrel.position = _ground(Vector3(7.5 + i * 0.7, 0, -2.5 + (i % 2) * 0.6))
		world.add_child(barrel)
	var camera := Camera3D.new()
	camera.fov = 55
	world.add_child(camera)
	camera.look_at_from_position(Vector3(8, 6.5, 24), Vector3(0, 3, -30))
	camera.make_current()
	for i in 30:
		await process_frame
	var image := root.get_viewport().get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path(OUT))
	print("[style] wrote ", OUT)
	quit()


## Sky, sun, fog and SSAO as in docs/ART_STYLE.md, section "Light and fog".
func _environment(world: Node3D) -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = P.color(P.SKY_TOP)
	sky_material.sky_horizon_color = P.color(P.SKY_HORIZON)
	sky_material.ground_horizon_color = P.color(P.SAND_LIGHT)
	sky_material.ground_bottom_color = P.color(P.SAND)
	sky_material.sun_angle_max = 8.0
	var sky := Sky.new()
	sky.sky_material = sky_material
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.92
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.5
	env.fog_enabled = true
	env.fog_light_color = P.color(P.SAND_LIGHT)
	env.fog_density = 0.0015
	env.fog_sky_affect = 0.15
	var holder := WorldEnvironment.new()
	holder.environment = env
	world.add_child(holder)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#fff1dc")
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.rotation_degrees = Vector3(-42, -35, 0)
	world.add_child(sun)


func _height(x: float, z: float) -> float:
	var hills := sin(x * 0.07) * cos(z * 0.06) * 1.2
	var ridge := maxf(0.0, -z - 45.0) * 0.55 + maxf(0.0, absf(x) - 40.0) * 0.4
	return hills + ridge * (0.7 + 0.3 * sin(x * 0.11))


func _ground(at: Vector3) -> Vector3:
	return Vector3(at.x, _height(at.x, at.z), at.z)


## Large triangles; colour by height and slope with a small pick per face.
func _terrain() -> ArrayMesh:
	var st := IslandMeshes.begin()
	var step := 6.0
	for i in 40:
		for j in 30:
			var x := -120.0 + i * step
			var z := -150.0 + j * step
			var corners := [Vector3(x, 0, z), Vector3(x + step, 0, z), Vector3(x + step, 0, z + step), Vector3(x, 0, z + step)]
			for k in 4:
				var c: Vector3 = corners[k]
				var jitter := 0.0 if (c.z > -40.0 and absf(c.x) < 40.0) else sin(c.x * 1.7 + c.z * 2.3) * 2.0
				corners[k] = Vector3(c.x, _height(c.x, c.z) + jitter, c.z)
			for tri: Array in [[0, 2, 1], [0, 3, 2]]:
				var a: Vector3 = corners[tri[0]]
				var b: Vector3 = corners[tri[1]]
				var d: Vector3 = corners[tri[2]]
				var normal := (b - a).cross(d - a).normalized()
				var height := (a.y + b.y + d.y) / 3.0
				var index: int = P.SAND
				if normal.y < 0.8:
					index = P.ROCK_RED if normal.y < 0.6 else P.MESA
				elif height > 14.0:
					index = P.MESA_LIGHT
				elif _rng.randf() < 0.3:
					index = P.SAND_LIGHT if _rng.randf() < 0.6 else P.SAND_WARM
				var color := P.color(index)
				for v: Vector3 in [a, b, d]:
					st.set_color(color)
					st.add_vertex(v)
	st.generate_normals()
	return st.commit()


func _water() -> ArrayMesh:
	var st := IslandMeshes.begin()
	var step := 5.0
	for i in 12:
		for j in 8:
			var x := 30.0 + i * step
			var z := -10.0 + j * step
			var lift := func(px: float, pz: float) -> Vector3:
				return Vector3(px, -0.6 + sin(px * 1.3 + pz * 0.7) * 0.12, pz)
			var q: Array = [lift.call(x, z), lift.call(x + step, z), lift.call(x + step, z + step), lift.call(x, z + step)]
			for tri: Array in [[0, 2, 1], [0, 3, 2]]:
				var color := P.color(P.WATER_SHALLOW if x < 40.0 else (P.WATER if _rng.randf() < 0.8 else P.WATER_DEEP))
				for k: int in tri:
					st.set_color(color)
					st.add_vertex(q[k])
	st.generate_normals()
	return st.commit()


## Umbrella acacia: a leaning trunk that forks, and a wide flat canopy.
func _acacia(st: SurfaceTool, base: Vector3, size: float) -> void:
	var bark := P.color(P.WOOD_DARK)
	var fork := base + Vector3(0.4, 2.6, 0.1) * size
	IslandMeshes.add_prism(st, base, fork, 0.22 * size, 0.16 * size, 5, bark, bark.darkened(0.2))
	for arm: Vector3 in [Vector3(-1.6, 1.6, 0.4), Vector3(1.4, 1.8, -0.6), Vector3(0.2, 1.9, 1.3)]:
		IslandMeshes.add_prism(st, fork, fork + arm * size, 0.12 * size, 0.07 * size, 4, bark, bark.darkened(0.15))
	var top := fork + Vector3(0, 2.1, 0) * size
	IslandMeshes.add_blob(st, _rng, top, Vector3(3.6, 0.7, 3.2) * size, 0.2, P.color(P.ACACIA), P.color(P.DRY_BUSH))
	IslandMeshes.add_blob(st, _rng, top + Vector3(1.6, 0.3, -0.8) * size, Vector3(2.0, 0.5, 1.8) * size, 0.2, P.color(P.ACACIA), P.color(P.DRY_BUSH))


func _saguaro(st: SurfaceTool, base: Vector3) -> void:
	var green := P.color(P.CACTUS)
	var light := green.lightened(0.12)
	var height := _rng.randf_range(3.0, 4.5)
	IslandMeshes.add_prism(st, base, base + Vector3(0, height, 0), 0.32, 0.26, 6, light, green)
	for side: float in [-1.0, 1.0]:
		if _rng.randf() < 0.3:
			continue
		var elbow := base + Vector3(side * 0.3, _rng.randf_range(1.2, 2.2), 0)
		var out := elbow + Vector3(side * 0.7, 0.1, 0)
		IslandMeshes.add_prism(st, elbow, out, 0.18, 0.18, 5, light, green)
		IslandMeshes.add_prism(st, out, out + Vector3(0, _rng.randf_range(0.9, 1.5), 0), 0.18, 0.15, 5, light, green)


func _add(world: Node3D, mesh: Mesh, material: Material) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	world.add_child(node)
