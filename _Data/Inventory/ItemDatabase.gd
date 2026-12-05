extends Resource
class_name ItemDatabase

## Item Database - Singleton registry for all item definitions
## Provides fast lookup by item_id and handles item instantiation

static var _instance: ItemDatabase = null
static var _items: Dictionary = {}

func _init() -> void:
	if _instance:
		push_error("ItemDatabase is a singleton! Use ItemDatabase.get_instance()")
		return
	_instance = self
	_register_all_items()

static func get_instance() -> ItemDatabase:
	if not _instance:
		_instance = ItemDatabase.new()
	return _instance

func _register_all_items() -> void:
	_items.clear()

	# Food
	_register(ItemData.create_ration())
	_register(ItemData.create_water_bottle())

	# Medicine
	_register(ItemData.create_medkit_basic())
	_register(ItemData.create_antipsychotics())

	# Components
	_register(ItemData.create_component_electronic())
	_register(ItemData.create_component_mechanical())

	# Equipment
	_register(ItemData.create_battery())
	_register(ItemData.create_filter())

	# Data disks (examples)
	_register(ItemData.create_data_disk("tower_alpha_logs", {"command": "scan_deep", "location": "tower_alpha"}))
	_register(ItemData.create_data_disk("corporate_orders", {"lore_id": "log_corp_01", "reputation": {"corporation": -10}}))
	_register(ItemData.create_data_disk("unax_frequency", {"command": "unax_channel", "frequency": "47.3 MHz"}))

	print("ItemDatabase: Registered %d items" % _items.size())

func _register(item: ItemData) -> void:
	if item and item.item_id:
		_items[item.item_id] = item
	else:
		push_error("ItemDatabase: Failed to register item (missing item_id)")

func get_item(item_id: String) -> ItemData:
	return _items.get(item_id, null)

func has_item(item_id: String) -> bool:
	return _items.has(item_id)

func get_all_items() -> Array[ItemData]:
	var result = []
	for item_id in _items:
		result.append(_items[item_id])
	return result

func get_items_by_type(item_type: int) -> Array[ItemData]:
	var result = []
	for item_id in _items:
		if _items[item_id].item_type == item_type:
			result.append(_items[item_id])
	return result

func get_items_by_rarity(rarity: int) -> Array[ItemData]:
	var result = []
	for item_id in _items:
		if _items[item_id].rarity == rarity:
			result.append(_items[item_id])
	return result

## Create ItemData instance from item_id (for spawning/drops)
func create_item_instance(item_id: String) -> ItemData:
	var template = get_item(item_id)
	if template:
		var instance = ItemData.new()
		# Copy all exported properties
		var props = ["item_id", "display_name", "description", "item_type", "rarity",
			"icon", "world_scene", "preview_mesh", "weight", "max_stack", "value",
			"health_restore", "hunger_restore", "thirst_restore", "stress_reduce",
			"sanity_restore", "radiation_reduce", "use_time", "consumable", "equippable",
			"equipment_slot", "can_be_crafted", "crafting_category", "disassembly_yield", "disk_data"]
		for prop in props:
			if template.has_property(prop):
				instance.set(prop, template.get(prop))
		return instance
	return null

## Resolve inventory save data (convert item_ids to ItemData resources)
func resolve_inventory_data(inv_data: Dictionary) -> Dictionary:
	var slots_data = inv_data.get("slots", [])
	var resolved_slots = []

	for slot_data in slots_data:
		var item_id = slot_data.get("item_id", "")
		var item = get_item(item_id)
		if item:
			resolved_slots.append({
				"slot_index": slot_data.get("slot_index", 0),
				"item": item,
				"count": slot_data.get("count", 1)
			})
		else:
			push_warning("ItemDatabase: Unknown item_id in save data: %s" % item_id)

	var result = inv_data.duplicate()
	result["slots"] = resolved_slots
	return result