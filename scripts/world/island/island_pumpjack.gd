@tool
class_name IslandPumpjack
extends Node3D
## An oil pumpjack that keeps nodding: the crank turns, the pitman arms pull the
## walking beam's tail down and the horsehead bobs over the wellhead. Built in
## code from low-poly boxes and prisms; the beam is local +X towards the head.
##
## Only the moving parts animate; the solid parts (skid, frame, gearbox, motor,
## wellhead) have box colliders, the beam and arms are drawn only and stay well
## above a car.

## Crank turns per second, in radians.
@export var crank_speed: float = 0.7
## How far the walking beam rocks either way, in radians.
@export var beam_swing: float = 0.2

const PIVOT := Vector3(0.0, 5.2, 0.0)
const CRANK := Vector3(-3.0, 1.7, 0.0)
const CRANK_RADIUS := 1.1
const TAIL := 3.0
const HEAD := 4.0

var _phase: float = 0.0
var _beam: Node3D
var _crank: Node3D
var _arms: Array[MeshInstance3D] = []
var _material: Material


func build(material: Material, phase: float) -> void:
	_material = material
	_phase = phase

	var paint := Color(0.78, 0.6, 0.26)
	var steel := Color(0.4, 0.38, 0.36)
	var dark := Color(0.2, 0.19, 0.18)

	var frame := IslandMeshes.begin()
	IslandMeshes.add_box(frame, Vector3(0.0, 0.2, 0.0), Vector3(9.0, 0.4, 2.4), steel)
	IslandMeshes.add_box(frame, Vector3(4.3, 0.5, 0.0), Vector3(1.0, 1.0, 1.0), dark)
	IslandMeshes.add_prism(frame, Vector3(4.3, 0.9, 0.0), Vector3(4.3, 1.8, 0.0), 0.12, 0.1, 6, steel, steel)
	for side: float in [-1.0, 1.0]:
		IslandMeshes.add_prism(frame, Vector3(0.6, 0.4, side * 1.0), PIVOT - Vector3(0.0, 0.2, 0.0), 0.12, 0.1, 5, paint, paint.darkened(0.2))
	IslandMeshes.add_prism(frame, Vector3(-1.6, 0.4, 0.0), PIVOT - Vector3(0.0, 0.2, 0.0), 0.12, 0.1, 5, paint, paint.darkened(0.2))
	IslandMeshes.add_box(frame, CRANK + Vector3(0.0, -0.55, 0.0), Vector3(1.4, 1.6, 1.2), paint.darkened(0.1))
	IslandMeshes.add_box(frame, Vector3(-4.1, 0.9, 0.0), Vector3(1.0, 1.0, 0.9), dark)
	_add_mesh(self, frame.commit())

	_beam = Node3D.new()
	_beam.name = "Beam"
	_beam.position = PIVOT
	add_child(_beam)
	var beam := IslandMeshes.begin()
	IslandMeshes.add_box(beam, Vector3((HEAD - TAIL) * 0.5, 0.0, 0.0), Vector3(HEAD + TAIL, 0.45, 0.4), paint)
	# The horsehead: a deep curved block at the front end.
	IslandMeshes.add_box(beam, Vector3(HEAD + 0.15, -0.5, 0.0), Vector3(0.5, 1.7, 0.6), dark)
	IslandMeshes.add_box(beam, Vector3(HEAD - 0.15, 0.15, 0.0), Vector3(0.6, 0.6, 0.6), dark)
	IslandMeshes.add_box(beam, Vector3(-TAIL, -0.2, 0.0), Vector3(0.5, 0.4, 1.8), steel)
	_add_mesh(_beam, beam.commit())

	_crank = Node3D.new()
	_crank.name = "Crank"
	_crank.position = CRANK
	add_child(_crank)
	var crank := IslandMeshes.begin()
	for side: float in [-1.0, 1.0]:
		IslandMeshes.add_box(crank, Vector3(CRANK_RADIUS * 0.5, 0.0, side * 0.8), Vector3(CRANK_RADIUS + 0.6, 0.3, 0.15), steel)
		IslandMeshes.add_box(crank, Vector3(-0.5, 0.0, side * 0.8), Vector3(1.0, 0.9, 0.22), dark)
	_add_mesh(_crank, crank.commit())

	var arm := IslandMeshes.begin()
	IslandMeshes.add_box(arm, Vector3(0.0, 0.0, -0.5), Vector3(0.12, 0.12, 1.0), steel)
	var arm_mesh := arm.commit()
	for side: float in [-1.0, 1.0]:
		var instance := _add_mesh(self, arm_mesh)
		instance.set_meta("side", side)
		_arms.append(instance)

	_add_box_collider(Vector3(9.0, 0.4, 2.4), Vector3(0.0, 0.2, 0.0))
	_add_box_collider(Vector3(1.4, 1.6, 1.2), CRANK + Vector3(0.0, -0.55, 0.0))
	_add_box_collider(Vector3(1.0, 1.0, 0.9), Vector3(-4.1, 0.9, 0.0))
	_add_box_collider(Vector3(1.0, 1.8, 1.0), Vector3(4.3, 0.9, 0.0))
	_add_box_collider(Vector3(2.2, 4.8, 0.4), Vector3(0.0, 2.8, 0.0))

	_pose(0.0)


func _process(delta: float) -> void:
	if _beam == null:
		return
	_phase = fmod(_phase + delta * crank_speed, TAU)
	_pose(_phase)


func _pose(angle: float) -> void:
	_crank.rotation = Vector3(0.0, 0.0, angle)
	# The crank pin rising lifts the tail, which tips the head down.
	var tilt := -beam_swing * sin(angle)
	_beam.rotation = Vector3(0.0, 0.0, tilt)
	var tail := PIVOT + Vector3(-TAIL * cos(tilt), -TAIL * sin(tilt) - 0.2, 0.0)
	var pin := CRANK + Vector3(cos(angle), sin(angle), 0.0) * CRANK_RADIUS
	for arm in _arms:
		var side: float = arm.get_meta("side")
		var from := pin + Vector3(0.0, 0.0, side * 0.8)
		var to := tail + Vector3(0.0, 0.0, side * 0.8)
		var length := from.distance_to(to)
		var basis := Basis.looking_at(to - from, Vector3.FORWARD if absf((to - from).normalized().y) > 0.99 else Vector3.UP)
		arm.transform = Transform3D(basis * Basis.from_scale(Vector3(1.0, 1.0, length)), from)


func _add_mesh(parent: Node3D, mesh: Mesh) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _material
	instance.visibility_range_end = 1200.0
	parent.add_child(instance)
	return instance


func _add_box_collider(size: Vector3, at: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	body.add_child(shape)
	add_child(body)
