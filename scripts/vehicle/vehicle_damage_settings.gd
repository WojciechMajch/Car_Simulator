class_name VehicleDamageSettings
extends Resource

@export_group("Health")
@export_range(1.0, 1000.0, 1.0, "or_greater") var max_health: float = 170.0
@export_range(0.0, 1.0) var smoke_threshold: float = 0.65
@export_range(0.0, 1.0) var critical_threshold: float = 0.32
@export_range(0.0, 1.0) var minimum_power: float = 0.28

@export_group("Explosion")
@export_range(0.0, 4000.0, 10.0, "or_greater") var wreck_impulse: float = 1350.0
@export_range(0.1, 50.0) var blast_radius: float = 12.0
@export_range(0.0, 500.0) var blast_damage: float = 110.0
@export_range(0.0, 5000.0) var blast_impulse: float = 1550.0
@export_range(0.0, 60.0) var shake_radius: float = 34.0
@export_range(0.0, 1.0) var shake_strength: float = 0.24
@export_range(0.25, 2.0) var particle_density: float = 1.0

@export_group("Wreck")
@export_range(1.0, 120.0) var burn_seconds: float = 32.0
@export_range(0, 2) var detached_wheels: int = 1
@export var detach_bumper: bool = true
@export_range(0, 12) var fragments: int = 5
@export_range(1.0, 60.0) var debris_lifetime: float = 10.0
@export_range(0, 40) var impact_mark_limit: int = 18
