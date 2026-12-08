extends Resource
class_name Inventory

## Inventory System - Grid-based with weight limit
## Handles item storage, stacking, and weight management

enum SortMode {
	NAME,
	TYPE,
	RARITY,
	WEIGHT,
	VALUE,
	NEWEST
}

@export_group("Capacity")
@export var max_slots: int = 30
@export var max_weight: float = 50.0

@export_group("State")
@export var sort_mode: SortMode = SortMode.NEWEST

# Internal storage: Array of Dictionary {item: ItemData, count: int, slot_index: int}
var _slots: Array[Dictionary] = []

# Signals
signal inventory_changed()
signal item_added(item_data: ItemData, count: int)
signal item_removed(item_data: ItemData, count: int)
signal weight_changed(current: float, max: float)
signal slot_updated(slot_index: int)

func _init() -> void:
	_slots.resize(max_slots)
	for i in range(max_slots):
		_slots[i] = {"item": null, "count": 0, "slot_index": i}

## Add item to inventory
## Returns true if fully added, false if partial or failed
func add_item(item: ItemData, count: int = 1) -> bool:
	if not item:
		return false

	var remaining = count

	# First, try to stack with existing items
	for i in range(max_slots):
		if remaining <= 0:
			break
		var slot = _slots[i]
		if slot.item and slot.item.item_id == item.item_id and slot.count < slot.item.max_stack:
			var space = slot.item.max_stack - slot.count
			var add_amount = min(space, remaining)
			slot.count += add_amount
			remaining -= add_amount
			_slot_updated(i)

	# Then, find empty slots for remaining
	if remaining > 0:
		for i in range(max_slots):
			if remaining <= 0:
				break
			var slot = _slots[i]
			if not slot.item:
				var add_amount = min(remaining, item.max_stack)
				slot.item = item
				slot.count = add_amount
				remaining -= add_amount
				_slot_updated(i)
				item_added.emit(item, add_amount)

	if remaining < count:
		inventory_changed.emit()
		weight_changed.emit(get_current_weight(), max_weight)
		return true

	return false

## Remove item from inventory
func remove_item(item_id: String, count: int = 1) -> bool:
	var remaining = count

	for i in range(max_slots):
		if remaining <= 0:
			break
		var slot = _slots[i]
		if slot.item and slot.item.item_id == item_id:
			var remove_amount = min(slot.count, remaining)
			slot.count -= remove_amount
			remaining -= remove_amount

			if slot.count <= 0:
				slot.item = null
				slot.count = 0
			_slot_updated(i)
			item_removed.emit(slot.item, remove_amount)

	if remaining < count:
		inventory_changed.emit()
		weight_changed.emit(get_current_weight(), max_weight)
		return true

	return false

## Remove item from specific slot
func remove_from_slot(slot_index: int, count: int = 1) -> bool:
	if slot_index < 0 or slot_index >= max_slots:
		return false

	var slot = _slots[slot_index]
	if not slot.item or slot.count <= 0:
		return false

	var remove_amount = min(slot.count, count)
	slot.count -= remove_amount

	if slot.count <= 0:
		slot.item = null
		slot.count = 0

	_slot_updated(slot_index)
	item_removed.emit(slot.item, remove_amount)
	inventory_changed.emit()
	weight_changed.emit(get_current_weight(), max_weight)
	return true

## Get item at slot
func get_slot(slot_index: int) -> Dictionary:
	if slot_index < 0 or slot_index >= max_slots:
		return {"item": null, "count": 0, "slot_index": slot_index}
	return _slots[slot_index].duplicate()

## Get all occupied slots
func get_occupied_slots() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for i in range(max_slots):
		if _slots[i].item:
			result.append(_slots[i].duplicate())
	return result

## Get count of specific item
func get_item_count(item_id: String) -> int:
	var total = 0
	for slot in _slots:
		if slot.item and slot.item.item_id == item_id:
			total += slot.count
	return total

## Check if item exists
func has_item(item_id: String, count: int = 1) -> bool:
	return get_item_count(item_id) >= count

## Get current total weight
func get_current_weight() -> float:
	var total = 0.0
	for slot in _slots:
		if slot.item:
			total += slot.item.get_weight_total(slot.count)
	return total

## Get remaining weight capacity
func get_remaining_weight() -> float:
	return max_weight - get_current_weight()

## Check if can add item (weight + space)
func can_add_item(item: ItemData, count: int = 1) -> bool:
	if not item:
		return false
	var weight_needed = item.get_weight_total(count)
	if get_current_weight() + weight_needed > max_weight:
		return false
	return get_free_slots_count() > 0 or has_stack_space(item)

## Get free slot count
func get_free_slots_count() -> int:
	var count = 0
	for slot in _slots:
		if not slot.item:
			count += 1
	return count

## Check if there's stack space for item
func has_stack_space(item: ItemData) -> bool:
	for slot in _slots:
		if slot.item and slot.item.item_id == item.item_id and slot.count < slot.item.max_stack:
			return true
	return false

## Move item between slots
func move_item(from_index: int, to_index: int, count: int = -1) -> bool:
	if from_index < 0 or from_index >= max_slots or to_index < 0 or to_index >= max_slots:
		return false
	if from_index == to_index:
		return true

	var from_slot = _slots[from_index]
	var to_slot = _slots[to_index]

	if not from_slot.item:
		return false

	# If target empty, move there
	if not to_slot.item:
		var move_count = count if count > 0 else from_slot.count
		move_count = min(move_count, from_slot.count)

		to_slot.item = from_slot.item
		to_slot.count = move_count
		from_slot.count -= move_count

		if from_slot.count <= 0:
			from_slot.item = null
			from_slot.count = 0

		_slot_updated(from_index)
		_slot_updated(to_index)
		inventory_changed.emit()
		return true

	# If same item, try to stack
	if to_slot.item.item_id == from_slot.item.item_id:
		var space = to_slot.item.max_stack - to_slot.count
		var move_count = count if count > 0 else from_slot.count
		move_count = min(move_count, from_slot.count, space)

		if move_count > 0:
			to_slot.count += move_count
			from_slot.count -= move_count

			if from_slot.count <= 0:
				from_slot.item = null
				from_slot.count = 0

			_slot_updated(from_index)
			_slot_updated(to_index)
			inventory_changed.emit()
			return true

	return false

## Swap items between slots
func swap_items(index_a: int, index_b: int) -> bool:
	if index_a < 0 or index_a >= max_slots or index_b < 0 or index_b >= max_slots:
		return false
	if index_a == index_b:
		return true

	var temp = _slots[index_a].duplicate()
	_slots[index_a] = _slots[index_b].duplicate()
	_slots[index_a].slot_index = index_a
	_slots[index_b] = temp
	_slots[index_b].slot_index = index_b

	_slot_updated(index_a)
	_slot_updated(index_b)
	inventory_changed.emit()
	return true

## Sort inventory
func sort(sort_mode_override: int = -1) -> void:
	var mode = sort_mode
	if sort_mode_override >= 0:
		# Map int to SortMode enum values (0=NAME, 1=TYPE, 2=RARITY, 3=WEIGHT, 4=VALUE, 5=NEWEST)
		match sort_mode_override:
			0: mode = SortMode.NAME
			1: mode = SortMode.TYPE
			2: mode = SortMode.RARITY
			3: mode = SortMode.WEIGHT
			4: mode = SortMode.VALUE
			5: mode = SortMode.NEWEST
			_: mode = sort_mode

	var occupied = get_occupied_slots()

	# Use enum values directly in match (works inside the class)
	match mode:
		SortMode.NAME:
			occupied.sort_custom(_sort_by_name)
		SortMode.TYPE:
			occupied.sort_custom(_sort_by_type)
		SortMode.RARITY:
			occupied.sort_custom(_sort_by_rarity)
		SortMode.WEIGHT:
			occupied.sort_custom(_sort_by_weight)
		SortMode.VALUE:
			occupied.sort_custom(_sort_by_value)
		SortMode.NEWEST:
			# Keep as-is (newest at end)
			pass

	# Clear and refill
	for i in range(max_slots):
		_slots[i] = {"item": null, "count": 0, "slot_index": i}

	for i in range(occupied.size()):
		if i < max_slots:
			_slots[i] = occupied[i]
			_slots[i].slot_index = i
			_slot_updated(i)

	inventory_changed.emit()

# Array.sort_custom() wants a BOOL comparator in Godot 4 ("true = a before b").
# These used to return -1/0/1 (Godot 3 style), which was silently read as "true"
# for every non-zero result, so the sorted order was arbitrary.
func _sort_by_name(a: Dictionary, b: Dictionary) -> bool:
	return _name_less(a.item.display_name, b.item.display_name)

func _sort_by_type(a: Dictionary, b: Dictionary) -> bool:
	var type_a: int = a.item.item_type
	var type_b: int = b.item.item_type
	if type_a == type_b:
		return _name_less(a.item.display_name, b.item.display_name)
	return type_a < type_b

func _sort_by_rarity(a: Dictionary, b: Dictionary) -> bool:
	var rar_a: int = a.item.rarity
	var rar_b: int = b.item.rarity
	if rar_a == rar_b:
		return _name_less(a.item.display_name, b.item.display_name)
	return rar_a > rar_b  # Higher rarity first

func _sort_by_weight(a: Dictionary, b: Dictionary) -> bool:
	var w_a: float = a.item.get_weight_total(a.count)
	var w_b: float = b.item.get_weight_total(b.count)
	if is_equal_approx(w_a, w_b):
		return _name_less(a.item.display_name, b.item.display_name)
	return w_a > w_b  # Heavier first

func _sort_by_value(a: Dictionary, b: Dictionary) -> bool:
	var v_a: int = a.item.value * a.count
	var v_b: int = b.item.value * b.count
	if v_a == v_b:
		return _name_less(a.item.display_name, b.item.display_name)
	return v_a > v_b  # More valuable first

## String.compare_to() is Godot 3; Godot 4 compares strings with < / >.
static func _name_less(a: String, b: String) -> bool:
	return a < b

## Use/consume item from slot
func use_item(slot_index: int, user: Node = null) -> bool:
	if slot_index < 0 or slot_index >= max_slots:
		return false

	var slot = _slots[slot_index]
	if not slot.item or not slot.item.consumable:
		return false

	# Apply effects (requires PlayerStats)
	if user and user.has_method("get_player_stats"):
		var stats = user.get_player_stats()
		if stats:
			if slot.item.health_restore > 0:
				stats.heal(slot.item.health_restore)
			if slot.item.hunger_restore > 0:
				stats.consume_food(slot.item.hunger_restore)
			if slot.item.thirst_restore > 0:
				stats.consume_water(slot.item.thirst_restore)
			if slot.item.stress_reduce > 0:
				stats.consume_medicine(0, slot.item.stress_reduce)
			if slot.item.sanity_restore > 0:
				stats.restore_sanity(slot.item.sanity_restore)
			if slot.item.radiation_reduce > 0:
				stats.reduce_radiation(slot.item.radiation_reduce)

	remove_from_slot(slot_index, 1)
	EventBus.emit_signal("play_sfx", "consume_item", user.global_position if user else Vector3.ZERO)
	return true

## Drop item from slot into world
func drop_item(slot_index: int, position: Vector3, rotation: Vector3 = Vector3.ZERO) -> bool:
	if slot_index < 0 or slot_index >= max_slots:
		return false

	var slot = _slots[slot_index]
	if not slot.item:
		return false

	# Spawn pickup in world
	var pickup_scene = slot.item.world_scene
	if not pickup_scene:
		# Create generic pickup
		pickup_scene = preload("res://_Art/_Prefabs/ItemPickup.tscn")

	var pickup = pickup_scene.instantiate()
	if pickup:
		pickup.item_data = slot.item
		# A Resource has no get_tree(): reach the scene tree through Engine.
		var tree := Engine.get_main_loop() as SceneTree
		var scene_root: Node = tree.current_scene if tree != null else null
		if scene_root == null:
			return false
		scene_root.add_child(pickup)       # add first: a node outside the tree
		pickup.global_position = position  # ignores global_position/global_rotation
		pickup.global_rotation = rotation

	remove_from_slot(slot_index, 1)
	EventBus.emit_signal("play_sfx", "drop_item", position)
	return true

## Clear entire inventory
func clear() -> void:
	for i in range(max_slots):
		_slots[i] = {"item": null, "count": 0, "slot_index": i}
		_slot_updated(i)
	inventory_changed.emit()
	weight_changed.emit(0.0, max_weight)

## Save data
func get_save_data() -> Dictionary:
	var slots_data = []
	for i in range(max_slots):
		var slot = _slots[i]
		if slot.item:
			slots_data.append({
				"slot_index": i,
				"item_id": slot.item.item_id,
				"count": slot.count
			})
	return {
		"max_slots": max_slots,
		"max_weight": max_weight,
		"sort_mode": sort_mode,
		"slots": slots_data
	}

## Load data
func apply_save_data(data: Dictionary) -> void:
	max_slots = data.get("max_slots", max_slots)
	max_weight = data.get("max_weight", max_weight)
	sort_mode = data.get("sort_mode", sort_mode)

	_slots.resize(max_slots)
	for i in range(max_slots):
		_slots[i] = {"item": null, "count": 0, "slot_index": i}

	# Need to load ItemData resources - will be done after ItemDatabase is available
	# For now, store raw data
	var slots_data = data.get("slots", [])
	# Items will be resolved via ItemDatabase after load

	inventory_changed.emit()
	weight_changed.emit(get_current_weight(), max_weight)

func _slot_updated(index: int) -> void:
	slot_updated.emit(index)

## Debug: print inventory contents
func print_contents() -> void:
	print("=== Inventory Contents ===")
	print("Weight: %.1f/%.1f | Slots: %d/%d" % [get_current_weight(), max_weight, max_slots - get_free_slots_count(), max_slots])
	for i in range(max_slots):
		var slot = _slots[i]
		if slot.item:
			print("  [%d] %s x%d (%.1fkg each)" % [i, slot.item.display_name, slot.count, slot.item.weight])
	print("==========================")
