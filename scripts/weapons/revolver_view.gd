class_name RevolverView
extends Node3D
## Procedural profiles for the receiver and grip, with separately animated
## mechanical parts and a two-handed first-person rig.

const SIGHT_LINE: float = 0.065
const MUZZLE := Vector3(0, 0.028, -0.371)
const CYLINDER_CENTER := Vector3(0, 0.018, -0.103)

var cylinder_arm: Node3D
var cylinder: Node3D
var hammer: Node3D
var trigger: Node3D
var support: Node3D
var loader: Node3D
var flash: Node3D
var cases: Array[Node3D] = []
var _ejected: Array[Node3D] = []
var _support_sleeve: MeshInstance3D
var _steel: StandardMaterial3D
var _edge: StandardMaterial3D
var _dark: StandardMaterial3D
var _wood: StandardMaterial3D
var _skin: StandardMaterial3D
var _cloth: StandardMaterial3D
var _brass: StandardMaterial3D


func _ready() -> void:
	_steel = _material(Color("#4b5255"), 0.77, 0.43, Vector3(12, 72, 12))
	_edge = _material(Color("#7c8380"), 0.67, 0.39)
	_dark = _material(Color("#181d1e"), 0.47, 0.75)
	_wood = _material(Color("#64402a"), 0.0, 0.76, Vector3(10, 4, 70))
	_skin = _material(Color("#9e6d50"), 0.0, 0.84)
	_cloth = _material(Color("#474239"), 0.0, 0.95, Vector3(30, 30, 30))
	_brass = _material(Color("#c19a4d"), 0.64, 0.43)

	_profile(self, [
		Vector2(-0.175, 0.046), Vector2(-0.033, 0.046), Vector2(0.012, 0.033),
		Vector2(0.065, 0.009), Vector2(0.064, -0.045), Vector2(0.019, -0.058),
		Vector2(-0.046, -0.038), Vector2(-0.167, -0.029), Vector2(-0.185, -0.009)
	], 0.055, _steel)
	_profile(self, [
		Vector2(0.021, -0.039), Vector2(0.066, -0.038), Vector2(0.088, -0.063),
		Vector2(0.120, -0.137), Vector2(0.106, -0.173), Vector2(0.078, -0.178),
		Vector2(0.048, -0.158), Vector2(0.039, -0.099), Vector2(0.021, -0.068)
	], 0.061, _wood)
	for side: float in [-1.0, 1.0]:
		_axle(self, Vector3(side * 0.034, -0.106, 0.074), 0.008, 0.003, _edge, Vector3.RIGHT)
		for index in 5:
			var start := Vector3(side * 0.0277, -0.018 + index * 0.006, -0.024)
			_rod(self, start, start + Vector3(0.0, 0.002, 0.012 + index * 0.003), 0.0007, _edge)

	# Stepped barrel, vent rib, ejector shroud, and recessed muzzle.
	_axle(self, Vector3(0, 0.028, -0.262), 0.019, 0.192, _steel)
	_axle(self, Vector3(0, 0.028, -0.353), 0.021, 0.023, _edge)
	_axle(self, Vector3(0, 0.028, -0.365), 0.0122, 0.0015, _dark)
	_rod(self, Vector3(0, -0.004, -0.161), Vector3(0, -0.004, -0.318), 0.011, _steel)
	_profile(self, [Vector2(-0.342, 0.046), Vector2(-0.329, 0.052),
		Vector2(-0.172, 0.052), Vector2(-0.172, 0.046)], 0.020, _edge)
	var sight := _profile(self, [Vector2(-0.334, 0.050), Vector2(-0.328, SIGHT_LINE),
		Vector2(-0.320, SIGHT_LINE), Vector2(-0.311, 0.050)], 0.010, _dark)
	sight.name = "FrontSight"
	for side: float in [-1, 1]:
		var post := _profile(self, [Vector2(0.013, 0.036), Vector2(0.013, SIGHT_LINE),
			Vector2(0.030, SIGHT_LINE), Vector2(0.033, 0.036)], 0.010, _dark)
		post.position.x = side * 0.012

	cylinder_arm = _pivot(self, Vector3(-0.036, -0.012, -0.156))
	cylinder = _pivot(cylinder_arm, CYLINDER_CENTER - cylinder_arm.position)
	_axle(cylinder, Vector3.ZERO, 0.036, 0.091, _steel)
	_axle(cylinder, Vector3(0, 0, 0.045), 0.034, 0.004, _edge)
	for i in 6:
		var theta: float = TAU * float(i) / 6.0
		var offset := Vector3(cos(theta), sin(theta), 0) * 0.021
		_axle(cylinder, offset + Vector3(0, 0, -0.046), 0.0084, 0.002, _dark)
		var groove: Vector3 = offset * 1.66
		_rod(cylinder, groove + Vector3(0, 0, -0.030), groove + Vector3(0, 0, 0.023), 0.0044, _dark)
		var cartridge := _pivot(cylinder, offset + Vector3(0, 0, 0.047))
		_axle(cartridge, Vector3.ZERO, 0.0086, 0.003, _brass)
		_axle(cartridge, Vector3(0, 0, 0.002), 0.0025, 0.001, _edge)
		cases.append(cartridge)
		var falling := _pivot(self, Vector3.ZERO)
		_axle(falling, Vector3.ZERO, 0.0076, 0.026, _brass)
		_axle(falling, Vector3(0, 0, 0.014), 0.0086, 0.004, _brass)
		falling.hide()
		_ejected.append(falling)

	hammer = _pivot(self, Vector3(0, 0.023, 0.046))
	_profile(hammer, [Vector2(-0.007, -0.006), Vector2(0.005, 0.026),
		Vector2(0.027, 0.032), Vector2(0.024, 0.018), Vector2(0.008, 0.008)], 0.014, _steel)
	trigger = _pivot(self, Vector3(0, -0.040, -0.022))
	_rod(trigger, Vector3.ZERO, Vector3(0, -0.022, -0.010), 0.0036, _edge)
	_rod(trigger, Vector3(0, -0.022, -0.010), Vector3(0, -0.034, 0.003), 0.0031, _edge)
	var guard := [Vector3(0, -0.034, -0.105), Vector3(0, -0.075, -0.089),
		Vector3(0, -0.094, -0.050), Vector3(0, -0.083, -0.006), Vector3(0, -0.058, 0.024)]
	for i in range(guard.size() - 1):
		_rod(self, guard[i], guard[i + 1], 0.0055, _steel)

	_build_hands()
	loader = _pivot(support, Vector3(0.015, 0.008, -0.046))
	_axle(loader, Vector3(0, 0, 0.010), 0.031, 0.017, _dark)
	for i in 6:
		var offset := Vector3(cos(i * TAU / 6.0), sin(i * TAU / 6.0), 0) * 0.021
		_axle(loader, offset - Vector3(0, 0, 0.008), 0.007, 0.029, _brass)
	loader.hide()
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.73, 0.24)
	flash = _pivot(self, MUZZLE)
	_axle(flash, Vector3(0, 0, -0.018), 0.016, 0.049, glow)
	for i in 4:
		var ray := CylinderMesh.new()
		ray.top_radius = 0.0
		ray.bottom_radius = 0.010
		ray.height = 0.057 if i % 2 == 0 else 0.038
		ray.radial_segments = 5
		var axis := Vector3(cos(i * PI * 0.5), sin(i * PI * 0.5), -0.77).normalized()
		var spike := _mesh(flash, ray, axis * ray.height * 0.49, glow)
		spike.basis = Basis(Quaternion(Vector3.UP, axis))
	var flash_light := OmniLight3D.new()
	flash_light.omni_range = 0.6
	flash_light.light_color = Color("#ffc275")
	flash_light.light_energy = 0.8
	flash.add_child(flash_light)
	flash.hide()


func _build_hands() -> void:
	_limb(self, Vector3(0.053, -0.125, 0.109), Vector3(0.221, -0.204, 0.295), 0.032, _cloth)
	_limb(self, Vector3(0.030, -0.115, 0.090), Vector3(0.051, -0.121, 0.133), 0.030, _skin)
	for i in 3:
		var height: float = -0.085 - i * 0.018
		var end: float = 0.054 + i * 0.010
		_limb(self, Vector3(0.034, height, end + 0.015), Vector3(0.032, height, end - 0.025), 0.009, _skin)
		_limb(self, Vector3(0.032, height, end - 0.025), Vector3(-0.020, height, end - 0.025), 0.0086, _skin)
	_limb(self, Vector3(0.032, -0.059, 0.041), Vector3(0.022, -0.065, -0.021), 0.0084, _skin)
	_limb(self, Vector3(0.022, -0.065, -0.021), Vector3(0.003, -0.065, -0.031), 0.0075, _skin)
	_limb(self, Vector3(0.024, -0.055, 0.098), Vector3(-0.015, -0.041, 0.065), 0.011, _skin)

	support = _pivot(self, Vector3(-0.048, -0.122, 0.059))
	_support_sleeve = _limb(self, Vector3(-0.23, -0.32, 0.18), support.position, 0.033, _cloth)
	_limb(support, Vector3(-0.002, -0.008, 0.019), Vector3(0.011, 0.008, -0.015), 0.028, _skin)
	for i in 4:
		var z: float = -0.027 + i * 0.014
		_limb(support, Vector3(0.003, 0.004, z), Vector3(0.040 - i * 0.003, 0.016, z), 0.0077, _skin)
	_limb(support, Vector3(-0.014, 0.009, 0.009), Vector3(-0.005, 0.032, -0.026), 0.010, _skin)


func update_parts(kick: float, phase: float, chamber: int, spent: int, fired: bool) -> void:
	var opening: float = 0.0
	var reach: float = 0.0
	if phase >= 0.0:
		opening = smoothstep(0.12, 0.30, phase) * (1.0 - smoothstep(0.74, 0.87, phase))
		reach = smoothstep(0.05, 0.20, phase) * (1.0 - smoothstep(0.84, 0.98, phase))
	cylinder_arm.rotation.z = opening * 0.88
	cylinder.rotation.z = -TAU * float(chamber % 6) / 6.0 + kick * 0.40
	hammer.rotation.x = kick * -0.81
	trigger.rotation.x = kick * 0.42
	support.position = Vector3(-0.048, -0.122, 0.059).lerp(
		Vector3(-0.113, -0.032, -0.016 + 0.093 * sin(phase * PI)), reach
	)
	support.rotation = Vector3(-reach * 0.39, reach * 0.44, reach * -0.35)
	loader.visible = phase >= 0.38 and phase < 0.70
	if loader.visible:
		var insertion: float = smoothstep(0.39, 0.56, phase) * (1.0 - smoothstep(0.64, 0.72, phase))
		var breech: Vector3 = to_local(cylinder.to_global(Vector3(0, 0, 0.073)))
		support.position = support.position.lerp(breech - support.basis * loader.position, insertion)
		loader.basis = (support.global_basis.inverse() * cylinder.global_basis).orthonormalized()
	var elbow := Vector3(-0.23, -0.32, 0.18)
	var wrist: Vector3 = support.position + support.basis * Vector3(-0.011, -0.022, 0.009)
	var forearm: Vector3 = wrist - elbow
	_support_sleeve.position = (wrist + elbow) * 0.5
	_support_sleeve.quaternion = Quaternion(Vector3.UP, forearm.normalized())
	var sleeve := _support_sleeve.mesh as CapsuleMesh
	_support_sleeve.scale = Vector3(1.0, (forearm.length() + sleeve.radius * 2.0) / sleeve.height, 1.0)
	for i in cases.size():
		var relative: int = posmod(chamber - 1 - i, 6)
		var fired_case: bool = relative < spent
		cases[i].visible = phase < 0.34 or phase >= 0.66
		cases[i].position.z = 0.047 + 0.018 * smoothstep(0.27, 0.34, phase) * (1.0 if phase < 0.34 else 0.0)
		var shell: Node3D = _ejected[i]
		var drop: float = clampf((phase - 0.34) / 0.24, 0.0, 1.0)
		shell.visible = phase >= 0.34 and phase < 0.58
		shell.position = to_local(cases[i].global_position) + Vector3(
			(-0.034 - float(i) * 0.009) * drop, -0.22 * drop * drop, (0.025 + float(i) * 0.008) * drop
		)
		shell.rotation = Vector3(drop * (3.0 if fired_case else 4.1), float(i) * 0.26, drop * 3.2)
	flash.visible = fired


func _pivot(parent: Node3D, at: Vector3) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	node.position = at
	return node


func _material(color: Color, metal: float, rough: float, grain: Vector3 = Vector3.ZERO) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metal
	material.roughness = rough
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if grain != Vector3.ZERO:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.12
		var texture := NoiseTexture2D.new()
		texture.width = 128
		texture.height = 128
		texture.seamless = true
		texture.noise = noise
		var ramp := Gradient.new()
		ramp.colors = PackedColorArray([Color("#625751"), Color("#e2ddce")])
		texture.color_ramp = ramp
		material.albedo_texture = texture
		material.uv1_triplanar = true
		material.uv1_scale = grain
	return material


func _mesh(parent: Node3D, geometry: Mesh, position_local: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = geometry
	instance.material_override = material
	parent.add_child(instance)
	instance.position = position_local
	return instance


func _axle(parent: Node3D, at: Vector3, radius: float, length: float, material: Material, axis: Vector3 = Vector3.FORWARD) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 24
	mesh.rings = 0
	var instance := _mesh(parent, mesh, at, material)
	instance.basis = Basis(Quaternion(Vector3.UP, axis.normalized()))
	return instance


func _rod(parent: Node3D, a: Vector3, b: Vector3, thickness: float, material: Material) -> void:
	_axle(parent, (a + b) * 0.5, thickness, a.distance_to(b), material, b - a)


func _limb(parent: Node3D, a: Vector3, b: Vector3, thickness: float, material: Material) -> MeshInstance3D:
	var capsule := CapsuleMesh.new()
	capsule.radius = thickness
	capsule.height = a.distance_to(b) + thickness * 2.0
	capsule.radial_segments = 12
	capsule.rings = 4
	var instance := _mesh(parent, capsule, (a + b) * 0.5, material)
	instance.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))
	return instance


func _profile(parent: Node3D, points: PackedVector2Array, width: float, material: Material) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var indices: PackedInt32Array = Geometry2D.triangulate_polygon(points)
	var half: float = width * 0.5
	for i in range(0, indices.size(), 3):
		for side: float in [-1.0, 1.0]:
			for j in 3:
				var p: Vector2 = points[indices[i + (j if side > 0 else 2 - j)]]
				surface.add_vertex(Vector3(side * half, p.y, p.x))
	for i in points.size():
		var a: Vector2 = points[i]
		var b: Vector2 = points[(i + 1) % points.size()]
		for vertex: Vector3 in [
			Vector3(-half, a.y, a.x), Vector3(half, a.y, a.x), Vector3(half, b.y, b.x),
			Vector3(-half, a.y, a.x), Vector3(half, b.y, b.x), Vector3(-half, b.y, b.x)
		]:
			surface.add_vertex(vertex)
	surface.generate_normals()
	return _mesh(parent, surface.commit(), Vector3.ZERO, material)
