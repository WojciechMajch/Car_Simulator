class_name MetalScrapPickup
extends Area3D

const QUERY_LAYER: int = 1 << 20
const ITEM: ItemDefinition = preload("res://resources/items/metal_scrap.tres")

@export_range(0, 5) var model_variant: int = 0
var collected: bool


func _ready() -> void:
	var model := MeshInstance3D.new()
	model.mesh = SalvageMeshes.scrap(model_variant)
	model.material_override = SalvageMeshes.material()
	model.visibility_range_end = 160.0
	add_child(model)


func collect(inventory: PlayerInventory) -> bool:
	if collected or inventory == null or not inventory.try_add(ITEM):
		return false
	collected = true
	hide()
	queue_free()
	return true
