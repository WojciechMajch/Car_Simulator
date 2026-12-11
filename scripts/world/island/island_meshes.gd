class_name IslandMeshes
extends RefCounted
## Chunky low-poly meshes for the island scatter, built in code so the project
## needs no imported models: grass tufts, bushes, pines, round trees, cacti, palms
## and angular rocks.
##
## Every mesh is flat-shaded and carries its colours as vertex colours (sRGB), so
## one material draws all of them and the scatter can tint each instance. Grass
## blades carry `UV.y` from 0 at the root to 1 at the tip for the wind shader.
## All sizes are in metres before the instance scale.


## A tuft of `blades` thin blades leaning out from a small ring.
static func grass_tuft(seed_value: int = 1, blades: int = 9) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := _begin()

	for index in blades:
		var angle := TAU * float(index) / float(blades) + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var side := Vector3(-out.z, 0.0, out.x)
		var root := out * rng.randf_range(0.0, 0.16)
		var height := rng.randf_range(0.42, 0.78)
		var lean := rng.randf_range(0.12, 0.32)
		var half_width := rng.randf_range(0.035, 0.055)
		var tip := root + out * lean + Vector3.UP * height
		var a := root - side * half_width
		var b := root + side * half_width
		# Grass is lit as if it faced the sky, which keeps a tuft one soft colour
		# instead of a spray of light and dark blades.
		st.set_normal(Vector3.UP)
		st.set_color(Color.WHITE)
		st.set_uv(Vector2(0.0, 0.0))
		st.add_vertex(a)
		st.set_uv(Vector2(1.0, 0.0))
		st.add_vertex(b)
		st.set_uv(Vector2(0.5, 1.0))
		st.add_vertex(tip)

	return st.commit()


## A low, lumpy bush of three blobs. Vertex colour is a light grey gradient, so
## the instance colour decides the foliage colour.
static func bush(seed_value: int = 2) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := _begin()
	var shade := [Color(0.72, 0.72, 0.72), Color(1.0, 1.0, 1.0)]
	_blob(st, rng, Vector3(0.0, 0.42, 0.0), Vector3(0.7, 0.52, 0.7), 0.16, shade)
	_blob(st, rng, Vector3(0.42, 0.34, 0.18), Vector3(0.45, 0.38, 0.45), 0.16, shade)
	_blob(st, rng, Vector3(-0.36, 0.3, -0.26), Vector3(0.5, 0.4, 0.5), 0.16, shade)

	return st.commit()


## A pine: short trunk and three stacked cones.
static func pine(seed_value: int = 3) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := _begin()
	var bark := Color(0.46, 0.3, 0.2)
	_prism(st, Vector3.ZERO, Vector3(0.0, 1.5, 0.0), 0.22, 0.16, 6, bark, bark.darkened(0.15))

	var greens := [Color(0.18, 0.4, 0.24), Color(0.22, 0.47, 0.26), Color(0.27, 0.53, 0.29)]
	for tier in 3:
		var base_y := 1.0 + float(tier) * 1.2
		var radius := 1.75 - float(tier) * 0.45
		var height := 2.3 - float(tier) * 0.3
		var color: Color = greens[tier]
		var twist := rng.randf_range(0.0, TAU)
		_cone(st, Vector3(0.0, base_y, 0.0), radius, height, 7, color, color.darkened(0.3), twist)

	return st.commit()


## A round broadleaf tree: trunk and a crown of three blobs.
static func round_tree(seed_value: int = 4) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := _begin()
	var bark := Color(0.5, 0.34, 0.24)
	_prism(st, Vector3.ZERO, Vector3(0.0, 2.4, 0.0), 0.26, 0.18, 6, bark, bark.darkened(0.15))
	_prism(st, Vector3(0.0, 1.7, 0.0), Vector3(0.7, 2.5, 0.2), 0.12, 0.08, 5, bark, bark)

	var leaf := [Color(0.34, 0.54, 0.22), Color(0.56, 0.76, 0.32)]
	_blob(st, rng, Vector3(0.0, 3.2, 0.0), Vector3(1.75, 1.4, 1.75), 0.14, leaf)
	_blob(st, rng, Vector3(0.95, 2.8, 0.4), Vector3(1.1, 0.95, 1.1), 0.14, leaf)
	_blob(st, rng, Vector3(-0.85, 2.9, -0.5), Vector3(1.2, 1.0, 1.2), 0.14, leaf)

	return st.commit()


## A saguaro-style cactus: a column with two arms.
static func cactus(_seed_value: int = 5) -> ArrayMesh:
	var st := _begin()
	var green := Color(0.36, 0.6, 0.34)
	var dark := Color(0.26, 0.46, 0.26)
	_prism(st, Vector3.ZERO, Vector3(0.0, 2.6, 0.0), 0.3, 0.28, 8, green, dark)
	_cone(st, Vector3(0.0, 2.6, 0.0), 0.28, 0.25, 8, green, green, 0.0)

	_prism(st, Vector3(0.2, 1.1, 0.0), Vector3(0.72, 1.15, 0.0), 0.17, 0.17, 6, green, dark)
	_prism(st, Vector3(0.72, 1.0, 0.0), Vector3(0.72, 1.95, 0.0), 0.18, 0.16, 6, green, dark)
	_cone(st, Vector3(0.72, 1.95, 0.0), 0.16, 0.14, 6, green, green, 0.0)

	_prism(st, Vector3(-0.2, 1.5, 0.0), Vector3(-0.62, 1.55, 0.05), 0.15, 0.15, 6, green, dark)
	_prism(st, Vector3(-0.62, 1.42, 0.05), Vector3(-0.62, 2.15, 0.05), 0.16, 0.14, 6, green, dark)
	_cone(st, Vector3(-0.62, 2.15, 0.05), 0.14, 0.12, 6, green, green, 0.0)

	return st.commit()


## A leaning palm: a ringed trunk and drooping fronds.
static func palm(seed_value: int = 6) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := _begin()

	var segments := 6
	var height := 5.6
	var lean := 1.3
	var previous := Vector3.ZERO
	for index in segments:
		var t := float(index + 1) / float(segments)
		var point := Vector3(lean * t * t, height * t, 0.0)
		var color := Color(0.64, 0.5, 0.34) if index % 2 == 0 else Color(0.56, 0.43, 0.3)
		var r0 := lerpf(0.25, 0.15, float(index) / float(segments))
		var r1 := lerpf(0.25, 0.15, t)
		_prism(st, previous, point, r0, r1, 6, color, color.darkened(0.1))
		previous = point

	var top := previous
	var leaf := Color(0.32, 0.6, 0.26)
	var fronds := 7
	for index in fronds:
		var angle := TAU * float(index) / float(fronds) + rng.randf_range(-0.2, 0.2)
		var dir := Vector3(cos(angle), 0.0, sin(angle))
		var side := Vector3(-dir.z, 0.0, dir.x)
		var length := rng.randf_range(2.4, 3.0)
		var widths := [0.12, 0.42, 0.36, 0.0]
		var spine: Array[Vector3] = []
		for k in 4:
			var s := float(k) / 3.0
			spine.append(top + dir * (length * s) + Vector3.UP * (0.55 * s - 1.25 * s * s))
		for k in 3:
			var a: Vector3 = spine[k] - side * float(widths[k])
			var b: Vector3 = spine[k] + side * float(widths[k])
			var c: Vector3 = spine[k + 1] - side * float(widths[k + 1])
			var d: Vector3 = spine[k + 1] + side * float(widths[k + 1])
			var fold := Vector3.UP * 0.08
			var mid_a := spine[k] + fold
			var mid_c := spine[k + 1] + fold
			var shade := leaf.darkened(0.12 * float(k))
			_tri(st, a, mid_a, c, shade, Vector3.UP)
			_tri(st, mid_a, mid_c, c, shade, Vector3.UP)
			_tri(st, mid_a, b, mid_c, shade, Vector3.UP)
			_tri(st, b, d, mid_c, shade, Vector3.UP)
	_blob(st, rng, top + Vector3(0.0, -0.15, 0.0), Vector3(0.32, 0.25, 0.32), 0.1,
		[Color(0.42, 0.3, 0.2), Color(0.5, 0.36, 0.22)])

	return st.commit()


## A small cluster of flowers: thin green stems with a coloured four-petal head.
## Like the grass, `UV.y` runs from 0 at the root to 1 at the head, so the grass
## shader can sway and fade it; the petal colour is in the vertex colours.
static func flower_cluster(seed_value: int, petal: Color, stems: int = 5) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := _begin()
	var stem_color := Color(0.4, 0.62, 0.3)

	for index in stems:
		var angle := rng.randf_range(0.0, TAU)
		var root := Vector3(cos(angle), 0.0, sin(angle)) * rng.randf_range(0.0, 0.35)
		var height := rng.randf_range(0.35, 0.6)
		var lean := Vector3(rng.randf_range(-0.06, 0.06), 0.0, rng.randf_range(-0.06, 0.06))
		var head := root + lean + Vector3.UP * height
		var side := Vector3(cos(angle + PI * 0.5), 0.0, sin(angle + PI * 0.5)) * 0.02
		st.set_normal(Vector3.UP)
		st.set_color(stem_color)
		st.set_uv(Vector2(0.0, 0.0))
		st.add_vertex(root - side)
		st.set_uv(Vector2(1.0, 0.0))
		st.add_vertex(root + side)
		st.set_uv(Vector2(0.5, 0.9))
		st.add_vertex(head)

		var size := rng.randf_range(0.1, 0.15)
		var spin := rng.randf_range(0.0, TAU)
		var tint := petal.lightened(rng.randf_range(0.0, 0.15))
		for k in 4:
			var a0 := spin + TAU * float(k) / 4.0
			var tip := head + Vector3(cos(a0), 0.15, sin(a0)) * size * 1.6
			var left := head + Vector3(cos(a0 - 0.5), 0.05, sin(a0 - 0.5)) * size
			var right := head + Vector3(cos(a0 + 0.5), 0.05, sin(a0 + 0.5)) * size
			st.set_color(tint)
			st.set_uv(Vector2(0.5, 1.0))
			st.add_vertex(head + Vector3.UP * 0.01)
			st.add_vertex(left)
			st.add_vertex(tip)
			st.add_vertex(head + Vector3.UP * 0.01)
			st.add_vertex(tip)
			st.add_vertex(right)

	return st.commit()


## A cut tree stump with a pale top.
static func stump(seed_value: int = 7) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := _begin()
	var bark := Color(0.46, 0.32, 0.22)
	var wood := Color(0.86, 0.72, 0.5)
	var height := rng.randf_range(0.45, 0.7)
	_prism(st, Vector3(0.0, -0.1, 0.0), Vector3(0.0, height, 0.0), 0.42, 0.34, 8, bark, bark.darkened(0.2))
	_cone(st, Vector3(0.0, height, 0.0), 0.34, 0.03, 8, wood, wood.darkened(0.1), 0.0)
	for index in 3:
		var angle := TAU * float(index) / 3.0 + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		_prism(st, out * 0.25 + Vector3.UP * 0.12, out * 0.62 - Vector3.UP * 0.05, 0.12, 0.06, 5, bark, bark.darkened(0.2))

	return st.commit()


## A fallen log lying along X, with pale cut ends and a stub of a branch.
static func fallen_log(seed_value: int = 8) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := _begin()
	var bark := Color(0.44, 0.31, 0.22)
	var wood := Color(0.84, 0.7, 0.5)
	var length := rng.randf_range(3.2, 4.6)
	var radius := rng.randf_range(0.22, 0.3)
	var a := Vector3(-length * 0.5, radius * 0.8, 0.0)
	var b := Vector3(length * 0.5, radius * 0.75, rng.randf_range(-0.15, 0.15))
	_prism(st, a, b, radius, radius * 0.85, 7, bark, bark.darkened(0.2))
	# The prism's caps take the bark colour; a thin pale disc over each end.
	_prism(st, a - (b - a).normalized() * 0.02, a, radius * 0.9, radius * 0.9, 7, wood, wood)
	_prism(st, b, b + (b - a).normalized() * 0.02, radius * 0.78, radius * 0.78, 7, wood, wood)
	var mid := a.lerp(b, 0.35)
	_prism(st, mid, mid + Vector3(0.1, 0.55, 0.35), 0.09, 0.05, 5, bark, bark.darkened(0.2))

	return st.commit()


## An angular rock: a jittered icosahedron with the given radii. `jitter` is the
## fraction each corner may move in or out; `max_scale` keeps the rock inside a
## bounding ellipsoid of `radius` (used to keep a boulder inside its collider).
static func rock(
	seed_value: int,
	radius: Vector3,
	jitter: float = 0.22,
	max_scale: float = 1.0
) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := _begin()
	var colors := [Color(0.7, 0.7, 0.72), Color(1.0, 1.0, 1.0)]
	_blob(st, rng, Vector3.ZERO, radius, jitter, colors, max_scale)

	return st.commit()


# --- public building blocks, for the landmarks ------------------------------


static func begin() -> SurfaceTool:
	return _begin()


static func add_prism(
	st: SurfaceTool, from: Vector3, to: Vector3, radius_from: float, radius_to: float,
	sides: int, color: Color, color_low: Color
) -> void:
	_prism(st, from, to, radius_from, radius_to, sides, color, color_low)


static func add_cone(
	st: SurfaceTool, base: Vector3, radius: float, height: float, sides: int,
	color: Color, color_low: Color
) -> void:
	_cone(st, base, radius, height, sides, color, color_low, 0.0)


static func add_blob(
	st: SurfaceTool, rng: RandomNumberGenerator, center: Vector3, radius: Vector3,
	jitter: float, bottom: Color, top: Color
) -> void:
	_blob(st, rng, center, radius, jitter, [bottom, top])


## An axis-aligned box around `center`, flat-shaded.
static func add_box(st: SurfaceTool, center: Vector3, size: Vector3, color: Color) -> void:
	var h := size * 0.5
	var c := [
		center + Vector3(-h.x, -h.y, -h.z), center + Vector3(h.x, -h.y, -h.z),
		center + Vector3(h.x, -h.y, h.z), center + Vector3(-h.x, -h.y, h.z),
		center + Vector3(-h.x, h.y, -h.z), center + Vector3(h.x, h.y, -h.z),
		center + Vector3(h.x, h.y, h.z), center + Vector3(-h.x, h.y, h.z),
	]
	var quads := [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [3, 2, 6, 7], [0, 3, 7, 4], [1, 2, 6, 5]]
	for q: Array in quads:
		var a: Vector3 = c[q[0]]
		var b: Vector3 = c[q[1]]
		var d: Vector3 = c[q[2]]
		var e: Vector3 = c[q[3]]
		var shade := color.darkened(0.12) if (a.y + b.y + d.y + e.y) * 0.25 < center.y else color
		_tri(st, a, b, d, shade, center, true)
		_tri(st, a, d, e, shade, center, true)


# --- building blocks -------------------------------------------------------


static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


## One flat-shaded triangle. Its winding is fixed so the face points away from
## `outward` (a direction, or the centre to face away from when `from_center`).
static func _tri(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	color: Color,
	outward: Vector3,
	from_center: bool = false
) -> void:
	var normal := (c - a).cross(b - a)
	if normal.length_squared() < 0.0000001:
		return
	normal = normal.normalized()
	var away := ((a + b + c) / 3.0 - outward) if from_center else outward
	if normal.dot(away) < 0.0:
		var swap := b
		b = c
		c = swap
		normal = -normal

	st.set_normal(normal)
	st.set_color(color)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


## A jittered icosahedron centred on `center`. `colors` is `[bottom, top]`.
static func _blob(
	st: SurfaceTool,
	rng: RandomNumberGenerator,
	center: Vector3,
	radius: Vector3,
	jitter: float,
	colors: Array,
	max_scale: float = 2.0
) -> void:
	var t := (1.0 + sqrt(5.0)) * 0.5
	var base := [
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1),
	]
	var faces := [
		[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11],
		[1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
		[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1],
	]
	var points: Array[Vector3] = []
	for corner: Vector3 in base:
		var scale := minf(1.0 + rng.randf_range(-jitter, jitter), max_scale)
		var unit := corner.normalized() * scale
		points.append(center + unit * radius)

	var bottom: Color = colors[0]
	var top: Color = colors[1]
	for face: Array in faces:
		var a: Vector3 = points[face[0]]
		var b: Vector3 = points[face[1]]
		var c: Vector3 = points[face[2]]
		var height := ((a + b + c) / 3.0 - center).y / maxf(radius.y, 0.001)
		var color := bottom.lerp(top, clampf(height * 0.5 + 0.5, 0.0, 1.0))
		_tri(st, a, b, c, color, center, true)


## A capped prism (or frustum) from `from` to `to`.
static func _prism(
	st: SurfaceTool,
	from: Vector3,
	to: Vector3,
	radius_from: float,
	radius_to: float,
	sides: int,
	color: Color,
	color_low: Color
) -> void:
	var axis := (to - from).normalized()
	var helper := Vector3.FORWARD if absf(axis.dot(Vector3.UP)) > 0.9 else Vector3.UP
	var u := axis.cross(helper).normalized()
	var v := axis.cross(u).normalized()

	for index in sides:
		var a0 := TAU * float(index) / float(sides)
		var a1 := TAU * float(index + 1) / float(sides)
		var d0 := u * cos(a0) + v * sin(a0)
		var d1 := u * cos(a1) + v * sin(a1)
		var p0 := from + d0 * radius_from
		var p1 := from + d1 * radius_from
		var q0 := to + d0 * radius_to
		var q1 := to + d1 * radius_to
		var out := (d0 + d1).normalized()
		_tri(st, p0, q0, p1, color_low, out)
		_tri(st, p1, q0, q1, color, out)
		_tri(st, to, q0, q1, color, axis)
		_tri(st, from, p0, p1, color_low, -axis)


## A cone standing on `base`, with a bottom cap.
static func _cone(
	st: SurfaceTool,
	base: Vector3,
	radius: float,
	height: float,
	sides: int,
	color: Color,
	color_low: Color,
	twist: float
) -> void:
	var apex := base + Vector3.UP * height
	for index in sides:
		var a0 := twist + TAU * float(index) / float(sides)
		var a1 := twist + TAU * float(index + 1) / float(sides)
		var p0 := base + Vector3(cos(a0), 0.0, sin(a0)) * radius
		var p1 := base + Vector3(cos(a1), 0.0, sin(a1)) * radius
		var out := Vector3(cos((a0 + a1) * 0.5), 0.35, sin((a0 + a1) * 0.5))
		# The rim carries the darker colour, the apex the lighter one: a cheap
		# stand-in for the self-shadow under each tier of a pine.
		_tri_colors(st, p0, apex, p1, [color_low, color, color_low], out)
		_tri(st, base, p0, p1, color_low.darkened(0.2), Vector3.DOWN)


## A flat-shaded triangle with one colour per corner.
static func _tri_colors(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	colors: Array,
	outward: Vector3
) -> void:
	var normal := (c - a).cross(b - a)
	if normal.length_squared() < 0.0000001:
		return
	normal = normal.normalized()
	var ca: Color = colors[0]
	var cb: Color = colors[1]
	var cc: Color = colors[2]
	if normal.dot(outward) < 0.0:
		var swap := b
		b = c
		c = swap
		var swap_color := cb
		cb = cc
		cc = swap_color
		normal = -normal

	st.set_normal(normal)
	st.set_color(ca)
	st.add_vertex(a)
	st.set_color(cb)
	st.add_vertex(b)
	st.set_color(cc)
	st.add_vertex(c)
