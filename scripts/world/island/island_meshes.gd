class_name IslandMeshes
extends RefCounted
## Chunky low-poly meshes for the island scatter, built in code so the project
## needs no imported models: dry grass tufts, thorn bushes, cacti, dead trees,
## Joshua trees, tumbleweeds, dead wood and angular rocks.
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


## Dusty cactus colours: a muted, sun-bleached sage, never a fresh green.
const CACTUS_LIGHT := Color(0.6, 0.62, 0.44)
const CACTUS_DARK := Color(0.44, 0.47, 0.34)


## A saguaro: a ribbed column with two raised arms.
static func cactus(_seed_value: int = 5) -> ArrayMesh:
	var st := _begin()
	var light := CACTUS_LIGHT
	var dark := CACTUS_DARK
	_prism(st, Vector3.ZERO, Vector3(0.0, 2.6, 0.0), 0.3, 0.28, 8, light, dark)
	_cone(st, Vector3(0.0, 2.6, 0.0), 0.28, 0.25, 8, light, light, 0.0)

	_prism(st, Vector3(0.2, 1.1, 0.0), Vector3(0.72, 1.15, 0.0), 0.17, 0.17, 6, light, dark)
	_prism(st, Vector3(0.72, 1.0, 0.0), Vector3(0.72, 1.95, 0.0), 0.18, 0.16, 6, light, dark)
	_cone(st, Vector3(0.72, 1.95, 0.0), 0.16, 0.14, 6, light, light, 0.0)

	_prism(st, Vector3(-0.2, 1.5, 0.0), Vector3(-0.62, 1.55, 0.05), 0.15, 0.15, 6, light, dark)
	_prism(st, Vector3(-0.62, 1.42, 0.05), Vector3(-0.62, 2.15, 0.05), 0.16, 0.14, 6, light, dark)
	_cone(st, Vector3(-0.62, 2.15, 0.05), 0.14, 0.12, 6, light, light, 0.0)

	return st.commit()


## A barrel cactus: a squat ribbed drum with a ring of dry blossoms on top.
static func barrel_cactus(seed_value: int = 9) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := _begin()
	_prism(st, Vector3(0.0, -0.05, 0.0), Vector3(0.0, 0.42, 0.0), 0.3, 0.33, 12, CACTUS_LIGHT, CACTUS_DARK)
	_cone(st, Vector3(0.0, 0.42, 0.0), 0.33, 0.16, 12, CACTUS_LIGHT, CACTUS_LIGHT.darkened(0.05), 0.0)
	var blossom := Color(0.92, 0.62, 0.3)
	for index in 6:
		var angle := TAU * float(index) / 6.0 + rng.randf_range(-0.2, 0.2)
		var at := Vector3(cos(angle) * 0.13, 0.55, sin(angle) * 0.13)
		_cone(st, at, 0.05, 0.07, 4, blossom, blossom.darkened(0.15), angle)

	return st.commit()


## A prickly pear: a pile of flat oval paddles growing out of each other.
static func prickly_pear(seed_value: int = 10) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := _begin()
	var shade := [CACTUS_DARK, CACTUS_LIGHT]
	var tips: Array[Vector3] = [Vector3(0.0, 0.0, 0.0)]
	for index in 7:
		var parent: Vector3 = tips[rng.randi_range(0, tips.size() - 1)] if index > 0 else tips[0]
		var angle := rng.randf_range(0.0, TAU)
		var lean := rng.randf_range(-0.5, 0.5)
		var up := Vector3(sin(lean) * cos(angle), cos(lean), sin(lean) * sin(angle)).normalized()
		var center := parent + up * 0.28
		var radius := Vector3(0.24, 0.3, 0.06)
		# A paddle is a flattened blob turned to face a random way.
		var paddle := _begin()
		_blob(paddle, rng, Vector3.ZERO, radius, 0.08, shade)
		var arrays := paddle.commit_to_arrays()
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var turn := Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT, lean)
		for k in vertices.size():
			st.set_color(colors[k])
			st.set_normal(turn * normals[k])
			st.add_vertex(center + turn * vertices[k])
		tips.append(center + turn * Vector3(0.0, 0.26, 0.0))

	return st.commit()


## A dry thorn bush: a fan of thin grey-brown twigs from one root, each with a
## couple of side spurs and a few dead leaf clumps.
static func thorn_bush(seed_value: int = 2) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := _begin()
	var twig := Color(0.56, 0.46, 0.36)
	var twig_dark := Color(0.42, 0.34, 0.27)
	var leaf := [Color(0.62, 0.5, 0.34), Color(0.78, 0.66, 0.46)]
	for index in 14:
		var angle := rng.randf_range(0.0, TAU)
		var lean := rng.randf_range(0.35, 1.1)
		var length := rng.randf_range(0.75, 1.35)
		var direction := Vector3(sin(lean) * cos(angle), cos(lean), sin(lean) * sin(angle))
		var root := Vector3(rng.randf_range(-0.08, 0.08), -0.05, rng.randf_range(-0.08, 0.08))
		var tip := root + direction * length
		_prism(st, root, tip, 0.045, 0.01, 3, twig, twig_dark)
		for k in 2:
			var from := root.lerp(tip, rng.randf_range(0.35, 0.8))
			var spur := (direction + Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(-0.2, 0.4), rng.randf_range(-0.9, 0.9))).normalized()
			_prism(st, from, from + spur * length * 0.4, 0.018, 0.004, 3, twig, twig_dark)
		if rng.randf() < 0.45:
			_blob(st, rng, tip, Vector3(0.12, 0.09, 0.12), 0.3, leaf)

	return st.commit()


## A dead, bleached tree: a crooked trunk splitting into bare branches.
static func dead_tree(seed_value: int = 3) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := _begin()
	var wood := Color(0.7, 0.64, 0.56)
	var wood_dark := Color(0.5, 0.44, 0.38)
	var top := Vector3(rng.randf_range(-0.2, 0.2), 2.0, rng.randf_range(-0.2, 0.2))
	_prism(st, Vector3(0.0, -0.2, 0.0), top, 0.24, 0.16, 6, wood, wood_dark)
	_dead_branches(st, rng, top, Vector3.UP, 1.5, 0.15, 3, wood, wood_dark)

	return st.commit()


static func _dead_branches(
	st: SurfaceTool, rng: RandomNumberGenerator, from: Vector3, direction: Vector3,
	length: float, radius: float, depth: int, wood: Color, wood_dark: Color
) -> void:
	if depth <= 0:
		return
	var count := 2 if depth > 1 else rng.randi_range(1, 2)
	for index in count:
		var angle := rng.randf_range(0.0, TAU)
		var spread := rng.randf_range(0.35, 0.8)
		var side := Vector3(cos(angle), 0.0, sin(angle))
		var next := (direction * cos(spread) + side * sin(spread)).normalized()
		var to := from + next * length * rng.randf_range(0.75, 1.1)
		_prism(st, from, to, radius, radius * 0.55, 5 if depth > 1 else 4, wood, wood_dark)
		_dead_branches(st, rng, to, next, length * 0.65, radius * 0.55, depth - 1, wood, wood_dark)


## A Joshua-tree-like yucca: a shaggy trunk forking into crooked arms, each
## ending in a spiky ball of dry, khaki leaves over a skirt of dead ones.
static func joshua_tree(seed_value: int = 4) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := _begin()
	var bark := Color(0.5, 0.4, 0.3)
	var bark_dark := Color(0.38, 0.3, 0.23)
	var spike := Color(0.7, 0.66, 0.44)
	var spike_dark := Color(0.52, 0.5, 0.34)
	var skirt := Color(0.44, 0.34, 0.24)
	var fork := Vector3(0.0, 1.7, 0.0)
	_prism(st, Vector3(0.0, -0.2, 0.0), fork, 0.26, 0.2, 6, bark, bark_dark)

	var arms := rng.randi_range(3, 4)
	for index in arms:
		var angle := TAU * float(index) / float(arms) + rng.randf_range(-0.4, 0.4)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var elbow := fork + out * rng.randf_range(0.5, 0.9) + Vector3.UP * rng.randf_range(0.4, 0.8)
		var tip := elbow + out * rng.randf_range(0.2, 0.5) + Vector3.UP * rng.randf_range(0.5, 1.0)
		_prism(st, fork, elbow, 0.17, 0.14, 5, bark, bark_dark)
		_prism(st, elbow, tip, 0.14, 0.12, 5, bark, bark_dark)
		# Dead leaves hang down under the live ball.
		_prism(st, tip - Vector3.UP * 0.35, tip, 0.2, 0.24, 6, skirt, skirt.darkened(0.2))
		for k in 14:
			var a := rng.randf_range(0.0, TAU)
			var up := rng.randf_range(-0.3, 1.0)
			var direction := Vector3(cos(a) * sqrt(1.0 - up * up), up, sin(a) * sqrt(1.0 - up * up))
			_prism(st, tip, tip + direction * rng.randf_range(0.3, 0.45), 0.05, 0.004, 3, spike, spike_dark)

	return st.commit()


## A tumbleweed: a loose ball of tangled dry twigs, 1 m across, centred 0.5 m
## above its origin so it sits on the ground at scale 1.
static func tumbleweed(seed_value: int = 12) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := _begin()
	var twig := Color(0.78, 0.66, 0.46)
	var twig_dark := Color(0.6, 0.48, 0.34)
	var center := Vector3(0.0, 0.5, 0.0)
	# A loose core gives the ball some body; the twigs make the outline.
	_blob(st, rng, center, Vector3(0.3, 0.28, 0.3), 0.25, [twig_dark, twig])
	for index in 70:
		var a := _sphere_point(rng) * rng.randf_range(0.3, 0.5)
		var b := _sphere_point(rng) * rng.randf_range(0.3, 0.5)
		_prism(st, center + a, center + b, 0.03, 0.02, 3, twig, twig_dark)

	return st.commit()


static func _sphere_point(rng: RandomNumberGenerator) -> Vector3:
	var up := rng.randf_range(-1.0, 1.0)
	var angle := rng.randf_range(0.0, TAU)
	var ring := sqrt(1.0 - up * up)
	return Vector3(cos(angle) * ring, up, sin(angle) * ring)


## A cut tree stump with a pale top.
static func stump(seed_value: int = 7) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := _begin()
	var bark := Color(0.58, 0.5, 0.42)
	var wood := Color(0.84, 0.76, 0.62)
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
	var bark := Color(0.6, 0.52, 0.44)
	var wood := Color(0.84, 0.76, 0.62)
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


# --- props -------------------------------------------------------------------


## A rusted-out car, front towards +Z, standing on its wheels at y = 0.
## `paint` is the faded original colour; rust eats the edges, the hood and a few
## patches, and the windows are dark holes. With `missing_wheel` one corner
## sags onto the ground.
static func wreck_car(seed_value: int, paint: Color, missing_wheel: bool = false) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := _begin()
	var rust := Color(0.56, 0.3, 0.17)
	var rust_dark := Color(0.38, 0.2, 0.12)
	var glass := Color(0.12, 0.11, 0.12)
	var tyre := Color(0.13, 0.12, 0.12)
	var sag := 0.12 if missing_wheel else 0.0

	add_box(st, Vector3(0.0, 0.62 - sag * 0.5, 0.0), Vector3(1.82, 0.6, 4.3), paint)
	add_box(st, Vector3(0.0, 0.95, 1.45), Vector3(1.72, 0.08, 1.35), rust)
	add_box(st, Vector3(0.0, 1.2, -0.25), Vector3(1.6, 0.56, 2.0), paint.lightened(0.06))
	add_box(st, Vector3(0.0, 1.49, -0.25), Vector3(1.5, 0.04, 1.8), rust_dark)
	# Window holes on every side of the cabin.
	add_box(st, Vector3(0.81, 1.22, -0.25), Vector3(0.02, 0.38, 1.7), glass)
	add_box(st, Vector3(-0.81, 1.22, -0.25), Vector3(0.02, 0.38, 1.7), glass)
	add_box(st, Vector3(0.0, 1.22, 0.76), Vector3(1.4, 0.38, 0.02), glass)
	add_box(st, Vector3(0.0, 1.22, -1.26), Vector3(1.4, 0.36, 0.02), glass)
	# Bumpers, lights and rust patches.
	add_box(st, Vector3(0.0, 0.4, 2.19), Vector3(1.86, 0.18, 0.1), rust_dark)
	add_box(st, Vector3(0.0, 0.4, -2.19), Vector3(1.86, 0.18, 0.1), rust_dark)
	for side: float in [-1.0, 1.0]:
		add_box(st, Vector3(side * 0.62, 0.7, 2.16), Vector3(0.3, 0.16, 0.04), Color(0.82, 0.78, 0.6))
		add_box(st, Vector3(side * 0.66, 0.7, -2.16), Vector3(0.26, 0.14, 0.04), Color(0.5, 0.16, 0.12))
	for index in 6:
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var z := rng.randf_range(-1.9, 1.9)
		var size := Vector3(0.02, rng.randf_range(0.15, 0.4), rng.randf_range(0.3, 0.9))
		add_box(st, Vector3(side * 0.915, rng.randf_range(0.45, 0.8), z), size, rust)
	# Wheels as squat octagonal prisms along X.
	var corners := [Vector3(0.84, 0.36, 1.35), Vector3(-0.84, 0.36, 1.35), Vector3(0.84, 0.36, -1.35), Vector3(-0.84, 0.36, -1.35)]
	var missing := rng.randi_range(0, 3) if missing_wheel else -1
	for index in corners.size():
		if index == missing:
			continue
		var c: Vector3 = corners[index]
		_prism(st, c - Vector3(0.13, 0.0, 0.0), c + Vector3(0.13, 0.0, 0.0), 0.36, 0.36, 8, tyre, tyre)

	return st.commit()


## A 200 litre drum, 0.9 m tall, standing at y = 0, with two raised rings.
static func barrel(color: Color) -> ArrayMesh:
	var st := _begin()
	var dark := color.darkened(0.25)
	_prism(st, Vector3.ZERO, Vector3(0.0, 0.9, 0.0), 0.29, 0.29, 10, color, dark)
	for y: float in [0.3, 0.6]:
		_prism(st, Vector3(0.0, y - 0.025, 0.0), Vector3(0.0, y + 0.025, 0.0), 0.305, 0.305, 10, dark, dark)
	return st.commit()


## A bleached cattle skull lying on the ground, snout towards +Z, with horns.
static func cattle_skull() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var st := _begin()
	var bone := Color(0.94, 0.9, 0.8)
	var shade := Color(0.78, 0.72, 0.62)
	_blob(st, rng, Vector3(0.0, 0.14, 0.0), Vector3(0.2, 0.14, 0.2), 0.1, [shade, bone])
	_prism(st, Vector3(0.0, 0.12, 0.12), Vector3(0.0, 0.08, 0.48), 0.12, 0.07, 6, bone, shade)
	add_box(st, Vector3(0.07, 0.16, 0.08), Vector3(0.08, 0.06, 0.03), Color(0.2, 0.17, 0.15))
	add_box(st, Vector3(-0.07, 0.16, 0.08), Vector3(0.08, 0.06, 0.03), Color(0.2, 0.17, 0.15))
	for side: float in [-1.0, 1.0]:
		var root := Vector3(side * 0.16, 0.2, -0.05)
		var bend := root + Vector3(side * 0.28, 0.05, -0.02)
		_prism(st, root, bend, 0.05, 0.035, 5, shade, shade.darkened(0.1))
		_prism(st, bend, bend + Vector3(side * 0.1, 0.18, 0.04), 0.035, 0.005, 5, shade, shade.darkened(0.1))
	return st.commit()


## A few loose, sun-bleached bones.
static func bones(seed_value: int = 33) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := _begin()
	var bone := Color(0.93, 0.89, 0.8)
	var shade := Color(0.8, 0.74, 0.64)
	for index in 4:
		var angle := rng.randf_range(0.0, TAU)
		var center := Vector3(rng.randf_range(-0.4, 0.4), 0.04, rng.randf_range(-0.4, 0.4))
		var half := Vector3(cos(angle), 0.0, sin(angle)) * rng.randf_range(0.15, 0.3)
		_prism(st, center - half, center + half, 0.035, 0.03, 5, bone, shade)
		_blob(st, rng, center + half, Vector3(0.05, 0.04, 0.05), 0.1, [shade, bone])
		_blob(st, rng, center - half, Vector3(0.05, 0.04, 0.05), 0.1, [shade, bone])
	return st.commit()


## One weathered fence post, 1.4 m above ground.
static func fence_post() -> ArrayMesh:
	var st := _begin()
	var wood := Color(0.6, 0.5, 0.4)
	_prism(st, Vector3(0.0, -0.3, 0.0), Vector3(0.0, 1.4, 0.0), 0.08, 0.07, 5, wood, wood.darkened(0.2))
	return st.commit()


## One fence rail along local Z, 3 m long.
static func fence_rail() -> ArrayMesh:
	var st := _begin()
	var wood := Color(0.66, 0.56, 0.44)
	add_box(st, Vector3.ZERO, Vector3(0.05, 0.12, 3.05), wood)
	return st.commit()


## A wooden utility pole, 9 m tall, with a cross arm along local X carrying
## three insulators at `POLE_WIRE_X` and `POLE_WIRE_HEIGHT`.
const POLE_WIRE_HEIGHT := 8.75
const POLE_WIRE_X: Array[float] = [-1.0, 0.0, 1.0]


static func power_pole() -> ArrayMesh:
	var st := _begin()
	var wood := Color(0.5, 0.4, 0.31)
	var dark := wood.darkened(0.25)
	_prism(st, Vector3(0.0, -0.5, 0.0), Vector3(0.0, 9.2, 0.0), 0.15, 0.11, 7, wood, dark)
	add_box(st, Vector3(0.0, 8.4, 0.0), Vector3(2.4, 0.14, 0.14), wood)
	for x in POLE_WIRE_X:
		var top := Vector3(x, 8.47, 0.0) if x != 0.0 else Vector3(0.0, 9.2, 0.0)
		_prism(st, top, top + Vector3(0.0, 0.28, 0.0), 0.05, 0.04, 6, Color(0.36, 0.5, 0.48), Color(0.28, 0.4, 0.38))
	# A brace from the pole to the arm.
	_prism(st, Vector3(0.0, 7.7, 0.0), Vector3(0.8, 8.35, 0.0), 0.04, 0.04, 4, dark, dark)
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
