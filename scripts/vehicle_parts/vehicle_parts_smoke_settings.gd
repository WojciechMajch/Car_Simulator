class_name VehiclePartsSmokeSettings
extends Resource
## How smoke from a damaged engine builds up and looks. Tuned in
## resources/vehicle_parts/smoke.tres.

@export_group("Build-up")
## Seconds from clean to full smoke for a mildly damaged engine at idle.
@export_range(1.0, 300.0, 1.0, "suffix:s") var slow_build_seconds: float = 60.0
## Seconds from clean to full smoke for a wrecked engine at the redline.
@export_range(1.0, 300.0, 1.0, "suffix:s") var fast_build_seconds: float = 20.0
## Seconds for full smoke to clear once the engine is off (or the cause gone).
@export_range(1.0, 300.0, 1.0, "suffix:s") var fade_seconds: float = 30.0
## Below this part wear (0 = good, 1 = dead or missing) a part never smokes.
@export_range(0.0, 1.0, 0.01) var wear_threshold: float = 0.15

@export_group("Steam (radiator, heat)")
## Steam starts at this share of the way from ambient to critical temperature
## and is dense at overheating.
@export_range(0.0, 1.0, 0.01) var steam_start: float = 0.7
## Steam a bad or missing radiator gives before the engine gets hot.
@export_range(0.0, 1.0, 0.01) var radiator_steam: float = 0.35
## Steam at or above this level hisses.
@export_range(0.0, 1.0, 0.01) var hiss_level: float = 0.6

@export_group("Exhaust soot (injectors, air filter)")
## Soot with the throttle closed, as a share of full.
@export_range(0.0, 1.0, 0.01) var soot_idle: float = 0.25

@export_group("Particles")
## Most particles per kind and vehicle: the budget.
@export_range(1, 200, 1) var steam_particles: int = 40
@export_range(1, 200, 1) var oil_particles: int = 32
@export_range(1, 200, 1) var soot_particles: int = 28
## Farther than this from the camera no smoke is drawn.
@export_range(10.0, 1000.0, 1.0, "suffix:m") var visibility_range: float = 140.0
@export var steam_color: Color = Color("#f4f1eacc")
@export var oil_color: Color = Color("#7d8796b8")
@export var soot_color: Color = Color("#2a2522c8")
