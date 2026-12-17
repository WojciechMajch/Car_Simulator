class_name VehiclePartsSmokeSettings
extends Resource
## How steam from an overheating engine looks and builds. Tuned in
## resources/vehicle_parts/smoke.tres.

## Steam starts at this share of the critical temperature and is dense at it.
@export_range(0.0, 1.0, 0.01) var steam_start: float = 0.85
## Seconds for steam to rise from none to what the temperature calls for.
@export_range(0.1, 120.0, 0.1, "suffix:s") var rise_seconds: float = 6.0
## Seconds for full steam to clear once the engine has cooled.
@export_range(0.1, 300.0, 0.1, "suffix:s") var fade_seconds: float = 30.0
## Steam at or above this level hisses.
@export_range(0.0, 1.0, 0.01) var hiss_level: float = 0.6
## Most steam particles per vehicle: the budget.
@export_range(1, 200, 1) var steam_particles: int = 40
## Farther than this from the camera no steam is drawn.
@export_range(10.0, 1000.0, 1.0, "suffix:m") var visibility_range: float = 140.0
@export var steam_color: Color = Color("#f4f1eacc")
