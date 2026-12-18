class_name LootService
extends Node3D
## The one authority over loot: searching abandoned wrecks and the engine part
## pickups at points of interest (IslandPois sites, gas stations, the water
## tower; not the camps). Holds which wreck is searched until when and which pickup spot is empty, so a
## server can run it alone; clients only call in with their peer id. Spots and
## finds are seeded.

const GROUP: StringName = &"loot_service"
const WORLD_MASK: int = 1

@export var world: IslandWorld
@export var wreck_table: LootTable
@export var poi_table: LootTable
## For points of interest with loot_tier "rich" (checkpoint, oil field).
@export var rich_table: LootTable
@export_range(0.1, 30.0, 0.1, "suffix:s") var search_seconds: float = 3.0
## How long a searched wreck stays empty.
@export_range(0.0, 7200.0, 1.0, "suffix:s") var wreck_respawn_seconds: float = 900.0
## How long a taken pickup spot stays empty.
@export_range(0.0, 7200.0, 1.0, "suffix:s") var poi_respawn_seconds: float = 600.0
@export_range(0, 10, 1) var pickups_per_site: int = 2
## Pickups lie this far from a site's centre.
@export_range(0.0, 100.0, 0.5, "suffix:m") var site_min_radius: float = 4.0
@export_range(0.0, 100.0, 0.5, "suffix:m") var site_max_radius: float = 14.0
## Nothing is placed this close to a junkyard.
@export_range(0.0, 500.0, 1.0, "suffix:m") var junkyard_clearance: float = 70.0
## A spot refills only with every player at least this far away.
@export_range(0.0, 500.0, 1.0, "suffix:m") var respawn_player_distance: float = 40.0
@export var loot_seed: int = 4242

## Pickup spots in world space; `pickups[i]` is the one lying there (or null).
var spots: Array[Transform3D] = []
var pickups: Array[PartPickup] = []
## Wreck -> its WreckSearchTarget (kept here, so the wrecks stay untouched).
var targets: Dictionary = {}
var _searched_until: Dictionary = {}
var _search_counts: Dictionary = {}
var _refill_at: PackedFloat64Array = PackedFloat64Array()
var _refills: PackedInt32Array = PackedInt32Array()
var _clock: float = 0.0
var _placed: bool = false


static func find(tree: SceneTree) -> LootService:
	return tree.get_first_node_in_group(GROUP) as LootService


func _ready() -> void:
	add_to_group(GROUP)
	get_tree().node_added.connect(_on_node_added)
	for node: Node in get_tree().get_nodes_in_group(AbandonedWreck.GROUP):
		_attach(node)


func _on_node_added(node: Node) -> void:
	if node is AbandonedWreck:
		_attach.call_deferred(node)


func _attach(wreck: Node) -> void:
	if not is_instance_valid(wreck) or targets.has(wreck):
		return
	var target := WreckSearchTarget.new()
	target.name = "%s%d" % [WreckSearchTarget.NODE_NAME, targets.size()]
	target.service = self
	target.wreck = wreck
	target.collision_layer = ItemPickup.QUERY_LAYER
	target.collision_mask = 0
	target.monitoring = false
	target.monitorable = false
	var shell := wreck.get_node_or_null(^"Shell") as MeshInstance3D
	var bounds: AABB = shell.get_aabb() if shell != null else AABB(Vector3(-1, 0, -2), Vector3(2, 1.4, 4))
	var box := BoxShape3D.new()
	box.size = bounds.size + Vector3.ONE * 0.2
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position = bounds.get_center()
	target.add_child(shape)
	add_child(target)
	target.global_transform = (wreck as Node3D).global_transform
	targets[wreck] = target
	wreck.tree_exiting.connect(_detach.bind(wreck), CONNECT_ONE_SHOT)


func _detach(wreck: Node) -> void:
	var target: Node = targets.get(wreck)
	targets.erase(wreck)
	if is_instance_valid(target):
		target.queue_free()


func _physics_process(delta: float) -> void:
	_clock += delta
	if not _placed:
		# Ground probes need the physics space, so spots are placed on the first tick.
		_placed = true
		_place_spots()
	for index in spots.size():
		if pickups[index] == null and _clock >= _refill_at[index] \
				and (_refills[index] == 0 or _clear_of_players(spots[index].origin)):
			_spawn(index)


# --- Wrecks -------------------------------------------------------------------

func is_searched(wreck: Node) -> bool:
	return _clock < float(_searched_until.get(_key(wreck), -1.0))


## Searches `wreck` for `peer_id`: all finds go into `inventory` or none do.
## Returns the message to show.
func search(_peer_id: int, inventory: PlayerInventory, wreck: Node) -> String:
	if inventory == null or wreck == null:
		return "Nothing to search"
	if is_searched(wreck):
		return "Already searched"
	var key: String = _key(wreck)
	var count: int = int(_search_counts.get(key, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([loot_seed, key, count])
	var found: Array[Dictionary] = wreck_table.roll(rng) if wreck_table != null else []
	if not fits(inventory, found):
		return "Inventory full"
	var names: Array[String] = []
	for each: Dictionary in found:
		inventory.try_add(each["item"], each["count"], each["state"])
		var item: ItemDefinition = each["item"]
		var label: String = "%d× %s" % [each["count"], item.item_name] if each["count"] > 1 else item.item_name
		if each["state"].has("condition"):
			label += " (%d%%)" % roundi(each["state"]["condition"])
		names.append(label)
	_search_counts[key] = count + 1
	_searched_until[key] = _clock + wreck_respawn_seconds
	return "Found: " + ", ".join(names) if not names.is_empty() else "Found nothing"


## Whether every find fits into `inventory` together.
static func fits(inventory: PlayerInventory, found: Array[Dictionary]) -> bool:
	var trial := PlayerInventory.new(inventory.slot_count)
	for slot in inventory.slot_count:
		if inventory.item_at(slot) != null:
			trial.put(slot, inventory.item_at(slot), inventory.count_at(slot))
	for each: Dictionary in found:
		if not trial.try_add(each["item"], each["count"]):
			return false
	return true


func _key(wreck: Node) -> String:
	return String(wreck.get_path())


# --- Pickups at points of interest -------------------------------------------

## Site centres in world space: the points of interest (IslandPois), salvage
## landmarks (gas stations, ruins) and the water tower. Not the camps: those are
## base sites.
func sites() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for node: Node in get_tree().get_nodes_in_group(IslandPois.GROUP):
		out.append((node as Node3D).global_position)
	for node: Node in get_tree().get_nodes_in_group(&"salvage_landmarks"):
		out.append((node as Node3D).global_position)
	var tower := world.find_child("WaterTower", true, false) as Node3D if world != null else null
	if tower != null:
		out.append(tower.global_position)
	return out


## The table for a pickup spot: the rich one near a "rich" point of interest.
func table_at(point: Vector3) -> LootTable:
	if rich_table != null:
		for node: Node in get_tree().get_nodes_in_group(IslandPois.GROUP):
			if node.get_meta(&"loot_tier", "") == "rich" \
					and (node as Node3D).global_position.distance_to(point) <= site_max_radius + 1.0:
				return rich_table
	return poi_table


func _place_spots() -> void:
	spots = find_spots()
	pickups.resize(spots.size())
	_refill_at.resize(spots.size())
	_refills.resize(spots.size())


## The seeded pickup spots; the same seed and map always give the same spots.
func find_spots() -> Array[Transform3D]:
	var found: Array[Transform3D] = []
	var field: IslandHeightfield = world.heightfield if world != null else null
	if field == null or poi_table == null:
		return found
	var rng := RandomNumberGenerator.new()
	rng.seed = loot_seed
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for site: Vector3 in sites():
		var placed: int = 0
		for attempt in pickups_per_site * 8:
			if placed >= pickups_per_site:
				break
			var offset: Vector2 = Vector2.from_angle(rng.randf_range(0.0, TAU)) * rng.randf_range(site_min_radius, site_max_radius)
			var spot: Variant = _probe(space, field, site + Vector3(offset.x, 0.0, offset.y), rng.randf_range(0.0, TAU), found)
			if spot != null:
				found.append(spot)
				placed += 1
	return found


## A ground transform at `at`, or null when it is on a road, in a junkyard, too
## steep, taken or blocked.
func _probe(space: PhysicsDirectSpaceState3D, field: IslandHeightfield, at: Vector3, heading: float,
		taken: Array[Transform3D]) -> Variant:
	var local: Vector3 = world.to_local(at)
	if field.is_on_road(local.x, local.z):
		return null
	for yard: Node in get_tree().get_nodes_in_group(Junkyard.GROUP):
		if (yard as Node3D).global_position.distance_to(at) < junkyard_clearance:
			return null
	for spot: Transform3D in taken:
		if spot.origin.distance_to(at) < 2.5:
			return null
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 30.0, at - Vector3.UP * 30.0, WORLD_MASK)
	var hit: Dictionary = space.intersect_ray(ray)
	if hit.is_empty() or not hit.collider.has_meta(TireSurface.SURFACE_KEY) or hit.normal.y < 0.88:
		return null
	var clearance := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 0.5, 1.0)
	clearance.shape = box
	# World only: random scrap pickups must not shift the seeded spots.
	clearance.collision_mask = WORLD_MASK
	clearance.exclude = [hit.rid]
	clearance.transform = Transform3D(Basis.IDENTITY, hit.position + Vector3.UP * 0.3)
	if not space.intersect_shape(clearance, 1).is_empty():
		return null
	var up: Vector3 = hit.normal
	var forward: Vector3 = (Basis(Vector3.UP, heading) * Vector3.BACK).slide(up).normalized()
	return Transform3D(Basis(up.cross(forward), up, forward), hit.position + up * 0.01)


func _spawn(index: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([loot_seed, index, _refills[index]])
	var found: Array[Dictionary] = table_at(spots[index].origin).roll(rng)
	_refills[index] += 1
	if found.is_empty():
		_refill_at[index] = _clock + poi_respawn_seconds
		return
	var pickup := PartPickup.new()
	pickup.item = found[0]["item"]
	pickup.state = found[0]["state"]
	pickup.name = "PartPickup%d" % index
	add_child(pickup)
	pickup.global_transform = spots[index]
	pickups[index] = pickup
	pickup.tree_exited.connect(_taken.bind(index), CONNECT_ONE_SHOT)


func _taken(index: int) -> void:
	pickups[index] = null
	_refill_at[index] = _clock + poi_respawn_seconds


func _clear_of_players(point: Vector3) -> bool:
	for node: Node in get_tree().get_nodes_in_group(VehicleInteraction.GROUP):
		var interaction := node as VehicleInteraction
		if interaction != null and is_instance_valid(interaction.player) \
				and interaction.player.global_position.distance_to(point) < respawn_player_distance:
			return false
	return true
