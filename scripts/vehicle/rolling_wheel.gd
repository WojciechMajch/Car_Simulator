class_name RollingWheel
extends RefCounted
## The patch solver integrates longitudinal reaction torque implicitly, then
## limits both force components to a common friction ellipse.

var angular_speed: float = 0.0
var compression: float = 0.0
var spin: float = 0.0
var slip_angle: float = 0.0
var slip_ratio: float = 0.0
var sliding: float = 0.0
var handbrake_slide: float = 0.0


func step_air(delta: float, radius: float, inertia: float, drive_force: float, brake_torque: float) -> void:
	angular_speed += drive_force * radius * delta / inertia
	angular_speed = move_toward(angular_speed, 0.0, brake_torque * delta / inertia)
	slip_angle = 0.0
	slip_ratio = 0.0


func solve_patch(
	delta: float, radius: float, inertia: float, drive_force: float, brake_torque: float,
	road_speed: float, stiffness: float, lateral_demand: float, limits: Vector2
) -> Vector2:
	var response: float = delta * radius * radius / inertia
	var free_speed: float = angular_speed * radius + drive_force * response
	var brake_step: float = brake_torque / radius * response
	var locked_force: Vector2 = _limit_patch(Vector2(-road_speed * stiffness, lateral_demand), limits)
	var after_lock: float = move_toward(free_speed - locked_force.x * response, 0.0, brake_step)
	if is_zero_approx(after_lock):
		angular_speed = 0.0
		return locked_force

	free_speed -= signf(after_lock) * brake_step
	var demand: float = (free_speed - road_speed) * stiffness / (1.0 + stiffness * response)
	var force: Vector2 = _limit_patch(Vector2(demand, lateral_demand), limits)
	angular_speed = (free_speed - force.x * response) / radius
	return force


func _limit_patch(demand: Vector2, limits: Vector2) -> Vector2:
	return demand / maxf((demand / limits).length(), 1.0)


func advance_visual(delta: float) -> void:
	spin = wrapf(spin - angular_speed * delta, -PI, PI)
