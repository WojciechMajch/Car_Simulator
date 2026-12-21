class_name AttachmentRules
extends Resource

@export_group("Metal Scrap")
@export_range(1, 50) var plate_cost := 2
@export_range(1, 50) var burner_cost := 10
@export_range(1, 50) var rack_cost := 5
@export_range(1, 50) var spear_cost := 2
@export_range(1, 50) var ram_cost := 6
@export_group("Protection and impact")
@export_range(0.01, 100000, 0.01, "or_greater") var plate_hp := 45.0
@export_range(0.01, 100000, 0.01, "or_greater") var ram_min_speed := 8.0
@export_range(0.01, 100000, 0.01, "or_greater") var ram_multiplier := 1.15
@export_group("Flamethrower")
@export_range(0.01, 100000, 0.01, "or_greater") var capacity_liters := 15.0
@export_range(0.01, 100000, 0.01, "or_greater") var liters_per_second := 0.8
@export_range(0.01, 100000, 0.01, "or_greater") var flame_range := 17.0
@export_range(0.01, 100000, 0.01, "or_greater") var fire_damage_per_second := 24.0
@export_range(0.01, 100000, 0.01, "or_greater") var burn_duration := 3.2
@export_group("Spears")
@export_range(0.01, 100000, 0.01, "or_greater") var launch_speed := 47.0
@export_range(0.01, 100000, 0.01, "or_greater") var blast_radius := 8.0
@export_range(0.01, 100000, 0.01, "or_greater") var blast_damage := 112.0
@export_range(0.01, 100000, 0.01, "or_greater") var blast_impulse := 14500.0
