class_name MetalScrapPickup
extends ItemPickup

const ITEM: ItemDefinition = preload("res://resources/items/metal_scrap.tres")

@export_range(0, 5) var model_variant: int = 0


func _ready() -> void:
	if item == null:
		item = ITEM
	var model := MeshInstance3D.new()
	model.mesh = SalvageMeshes.scrap(model_variant)
	model.material_override = SalvageMeshes.material()
	model.visibility_range_end = 160.0
	add_child(model)
