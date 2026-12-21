class_name ConstructionArt
extends RefCounted
## Only the display meshes live here. Replacement models use a floor-centred pivot.

const Piece = ConstructionSite.Piece
const IRON := Color("474746")
const RUST := Color("9b4829")
const EDGE := Color("adada0")
const WOOD := Color("825337")
const YELLOW := Color("df992b")
static var meshes: Dictionary[int, ArrayMesh] = {}


static func model(kind: Piece, material: StandardMaterial3D) -> Node3D:
	if kind == Piece.PUMP:
		var pump := IslandPumpjack.new()
		pump.build(material, 0)
		# The site owns collision for both ghosts and completed pumps.
		for child in pump.get_children():
			if child is StaticBody3D:
				child.free()
		pump.set_process(false)
		return pump
	if not meshes.has(kind):
		meshes[kind] = _mesh(kind)
	var display := MeshInstance3D.new()
	display.mesh = meshes[kind]
	display.material_override = material
	return display


static func _mesh(kind: Piece) -> ArrayMesh:
	var st := IslandMeshes.begin()
	match kind:
		Piece.BENCH:
			_bench(st, Vector3.ZERO)
		Piece.SHOP:
			_bench(st, Vector3(-2.7, 0, -5.23))
			for side: int in [-1, 1]:
				for i in 5:
					var z := -5.8+i*2.9
					IslandMeshes.add_box(st, Vector3(side*4.35, 2.2, z), Vector3(0.2, 4.48, 0.22), RUST)
					IslandMeshes.add_box(st, Vector3(side*4.35, 0.38, z), Vector3(0.26, 0.76, 0.28), YELLOW)
					IslandMeshes.add_box(st, Vector3(0, 4.32, z), Vector3(8.9, 0.21, 0.19), IRON)
					IslandMeshes.add_prism(st, Vector3(4.32*side, 3.16, z), Vector3(3.18*side, 4.29, z), 0.09, 0.09, 5, RUST, IRON)
				for i in 12:
					IslandMeshes.add_box(st, Vector3(side*4.45, 2.1, -5.5+i), Vector3(0.09, 4.54, 0.99), IRON if i%4 else RUST)
			for i in 36:
				var x := -4.375+i*0.25
				IslandMeshes.add_box(st, Vector3(x, 4.49+i%2*0.04, 0), Vector3(0.25, 0.1, 12), EDGE if i%7 else RUST)
				IslandMeshes.add_box(st, Vector3(x, 2.14, -5.94), Vector3(0.25, 4.6, 0.1), IRON if i%3 else RUST)
			IslandMeshes.add_prism(st, Vector3(3.5, 0, -5.21), Vector3(3.5, 1.56, -5.21), 0.39, 0.39, 14, RUST, IRON)
			for y: float in [0.26, 1.34]:
				IslandMeshes.add_prism(st, Vector3(3.5, y, -5.21), Vector3(3.5, y+0.07, -5.21), 0.41, 0.41, 14, EDGE, IRON)
			IslandMeshes.add_box(st, Vector3(3.5, 1.68, -5.21), Vector3(0.54, 0.26, 0.4), YELLOW)
			for i in 9:
				IslandMeshes.add_box(st, Vector3(0.28, 4.24-i*0.14, 0), Vector3(0.05, 0.14, 0.05), EDGE)
			IslandMeshes.add_box(st, Vector3(0.28, 3, 0), Vector3(0.4, 0.28, 0.25), YELLOW)
			for z in [-3, 3]:
				IslandMeshes.add_box(st, Vector3(0, 4.12, z), Vector3(2, 0.1, 0.3), Color("fff3bf"))
			IslandMeshes.add_box(st, Vector3(3.9, 0.7, 5.3), Vector3(0.7, 1.4, 0.78), RUST)
			IslandMeshes.add_box(st, Vector3(3.9, 1.1, 5.71), Vector3(0.55, 0.36, 0.05), YELLOW)
		Piece.DOOR, Piece.WALL:
			for i in 20:
				var lintel := kind == Piece.DOOR and i >= 5 and i < 15
				var height := 0.21 if lintel else 2.38 + sin(i * 3.8) * 0.055
				var paint := RUST if i % 7 < 3 else IRON.lightened(0.07 * (i % 3))
				IslandMeshes.add_box(st, Vector3((i - 9.5) * 0.15, 2.3 - height / 2, 0),
					Vector3(0.15, height, 0.08 + i % 2 * 0.05), paint)
			for side in [-1, 1]:
				for x in [0.8, 1.43]:
					IslandMeshes.add_box(st, Vector3(side * x, 1.1, 0), Vector3(0.12, 2.42, 0.2), RUST)
				for y in [0.24, 1.77]:
					IslandMeshes.add_box(st, Vector3(side * 1.13, y, 0), Vector3(0.74, 0.09, 0.19), EDGE)
			IslandMeshes.add_box(st, Vector3(0, 2.2, 0), Vector3(3, 0.14, 0.2), IRON)
	return st.commit()


static func shutter(side: int) -> MeshInstance3D:
	var st := IslandMeshes.begin()
	IslandMeshes.add_box(st, Vector3.ZERO, Vector3(0.75, 2.09, 0.08), RUST)
	for y in [-0.9, 0.0, 0.9]:
		IslandMeshes.add_box(st, Vector3(0, y, 0), Vector3(0.73, 0.09, 0.12), IRON)
	IslandMeshes.add_box(st, Vector3(-side * 0.26, 0, 0), Vector3(0.05, 0.34, 0.15), YELLOW)
	var mesh := MeshInstance3D.new()
	mesh.mesh = st.commit()
	return mesh


static func _bench(st: SurfaceTool, at: Vector3) -> void:
	for side: int in [-1, 1]:
		for z: float in [-0.34, 0.34]:
			IslandMeshes.add_box(st, at+Vector3(side*0.88, 0.4, z), Vector3(0.09, 1.15, 0.09), RUST)
	for i in 5:
		IslandMeshes.add_box(st, at+Vector3(0, 0.94, -0.36+i*0.18), Vector3(2, 0.11, 0.175), WOOD.lightened(0.03*i))
	IslandMeshes.add_box(st, at+Vector3(0, 1.24, -0.41), Vector3(1.96, 0.55, 0.06), IRON)
	for i in 7:
		var x := -0.75+i*0.18
		IslandMeshes.add_box(st, at+Vector3(x, 1.28, -0.36), Vector3(0.035, 0.32-i*0.02, 0.05), EDGE)
		IslandMeshes.add_box(st, at+Vector3(x, 1.43, -0.36), Vector3(0.11, 0.06, 0.07), YELLOW if i%2 else EDGE)
	IslandMeshes.add_box(st, at+Vector3(0.65, 1.08, 0.12), Vector3(0.43, 0.17, 0.29), RUST)
	for x: float in [0.54, 0.76]:
		IslandMeshes.add_box(st, at+Vector3(x, 1.19, 0.12), Vector3(0.08, 0.16, 0.29), EDGE)
	IslandMeshes.add_prism(st, at+Vector3(0.65, 1.08, 0), at+Vector3(0.65, 1.08, 0.43), 0.022, 0.022, 8, EDGE, IRON)
