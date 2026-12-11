class_name TireEffectSettings
extends Resource

@export_group("Smoke and Dust")
@export var particles_enabled: bool = true
@export_range(64, 2400, 1) var particle_budget: int = 1600
@export_range(1.0, 100.0) var particles_per_second_per_tire: float = 38.0
@export_range(1.0, 6.0, 0.1) var dust_emission_multiplier: float = 4.0
@export_range(0.2, 4.0, 0.05, "suffix:s") var particle_lifetime: float = 2.85
@export_range(0.1, 3.0) var particle_size: float = 1.35
@export_range(0.0, 2.0) var asphalt_density: float = 1.0
@export_range(0.0, 2.0) var dirt_density: float = 1.3
@export_range(0.0, 2.0) var grass_density: float = 0.65
@export var smoke_color: Color = Color(0.67, 0.68, 0.70, 0.64)
@export var dirt_color: Color = Color(0.59, 0.43, 0.30, 0.68)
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

@export_group("Landings and Impacts")
@export var impact_dust_enabled: bool = true
@export_range(32, 1200, 1) var impact_particle_budget: int = 640
@export_range(8, 200, 1) var impact_burst_particles: int = 128
@export_range(0.5, 6.0, 0.05, "suffix:s") var impact_particle_lifetime: float = 3.40
@export_range(4, 28, 1) var scrape_particles_per_burst: int = 20
@export_range(0.3, 3.0) var impact_cloud_size: float = 2.35
@export_range(0.05, 0.6, 0.01, "suffix:s") var minimum_air_time: float = 0.12
@export_range(0.5, 6.0, 0.1, "suffix:m/s") var landing_speed_threshold: float = 2.0
## Chassis impact threshold expressed as an equivalent change in velocity.
@export_range(0.2, 6.0, 0.1, "suffix:m/s") var impact_velocity_threshold: float = 0.90
@export_range(0.08, 1.0, 0.01, "suffix:s") var impact_interval: float = 0.12
@export_range(0.04, 0.4, 0.01, "suffix:s") var scrape_interval: float = 0.075
@export_range(0.5, 8.0, 0.1, "suffix:m/s") var scrape_speed_threshold: float = 1.8
