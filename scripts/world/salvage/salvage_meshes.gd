@tool
class_name SalvageMeshes
extends RefCounted

const RUST := Color(0.48, 0.25, 0.14, 0.94)
const IRON := Color(0.19, 0.15, 0.12, 0.77)
const RUBBER := Color(0.115, 0.105, 0.093, 0.0)
const INTERIOR := Color(0.15, 0.112, 0.086, 0.0)
const RIM := Color(0.37, 0.30, 0.24, 0.72)
static var _material: ShaderMaterial
static var _scrap_meshes: Dictionary = {}
static var _wreck_meshes: Dictionary = {}


## The shared low-poly material with rust faces from vertex alpha
## (docs/ART_STYLE.md), for wrecks, scrap and sheet metal.
static func material() -> ShaderMaterial:
	if _material == null:
		_material = IslandMaterials.load_or(IslandMaterials.LOWPOLY_RUST, ShaderMaterial.new()) as ShaderMaterial
	return _material


static func scrap(variant: int) -> ArrayMesh:
	if _scrap_meshes.has(variant):
		return _scrap_meshes[variant]
	var st := IslandMeshes.begin()
	match variant:
		0, 3:
			var paint := Color(0.47, 0.42, 0.33, 0.69) if variant == 0 else Color(0.41, 0.31, 0.25, 0.55)
			var kink := Vector3(0.025, 0.09, 0.02)
			var border := PackedVector3Array([
				Vector3(-0.4, 0.03, -0.19), Vector3(-0.12, 0.04, -0.31), Vector3(0.34, 0.18, -0.23),
				Vector3(0.40, 0.12, 0.08), Vector3(0.14, 0.04, 0.28), Vector3(-0.17, 0.04, 0.23),
				Vector3(-0.15, 0.07, 0.14), Vector3(-0.39, 0.055, 0.17)
			])
			for i in border.size():
				var a: Vector3 = border[i]
				var b: Vector3 = border[(i + 1) % border.size()]
				IslandMeshes._tri(st, kink, a, b, paint.darkened(float(i % 3) * 0.09), Vector3.UP)
				_quad(st, a, b, b - Vector3.UP * 0.015, a - Vector3.UP * 0.015, RUST, Vector3.ZERO)
			if variant == 3:
				_rod(st, Vector3(-0.26, 0.07, 0.13), Vector3(0.24, 0.16, -0.12), 0.026, IRON)
		1, 4:
			_ring(st, Vector3(0, 0.025, 0), Vector3(0, 0.09, 0), 0.28, 0.10, 20, RIM, 5)
			for i in range(5, 20, 2):
				var point := Vector3(cos(TAU * i / 20.0), 0, sin(TAU * i / 20.0))
				_rod(st, point * 0.25 + Vector3.UP * 0.054, point * 0.36 + Vector3.UP * 0.059, 0.043, IRON)
			if variant == 4:
				_ring(st, Vector3(0.22, 0.045, 0.16), Vector3(0.24, 0.164, 0.17), 0.18, 0.09, 12, RUST)
		2, 5:
			_ring(st, Vector3(-0.29, 0.12, -0.13), Vector3(0.28, 0.14, 0.14), 0.108, 0.083, 13, RUST)
			_ring(st, Vector3(-0.25, 0.12, -0.115), Vector3(-0.19, 0.12, -0.08), 0.124, 0.087, 13, RIM)
			if variant == 5:
				_ring(st, Vector3(-0.22, 0.07, 0.27), Vector3(0.27, 0.09, -0.14), 0.07, 0.053, 11, IRON)
	var mesh := st.commit()
	_scrap_meshes[variant] = mesh
	return mesh


static func wreck(profile: int, damage: int, swatch: int) -> ArrayMesh:
	var key := Vector3i(profile, damage, swatch)
	if _wreck_meshes.has(key):
		return _wreck_meshes[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 733 + 213 * profile + 53 * damage
	var paint := [Color("#8eaaa0"), Color("#b09b72"), Color("#965a49"), Color("#777d94"),
		Color("#9b9b80"), Color("#62797c")][swatch] as Color
	paint.a = 0.61
	var st := IslandMeshes.begin()
	var length: float = [2.28, 2.45, 2.08][profile]
	var roof: float = [1.50, 1.58, 1.39][profile]
	var rear_post: float = [-1.25, -0.51, -1.32][profile]
	var half_width: float = [0.94, 1.01, 0.87][profile]
	var wheelbase: float = length * 0.65
	var panel: Color = paint.darkened(0.14)
	var tail: float = -length + 0.1
	var nose: float = length - 0.09
	var firewall: float = 0.89
	var ripped_side: float = -1.0 if damage % 2 == 0 else 1.0

	IslandMeshes.add_box(st, Vector3(0, 0.47, 0), Vector3(half_width * 1.46, 0.19, length * 1.86), IRON)
	for side: float in [-1, 1]:
		var sections := PackedFloat32Array([tail, -wheelbase - 0.39, -wheelbase - 0.25,
			-wheelbase, -wheelbase + 0.25, -wheelbase + 0.39, -0.65, 0.20, 0.72,
			wheelbase - 0.39, wheelbase - 0.25, wheelbase, wheelbase + 0.25, wheelbase + 0.39, nose])
		var prev_bottom: Vector3
		var prev_top: Vector3
		for i in sections.size():
			var z: float = sections[i]
			var taper: float = smoothstep(length * 0.78, length, absf(z))
			var width: float = half_width - taper * 0.14 + rng.randf_range(-0.045, 0.015)
			var arch: float = sqrt(maxf(0.0, 0.40 ** 2 - (absf(z) - wheelbase) ** 2))
			var dent: float = 0.13 if side == ripped_side and i in [3, 5, 8, 11] else 0.0
			var lower := Vector3(side * (width - dent), 0.35 + arch, z)
			var upper := Vector3(side * (width - 0.04 - dent * 0.6), 0.94 - taper * 0.13
				+ rng.randf_range(-0.045, 0.027), z)
			if profile == 1 and z < -0.85:
				upper.y -= 0.11
			if i > 0 and not (i == 8 and side == ripped_side and damage != 1):
				_quad(st, prev_bottom, lower, upper, prev_top, panel, Vector3.RIGHT * side)
				_rod(st, prev_top, upper, 0.018, RUST)
			prev_bottom = lower
			prev_top = upper

		# Splayed pillars and rails leave real holes through the cabin.
		var a := Vector3(side * (half_width - 0.12), 0.92, firewall)
		var b := Vector3(side * (half_width - 0.23), roof, 0.47)
		var c := Vector3(side * (half_width - 0.26), roof - 0.04, rear_post)
		var d := Vector3(side * (half_width - 0.13), 0.93, rear_post - 0.40)
		_rod(st, a, b, 0.045, panel)
		_rod(st, c, d, 0.052, RUST)
		_rod(st, b, c, 0.043, panel)
		if side != ripped_side:
			_rod(st, b.lerp(c, 0.49), a.lerp(d, 0.52), 0.025, IRON)
		_rotted_wheel(st, Vector3(side * (half_width - 0.06), 0.31, wheelbase),
			side, damage == 1 and side < 0, damage == 0 and side > 0)
		_rotted_wheel(st, Vector3(side * (half_width - 0.06), 0.31, -wheelbase),
			side, damage == 2 and side > 0, side == ripped_side)
		IslandMeshes.add_box(st, Vector3(side * 0.36, 0.67, -0.17), Vector3(0.43, 0.25, 0.45), INTERIOR)
		_rod(st, Vector3(side * 0.35, 0.57, -0.42), Vector3(side * 0.35, 0.98, -0.52), 0.15, INTERIOR)

	var top_width: float = half_width - 0.245
	var ridge := Vector3(0.11, roof + 0.046, -0.19)
	var top := PackedVector3Array([Vector3(-top_width, roof, 0.47), Vector3(top_width, roof, 0.47),
		Vector3(top_width, roof - 0.04, rear_post), Vector3(-top_width, roof - 0.04, rear_post)])
	for i in top.size():
		if damage == 2 and i == 2:
			continue
		IslandMeshes._tri(st, top[i], ridge, top[(i + 1) % top.size()], paint, Vector3.UP)
	_rod(st, top[0], top[1], 0.04, RUST)
	_rod(st, top[2], top[3], 0.041, RUST)
	if profile == 1:
		_deck(st, half_width - 0.11, 0.57, tail, rear_post - 0.32, IRON, -0.04)
		for slat: int in range(-4, 5):
			var x: float = slat * 0.17
			_rod(st, Vector3(x, 0.58, tail), Vector3(x, 0.59, rear_post - 0.34), 0.014, RIM)
	else:
		_deck(st, 0.79, 0.92, tail, rear_post - 0.36, paint.darkened(0.12), -0.08)
	if damage != 1:
		_deck(st, half_width - 0.10, 0.90, firewall, nose, paint, 0.11 if damage == 2 else -0.09)
	else:
		IslandMeshes.add_box(st, Vector3(0, 0.69, 1.46), Vector3(0.61, 0.32, 0.74), IRON)
		for y: float in [0.72, 0.83, 0.91]:
			_rod(st, Vector3(-0.29, y, 1.18), Vector3(0.26, y, 1.18), 0.028, RIM)

	for end: float in [-1, 1]:
		var z: float = (nose if end > 0 else -tail) * end
		_quad(st, Vector3(-0.74, 0.40, z), Vector3(0.74, 0.40, z),
			Vector3(0.74, 0.82, z), Vector3(-0.74, 0.82, z), IRON, Vector3.BACK * end)
		_rod(st, Vector3(-0.81, 0.46, z + 0.08 * end), Vector3(0.71, 0.40, z + 0.16 * end), 0.06, RIM)
		for side: float in [-1, 1]:
			var lamp := Color(0.37, 0.27, 0.15, 0.0) if end > 0 else Color(0.29, 0.085, 0.062, 0.0)
			IslandMeshes.add_box(st, Vector3(side * 0.64, 0.72, z + end * 0.018), Vector3(0.24, 0.11, 0.06),
				lamp if side != ripped_side else INTERIOR)
		if end > 0:
			for y: float in [0.54, 0.59, 0.64, 0.69, 0.74]:
				_rod(st, Vector3(-0.43, y, z + 0.03), Vector3(0.43, y - 0.014, z + 0.03), 0.012, RIM)
	var mesh := st.commit()
	_wreck_meshes[key] = mesh
	return mesh


static func _deck(st: SurfaceTool, width: float, y: float, start: float, finish: float, paint: Color, dent: float) -> void:
	var a := Vector3(-width, y, start)
	var b := Vector3(width, y - 0.015, start)
	var c := Vector3(width * 0.89, y - 0.09, finish)
	var d := Vector3(-width * 0.89, y - 0.085, finish)
	var buckle := Vector3(0.21, y + dent, lerpf(start, finish, 0.51))
	for pair: Array in [[a, b], [b, c], [c, d], [d, a]]:
		IslandMeshes._tri(st, pair[0], buckle, pair[1], paint, Vector3.UP)
		_rod(st, pair[0], pair[1], 0.017, RUST)


static func _rotted_wheel(st: SurfaceTool, hub: Vector3, side: float, missing: bool, flat: bool) -> void:
	if not missing:
		var wheel := IslandMeshes.begin()
		_ring(wheel, hub - Vector3.RIGHT * 0.13, hub + Vector3.RIGHT * 0.135, 0.33, 0.19, 14, RUBBER)
		var points: Array = wheel.commit_to_arrays()
		for i in points[Mesh.ARRAY_VERTEX].size():
			var vertex: Vector3 = points[Mesh.ARRAY_VERTEX][i]
			vertex.y = maxf(vertex.y, 0.065 if flat else 0.004)
			if flat and vertex.y < 0.09:
				vertex.x += side * 0.05
			st.set_normal(points[Mesh.ARRAY_NORMAL][i])
			st.set_color(RUBBER)
			st.add_vertex(vertex)
	_rod(st, hub, hub + Vector3.RIGHT * side * 0.151, 0.19 if not missing else 0.125, RIM)
	for i in 5:
		var angle: float = TAU * i / 5.0
		var from := hub + Vector3(side * 0.155, 0.092 * cos(angle), 0.092 * sin(angle))
		_rod(st, from, from + Vector3.RIGHT * side * 0.015, 0.018, IRON)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color, out: Vector3) -> void:
	IslandMeshes._tri(st, a, b, c, tint, out)
	IslandMeshes._tri(st, a, c, d, tint, out)


static func _rod(st: SurfaceTool, a: Vector3, b: Vector3, radius: float, tint: Color) -> void:
	IslandMeshes._prism(st, a, b, radius, radius, 6, tint, tint.darkened(0.15))


static func _ring(
	st: SurfaceTool, a: Vector3, b: Vector3, outer: float, inner: float, sides: int, tint: Color, gap: int = 0
) -> void:
	var axis: Vector3 = (b - a).normalized()
	var ref: Vector3 = Vector3.RIGHT if absf(axis.y) > 0.9 else Vector3.UP
	var x: Vector3 = axis.cross(ref).normalized()
	var y: Vector3 = axis.cross(x)
	for i in range(gap, sides):
		var angle: float = TAU * i / sides
		var next: float = TAU * (i + 1) / sides
		var u: Vector3 = x * cos(angle) + y * sin(angle)
		var v: Vector3 = x * cos(next) + y * sin(next)
		var face: Vector3 = (u + v).normalized()
		_quad(st, a + u * outer, a + v * outer, b + v * outer, b + u * outer, tint, face)
		_quad(st, a + u * inner, a + v * inner, b + v * inner, b + u * inner, tint, -face)
		_quad(st, a + u * outer, a + v * outer, a + v * inner, a + u * inner, tint, -axis)
		_quad(st, b + u * outer, b + v * outer, b + v * inner, b + u * inner, tint, axis)
	if gap > 0:
		for i in [0, gap]:
			var angle: float = TAU * i / sides
			var u: Vector3 = x * cos(angle) + y * sin(angle)
			_quad(st, a + u * inner, a + u * outer, b + u * outer, b + u * inner, tint, Vector3.ZERO)
