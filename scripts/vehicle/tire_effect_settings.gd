class_name TireEffectSettings
extends Resource

@export_group("Smoke and Dust")
@export var particles_enabled: bool = true
@export_range(16, 512, 1) var particle_budget: int = 200
@export_range(1.0, 100.0) var particles_per_second_per_tire: float = 38.0
@export_range(0.2, 4.0, 0.05, "suffix:s") var particle_lifetime: float = 1.65
@export_range(0.1, 3.0) var particle_size: float = 1.0
@export_range(0.0, 2.0) var asphalt_density: float = 1.0
@export_range(0.0, 2.0) var dirt_density: float = 1.3
@export_range(0.0, 2.0) var grass_density: float = 0.65
@export var smoke_color: Color = Color(0.67, 0.68, 0.70, 0.52)
@export var dirt_color: Color = Color(0.59, 0.43, 0.30, 0.54)
@export var grass_color: Color = Color(0.43, 0.45, 0.25, 0.72)
## Slip speed in m/s before paved tires begin emitting.
@export_range(0.1, 4.0) var smoke_threshold: float = 1.05
## Slip speed in m/s for the strongest smoke/dust plume.
@export_range(3.0, 35.0) var full_effect_slip: float = 14.0

@export_group("Tire Marks")
@export var marks_enabled: bool = true
@export_range(32, 1800, 1) var mark_segment_budget: int = 600
@export_range(1.0, 120.0, 1.0, "suffix:s") var mark_lifetime: float = 32.0
@export_range(0.1, 0.6, 0.01, "suffix:m") var mark_width: float = 0.24
@export_range(0.12, 1.0, 0.01, "suffix:m") var mark_spacing: float = 0.34
@export_range(0.0, 1.0) var mark_opacity: float = 0.74
