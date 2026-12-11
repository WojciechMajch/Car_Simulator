class_name RollingWheel
extends RefCounted
## A wheel stores signed angular speed independently of the chassis. The patch
## solver integrates reaction torque implicitly so stiff tread does not
## oscillate around the rolling speed at normal physics tick rates.

var angular_speed: float = 0.0
var compression: float = 0.0
var spin: float = 0.0


func step(
	delta: float, radius: float, inertia: float, drive_force: float, brake_torque: float,
	road_speed: float = 0.0, stiffness: float = 0.0, force_limit: float = 0.0
) -> float:
	var response: float = delta * radius * radius / inertia
	var free_speed: float = angular_speed * radius + drive_force * response
	var brake_step: float = brake_torque / radius * response
	var lock_force: float = clampf(-road_speed * stiffness, -force_limit, force_limit)
	var after_lock: float = move_toward(free_speed - lock_force * response, 0.0, brake_step)
	if is_zero_approx(after_lock):
		angular_speed = 0.0
		return lock_force

	free_speed -= signf(after_lock) * brake_step
	var reaction: float = clampf(
		(free_speed - road_speed) * stiffness / (1.0 + stiffness * response), -force_limit, force_limit
	)
	angular_speed = (free_speed - reaction * response) / radius
	return reaction


func advance_visual(delta: float) -> void:
	spin = wrapf(spin - angular_speed * delta, -PI, PI)
