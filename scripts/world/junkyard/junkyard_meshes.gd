class_name JunkyardMeshes
extends RefCounted
## Flat-shaded, vertex-coloured mesh pieces for the junkyard dressing. They use
## the salvage metal material, so the colour alpha is how much rust shows.

const IRON := Color(0.30, 0.25, 0.21, 0.8)
const DARK := Color(0.13, 0.12, 0.11, 0.3)
const RUBBER := Color(0.17, 0.155, 0.14, 0.0)
const GLASS := Color(0.12, 0.15, 0.18, 0.0)
const WOOD := Color(0.62, 0.43, 0.27, 0.0)
const CREAM := Color(0.96, 0.88, 0.70, 0.35)
const HAZARD := Color(1.0, 0.76, 0.2, 0.4)
const SIGN_CREAM := Color(0.945, 0.918, 0.859)
const SIGN_RED := Color(0.831, 0.294, 0.227)
const SIGN_INK := Color(0.17, 0.11, 0.08)

static var _tire: ArrayMesh
static var _parts: Dictionary = {}
static var _sign_font: FontVariation


## One corrugated sheet: `width` along `u`, `height` along `v`, ridges standing
## out along `n`. `lean` pushes the top edge along `n`.
static func sheet(
	st: SurfaceTool, origin: Vector3, u: Vector3, v: Vector3, n: Vector3,
	width: float, height: float, color: Color, lean: float = 0.0, depth: float = 0.05
) -> void:
	var ridges: int = maxi(2, roundi(width / 0.2))
	var step: float = width / ridges
	var top: Vector3 = v * height + n * lean
	for i in ridges:
		var a: Vector3 = origin + u * (i * step)
		var m: Vector3 = origin + u * ((i + 0.5) * step) + n * depth
		var b: Vector3 = origin + u * ((i + 1) * step)
		var shade: Color = color.darkened(0.06)
		IslandMeshes._tri(st, a, m, m + top, color, n)
		IslandMeshes._tri(st, a, m + top, a + top, color, n)
		IslandMeshes._tri(st, m, b, b + top, shade, n)
		IslandMeshes._tri(st, m, b + top, m + top, shade, n)


## A box turned by `yaw` around its centre.
static func box(st: SurfaceTool, center: Vector3, size: Vector3, color: Color, yaw: float = 0.0) -> void:
	if is_zero_approx(yaw):
		IslandMeshes.add_box(st, center, size, color)
		return
	var start: int = 0
	var temp := IslandMeshes.begin()
	IslandMeshes.add_box(temp, Vector3.ZERO, size, color)
	var arrays: Array = temp.commit_to_arrays()
	var basis := Basis(Vector3.UP, yaw)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i in range(start, vertices.size()):
		st.set_normal(basis * normals[i])
		st.set_color(colors[i])
		st.add_vertex(center + basis * vertices[i])


## A rod between two points.
static func rod(st: SurfaceTool, from: Vector3, to: Vector3, radius: float, color: Color, sides: int = 5) -> void:
	IslandMeshes.add_prism(st, from, to, radius, radius, sides, color, color.darkened(0.15))


## A painted sign read from local +Z: coloured frame, light board with a pin
## stripe, and `sub` in a coloured band below the title. `back` letters both sides.
static func sign_board(
	parent: Node3D, center: Vector3, size: Vector3, accent: Color, title: String, sub: String = "",
	yaw: float = 0.0, back: bool = false, face: Color = SIGN_CREAM
) -> void:
	# Alpha is the share of rusty faces: keep the lettering readable.
	accent.a = 0.0
	face.a = 0.0
	var turn := Basis(Vector3.UP, yaw)
	var rim := clampf(size.y * 0.07, 0.04, 0.3)
	var step := maxf(0.02, size.y * 0.01)
	var st := IslandMeshes.begin()
	box(st, center, size + Vector3(rim, rim, 0) * 2.0, accent, yaw)
	box(st, center, size + Vector3(0, 0, step * 2.0), face, yaw)
	var band := size.y * 0.32 if sub != "" else 0.0
	if band > 0.0:
		box(st, center + Vector3.DOWN * (size.y - band) * 0.5, Vector3(size.x, band, size.z + step * 4.0), accent, yaw)
	var field := Vector2(size.x, size.y - band)
	var middle := center + Vector3.UP * band * 0.5
	if size.y >= 1.0:
		var line := rim * 0.45
		var inner := field - Vector2.ONE * rim * 2.0
		for side: float in [-0.5, 0.5]:
			box(st, middle + Vector3.UP * inner.y * side, Vector3(inner.x, line, size.z + step * 4.0), accent, yaw)
			box(st, middle + turn.x * inner.x * side, Vector3(line, inner.y, size.z + step * 4.0), accent, yaw)
	var board := MeshInstance3D.new()
	board.mesh = st.commit()
	board.material_override = SalvageMeshes.material()
	board.visibility_range_end = maxf(700.0, size.y * 500.0)
	parent.add_child(board)
	for facing: float in ([0.0, PI] if back else [0.0]):
		var out := Basis(Vector3.UP, yaw + facing).z * (size.z * 0.5 + step * 3.0)
		sign_text(parent, "Title", title, middle + out, yaw + facing, Vector2(field.x * 0.84, field.y * 0.56), SIGN_INK)
		if sub != "":
			sign_text(parent, "Name", sub, center + Vector3.DOWN * (size.y - band) * 0.5 + out, yaw + facing,
				Vector2(size.x * 0.84, band * 0.56), SIGN_CREAM)


## Bold sign lettering, as large as fits into `fit` (metres).
static func sign_text(
	parent: Node3D, label_name: String, text: String, at: Vector3, yaw: float, fit: Vector2, color: Color
) -> Label3D:
	var label := Label3D.new()
	label.name = label_name
	label.text = text
	label.font = sign_font()
	label.font_size = 96
	label.outline_size = 0
	label.modulate = color
	# Seen from behind, double-sided text would read mirrored.
	label.double_sided = false
	var width := label.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x
	# Capitals fill about 0.72 of the font size.
	label.pixel_size = minf(fit.x / maxf(width, 1.0), fit.y / (label.font_size * 0.72))
	label.visibility_range_end = maxf(200.0, fit.y * 450.0)
	label.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	parent.add_child(label)
	return label


static func sign_font() -> Font:
	if _sign_font == null:
		_sign_font = FontVariation.new()
		_sign_font.variation_embolden = 0.9
		_sign_font.spacing_glyph = 3
	return _sign_font


## A lying car tyre, 0.26 m high, bottom at y = 0.
static func tire() -> ArrayMesh:
	if _tire != null:
		return _tire
	var st := IslandMeshes.begin()
	var outer := 0.36
	var inner := 0.19
	var half := 0.13
	var sides := 14
	for i in sides:
		var d0 := Vector3(cos(TAU * i / sides), 0, sin(TAU * i / sides))
		var d1 := Vector3(cos(TAU * (i + 1) / sides), 0, sin(TAU * (i + 1) / sides))
		var lo := Vector3.UP * 0.0
		var hi := Vector3.UP * half * 2.0
		var bulge := Vector3.UP * half
		# Outer tread with a slight bulge, inner rim and both side walls.
		for pair: Array in [[lo, bulge], [bulge, hi]]:
			var y0: Vector3 = pair[0]
			var y1: Vector3 = pair[1]
			var r0: float = outer if y0 == bulge else outer - 0.03
			var r1: float = outer if y1 == bulge else outer - 0.03
			IslandMeshes._tri(st, d0 * r0 + y0, d1 * r0 + y0, d1 * r1 + y1, RUBBER, (d0 + d1))
			IslandMeshes._tri(st, d0 * r0 + y0, d1 * r1 + y1, d0 * r1 + y1, RUBBER, (d0 + d1))
		IslandMeshes._tri(st, d0 * inner + lo, d1 * inner + lo, d1 * inner + hi, RUBBER.darkened(0.3), -(d0 + d1))
		IslandMeshes._tri(st, d0 * inner + lo, d1 * inner + hi, d0 * inner + hi, RUBBER.darkened(0.3), -(d0 + d1))
		for y: Vector3 in [lo, hi]:
			var face := Vector3.UP if y == hi else Vector3.DOWN
			var o0: Vector3 = d0 * (outer - 0.03) + y
			var o1: Vector3 = d1 * (outer - 0.03) + y
			IslandMeshes._tri(st, d0 * inner + y, o0, o1, RUBBER.lightened(0.05), face)
			IslandMeshes._tri(st, d0 * inner + y, o1, d1 * inner + y, RUBBER.lightened(0.05), face)
	_tire = st.commit()
	return _tire


## Loose junk lying on the ground (not the pickup scrap): 0 door, 1 bonnet,
## 2 wheel rim, 3 exhaust, 4 engine block, 5 bumper.
static func junk_part(variant: int) -> ArrayMesh:
	if _parts.has(variant):
		return _parts[variant]
	var st := IslandMeshes.begin()
	var paint: Color = [Color(0.72, 0.46, 0.34, 0.7), Color(0.6, 0.62, 0.66, 0.6),
		Color(0.8, 0.7, 0.5, 0.65)][variant % 3]
	match variant:
		0:
			box(st, Vector3(0, 0.05, 0), Vector3(1.1, 0.08, 0.85), paint, 0.1)
			box(st, Vector3(0.1, 0.1, 0.1), Vector3(0.6, 0.02, 0.35), GLASS, 0.1)
		1:
			box(st, Vector3(0, 0.05, 0), Vector3(1.4, 0.06, 1.15), paint)
			box(st, Vector3(0, 0.1, 0.45), Vector3(1.3, 0.06, 0.12), paint.darkened(0.2))
		2:
			IslandMeshes.add_prism(st, Vector3(0, 0, 0), Vector3(0, 0.2, 0), 0.32, 0.32, 10,
				Color(0.62, 0.6, 0.56, 0.5), IRON)
			IslandMeshes.add_prism(st, Vector3(0, 0.2, 0), Vector3(0, 0.23, 0), 0.12, 0.12, 6, IRON, IRON)
		3:
			rod(st, Vector3(-0.9, 0.07, 0), Vector3(0.5, 0.07, 0.1), 0.055, IRON)
			IslandMeshes.add_prism(st, Vector3(0.5, 0.11, 0.1), Vector3(1.05, 0.11, 0.18), 0.12, 0.12, 7, IRON, IRON)
		4:
			box(st, Vector3(0, 0.3, 0), Vector3(0.9, 0.6, 0.55), Color(0.42, 0.4, 0.38, 0.6))
			box(st, Vector3(0, 0.68, 0), Vector3(0.8, 0.16, 0.42), Color(0.55, 0.25, 0.18, 0.5))
			for i in 4:
				rod(st, Vector3(-0.3 + i * 0.2, 0.45, 0.28), Vector3(-0.3 + i * 0.2, 0.25, 0.42), 0.03, IRON)
		5:
			box(st, Vector3(0, 0.12, 0), Vector3(1.7, 0.22, 0.2), Color(0.7, 0.7, 0.7, 0.55), 0.05)
	var mesh := st.commit()
	_parts[variant] = mesh
	return mesh


## A crawler crane, boom along +Z, magnet hanging from the tip at `hook_height`.
## Returns the tip position (crane space) as metadata "tip".
static func crane(paint: Color, reach: float, tip_height: float, hook_height: float) -> ArrayMesh:
	var st := IslandMeshes.begin()
	for side: float in [-1.6, 1.6]:
		box(st, Vector3(side, 0.45, 0), Vector3(1.0, 0.9, 6.2), DARK)
		for z: float in [-2.4, -0.8, 0.8, 2.4]:
			IslandMeshes.add_prism(st, Vector3(side - 0.52, 0.45, z), Vector3(side + 0.52, 0.45, z),
				0.36, 0.36, 8, IRON, IRON)
	box(st, Vector3(0, 1.1, 0), Vector3(3.2, 0.4, 3.2), IRON)
	box(st, Vector3(0, 2.1, -0.4), Vector3(3.6, 1.6, 4.4), paint)
	box(st, Vector3(0, 2.0, -2.95), Vector3(3.4, 1.3, 0.9), paint.darkened(0.25))
	box(st, Vector3(-1.1, 3.85, 1.05), Vector3(1.5, 1.9, 1.7), paint)
	box(st, Vector3(-1.1, 4.25, 1.92), Vector3(1.25, 0.8, 0.05), GLASS)
	box(st, Vector3(-1.87, 4.25, 1.05), Vector3(0.05, 0.8, 1.25), GLASS)
	box(st, Vector3(0.9, 3.1, -1.6), Vector3(0.5, 0.6, 0.5), IRON)
	rod(st, Vector3(0.9, 3.4, -1.6), Vector3(0.9, 4.6, -1.6), 0.09, DARK)
	# Lattice boom from the pivot to the tip.
	var pivot := Vector3(0.55, 2.9, 1.7)
	var tip := Vector3(0.55, tip_height, reach)
	var along := (tip - pivot)
	var length := along.length()
	var d := along / length
	var right := Vector3.RIGHT
	var normal := d.cross(right).normalized()
	var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var at := func(t: float, corner: Vector2) -> Vector3:
		var half: float = lerpf(0.55, 0.22, t)
		return pivot + along * t + right * corner.x * half + normal * corner.y * half
	for corner: Vector2 in corners:
		rod(st, at.call(0.0, corner), at.call(1.0, corner), 0.075, paint, 4)
	var segments: int = maxi(4, int(length / 1.3))
	for s in segments:
		var t0 := float(s) / segments
		var t1 := float(s + 1) / segments
		for c in 4:
			var a: Vector2 = corners[c]
			var b: Vector2 = corners[(c + 1) % 4]
			rod(st, at.call(t0, a), at.call(t1, b), 0.04, paint.darkened(0.1), 4)
			if s % 2 == 0:
				rod(st, at.call(t1, a), at.call(t1, b), 0.035, paint.darkened(0.1), 4)
	box(st, tip + Vector3(0, 0.15, 0.1), Vector3(0.7, 0.55, 0.7), paint.darkened(0.2))
	# A-frame and the pendant lines to the tip.
	var apex := Vector3(0.55, 6.0, -1.0)
	rod(st, Vector3(-0.6, 2.9, -0.6), apex, 0.09, paint)
	rod(st, Vector3(1.7, 2.9, -0.6), apex, 0.09, paint)
	rod(st, apex, tip + Vector3(-0.15, 0.1, 0), 0.03, DARK, 4)
	rod(st, apex, tip + Vector3(0.15, 0.1, 0), 0.03, DARK, 4)
	# Hoist rope and magnet.
	var magnet := Vector3(tip.x, hook_height, tip.z)
	rod(st, tip, magnet + Vector3(0, 0.5, 0), 0.035, DARK, 4)
	IslandMeshes.add_prism(st, magnet, magnet + Vector3(0, 0.45, 0), 0.8, 0.75, 12, DARK, IRON)
	box(st, magnet + Vector3(0, 0.6, 0), Vector3(0.35, 0.3, 0.35), IRON)
	return st.commit()


## The car crusher, length along X (8 m), depth along Z (3.6 m).
static func crusher(paint: Color) -> ArrayMesh:
	var st := IslandMeshes.begin()
	box(st, Vector3(0, 0.5, 0), Vector3(8.0, 1.0, 3.6), IRON)
	for side: float in [-1.6, 1.6]:
		box(st, Vector3(-0.6, 1.75, side), Vector3(5.8, 1.5, 0.35), paint)
		sheet(st, Vector3(-3.5, 2.5, side), Vector3.RIGHT,
			Vector3(0, 0.6, signf(side) * 0.8).normalized(), Vector3(0, 0.8, -signf(side) * 0.6).normalized(),
			5.8, 1.1, paint.darkened(0.1))
	box(st, Vector3(-3.7, 1.75, 0), Vector3(0.35, 1.5, 3.2), paint.darkened(0.15))
	box(st, Vector3(3.0, 2.3, 0), Vector3(1.6, 2.6, 3.6), paint)
	box(st, Vector3(3.0, 3.75, 0), Vector3(1.9, 0.3, 3.9), paint.darkened(0.2))
	for z: float in [-0.9, 0.9]:
		IslandMeshes.add_prism(st, Vector3(3.8, 2.6, z), Vector3(3.95, 2.6, z), 0.42, 0.42, 10, IRON, IRON)
		rod(st, Vector3(1.6, 2.6, z), Vector3(2.2, 2.6, z), 0.14, Color(0.7, 0.7, 0.68, 0.2), 8)
	box(st, Vector3(-3.4, 1.65, 1.95), Vector3(0.7, 1.3, 0.35), Color(0.78, 0.6, 0.3, 0.5))
	box(st, Vector3(-3.4, 1.95, 2.13), Vector3(0.12, 0.12, 0.04), Color(0.9, 0.2, 0.12, 0.0))
	for i in 8:
		var stripe: Color = HAZARD if i % 2 == 0 else DARK
		box(st, Vector3(-3.5 + i * 1.0, 0.55, 1.815), Vector3(1.0, 0.5, 0.03), stripe)
		box(st, Vector3(-3.5 + i * 1.0, 0.55, -1.815), Vector3(1.0, 0.5, 0.03), stripe)
	return st.commit()
