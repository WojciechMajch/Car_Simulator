class_name AttachmentArt
extends RefCounted

const STEEL := Color("555755")
const RUST := Color("924728")
const EDGE := Color("b0a387")
const PAINT := Color("e2a235")
const TANK := Color("a3301d")


static func finish(st: SurfaceTool) -> MeshInstance3D:
	var display := MeshInstance3D.new()
	display.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.79
	mat.metallic = 0.32
	display.material_override = mat
	return display


static func plate(width: float, height: float) -> MeshInstance3D:
	var st := IslandMeshes.begin()
	for i in 5:
		var x := width * (i - 2) / 5.0
		IslandMeshes.add_box(st, Vector3(x, 0, -0.018 * (i % 2)),
			Vector3(width / 5, height * (1.0 - 0.04 * (i % 3)), 0.065), STEEL if i != 1 else RUST)
	for sign_y in [-1, 1]:
		var y: float = height * sign_y * 0.32
		IslandMeshes.add_box(st, Vector3(0, y, -0.062), Vector3(width, 0.058, 0.05), RUST)
		for i in 5:
			IslandMeshes.add_box(st, Vector3(width * (i - 2) / 5, y, -0.093), Vector3.ONE * 0.04, EDGE)
	return finish(st)


static func ram(width: float) -> MeshInstance3D:
	var st := IslandMeshes.begin()
	IslandMeshes.add_box(st, Vector3.ZERO, Vector3(width, 0.42, 0.25), RUST)
	for sign_y in [-1, 1]:
		IslandMeshes.add_box(st, Vector3(0, sign_y * 0.2, -0.13), Vector3(width, 0.08, 0.12), STEEL)
	for i in 9:
		var x := width * (i - 4) / 9.0
		IslandMeshes.add_prism(st, Vector3(x, 0, -0.12), Vector3(x, 0.08, -0.53 + absf(x) * 0.16),
			0.115, 0.02, 4, EDGE, STEEL)
		IslandMeshes.add_box(st, Vector3(x, 0, -0.13), Vector3(0.1, 0.38, 0.08), PAINT if i % 2 else STEEL)
	return finish(st)


static func burner() -> MeshInstance3D:
	var st := IslandMeshes.begin()
	IslandMeshes.add_prism(st, Vector3.DOWN * 0.37, Vector3.ZERO, 0.23, 0.13, 10, STEEL, EDGE)
	IslandMeshes.add_box(st, Vector3.ZERO, Vector3(0.43, 0.28, 0.52), RUST)
	for side in [-1, 1]:
		var x: float = side * 0.26
		IslandMeshes.add_prism(st, Vector3(x, -0.04, 0.39), Vector3(x, -0.04, -0.29), 0.135, 0.135, 9, TANK, STEEL)
		for z in [-0.19, 0.24]:
			IslandMeshes.add_prism(st, Vector3(x, -0.04, z), Vector3(x, -0.04, z + 0.05), 0.14, 0.14, 9, EDGE, STEEL)
		IslandMeshes.add_prism(st, Vector3(x, 0, -0.27), Vector3(0, 0, -0.65), 0.037, 0.037, 6, PAINT, RUST)
	IslandMeshes.add_prism(st, Vector3.ZERO, Vector3.FORWARD * 0.99, 0.1, 0.07, 10, STEEL, EDGE)
	IslandMeshes.add_prism(st, Vector3.FORWARD * 0.81, Vector3.FORWARD * 1.08, 0.105, 0.16, 10, RUST, STEEL)
	return finish(st)


static func roof_mount() -> MeshInstance3D:
	var st := IslandMeshes.begin()
	for x in [-0.29, 0.29]:
		IslandMeshes.add_box(st, Vector3(x, -0.16, 0), Vector3(0.08, 0.37, 1.02), STEEL)
	for z in [-0.42, 0.42]:
		IslandMeshes.add_box(st, Vector3(0, -0.04, z), Vector3(0.75, 0.11, 0.09), RUST)
	IslandMeshes.add_box(st, Vector3.ZERO, Vector3(0.69, 0.07, 0.85), STEEL)
	return finish(st)


static func rack() -> MeshInstance3D:
	var st := IslandMeshes.begin()
	for z in [-0.42, 0.42]:
		IslandMeshes.add_box(st, Vector3(0, 0, z), Vector3(0.84, 0.1, 0.14), RUST)
		for i in 6:
			IslandMeshes.add_box(st, Vector3((i - 2.5) * 0.16, 0.09, z), Vector3(0.025, 0.19, 0.1), EDGE)
	return finish(st)


static func spear() -> MeshInstance3D:
	var st := IslandMeshes.begin()
	IslandMeshes.add_prism(st, Vector3.BACK * 0.82, Vector3.FORWARD * 0.78, 0.031, 0.032, 6, EDGE, STEEL)
	IslandMeshes.add_prism(st, Vector3.FORWARD * 0.5, Vector3.FORWARD * 0.83, 0.067, 0.067, 8, TANK, EDGE)
	IslandMeshes.add_prism(st, Vector3.FORWARD * 0.83, Vector3.FORWARD * 1.01, 0.063, 0.005, 6, PAINT, STEEL)
	IslandMeshes.add_box(st, Vector3(0, 0, 0.68), Vector3(0.115, 0.035, 0.18), RUST)
	return finish(st)


static func ghost(node: MeshInstance3D, enabled: bool) -> void:
	var mat := node.material_override as StandardMaterial3D
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if enabled else BaseMaterial3D.TRANSPARENCY_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if enabled else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.vertex_color_use_as_albedo = not enabled
	mat.albedo_color = Color(1, 0.66, 0.19, 0.5) if enabled else Color.WHITE
