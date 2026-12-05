extends Resource
class_name ItemData

## Base Item Data Resource
## All items in the game derive from this (or use composition)

enum ItemType {
	FOOD,
	WATER,
	MEDICINE,
	COMPONENT,
	TOOL,
	WEAPON,
	KEY,
	DATA_DISK,
	AMMO,
	FILTER,
	BATTERY
}

enum Rarity {
	COMMON,
	UNCOMMON,
	RARE,
	EPIC,
	LEGENDARY
}

@export_group("Identity")
@export var item_id: String  # unique identifier: "item_ration_standard"
@export var display_name: String = "Unknown Item"
@export var description: String = ""
@export var item_type: ItemType = ItemType.COMPONENT
@export var rarity: Rarity = Rarity.COMMON

@export_group("Visuals")
@export var icon: Texture2D
@export var world_scene: PackedScene  # Scene to instance when dropped in world
@export var preview_mesh: PackedScene  # For inspection/terminal view

@export_group("Properties")
@export var weight: float = 1.0
@export var max_stack: int = 1
@export var value: int = 0  # Corporate credits / trade value

@export_group("Consumable Effects")
@export var health_restore: float = 0.0
@export var hunger_restore: float = 0.0
@export var thirst_restore: float = 0.0
@export var stress_reduce: float = 0.0
@export var sanity_restore: float = 0.0
@export var radiation_reduce: float = 0.0

@export_group("Usage")
@export var use_time: float = 1.0  # seconds to consume/use
@export var consumable: bool = true
@export var equippable: bool = false
@export var equipment_slot: String = ""  # "head", "body", "hands", "mask", "belt"

@export_group("Crafting")
@export var can_be_crafted: bool = false
@export var crafting_category: String = "general"  # "workbench", "field", "terminal"
@export var disassembly_yield: Array[Dictionary] = []  # [{item_id: "", count: 1}]

@export_group("Data Disk Specific")
@export var disk_data: Dictionary = {}  # {"command": "decrypt", "location": "tower_bravo", "lore_id": "log_04"}

func is_consumable() -> bool:
	return consumable and (health_restore > 0 or hunger_restore > 0 or thirst_restore > 0 or stress_reduce > 0)

func get_weight_total(count: int) -> float:
	return weight * count

func get_stack_count_for_weight(max_weight: float) -> int:
	if weight <= 0:
		return max_stack
	return min(int(max_weight / weight), max_stack)

## Factory method for common items
static func create_ration() -> ItemData:
	var item = ItemData.new()
	item.item_id = "item_ration_standard"
	item.display_name = "Standard Ration"
	item.description = "Calorie-dense military ration. Tastes like cardboard."
	item.item_type = ItemType.FOOD
	item.hunger_restore = 30.0
	item.weight = 0.3
	item.max_stack = 5
	item.value = 10
	return item

static func create_water_bottle() -> ItemData:
	var item = ItemData.new()
	item.item_id = "item_water_bottle"
	item.display_name = "Water Bottle"
	item.description = "Purified water in a collapsible bottle."
	item.item_type = ItemType.WATER
	item.thirst_restore = 40.0
	item.weight = 0.5
	item.max_stack = 3
	item.value = 15
	return item

static func create_medkit_basic() -> ItemData:
	var item = ItemData.new()
	item.item_id = "item_medkit_basic"
	item.display_name = "Basic Medkit"
	item.description = "Standard issue trauma kit. Stabilizes minor wounds."
	item.item_type = ItemType.MEDICINE
	item.health_restore = 40.0
	item.stress_reduce = 5.0
	item.weight = 0.8
	item.max_stack = 3
	item.value = 50
	return item

static func create_antipsychotics() -> ItemData:
	var item = ItemData.new()
	item.item_id = "item_antipsychotics"
	item.display_name = "Antipsychotics"
	item.description = "Suppresses neural hyperactivity. Reduces stress significantly."
	item.item_type = ItemType.MEDICINE
	item.stress_reduce = 30.0
	item.sanity_restore = 15.0
	item.weight = 0.1
	item.max_stack = 5
	item.value = 200
	item.rarity = Rarity.RARE
	return item

static func create_component_electronic() -> ItemData:
	var item = ItemData.new()
	item.item_id = "comp_electronic"
	item.display_name = "Electronic Components"
	item.description = "Circuit boards, chips, capacitors. Essential for repairs."
	item.item_type = ItemType.COMPONENT
	item.weight = 0.2
	item.max_stack = 20
	item.value = 25
	return item

static func create_component_mechanical() -> ItemData:
	var item = ItemData.new()
	item.item_id = "comp_mechanical"
	item.display_name = "Mechanical Parts"
	item.description = "Gears, bearings, hydraulic seals. For structural repairs."
	item.item_type = ItemType.COMPONENT
	item.weight = 0.5
	item.max_stack = 10
	item.value = 30
	return item

static func create_battery() -> ItemData:
	var item = ItemData.new()
	item.item_id = "item_battery"
	item.display_name = "High-Capacity Battery"
	item.description = "Powers scanners, terminals, drones. Rechargeable at base."
	item.item_type = ItemType.BATTERY
	item.weight = 0.3
	item.max_stack = 5
	item.value = 75
	return item

static func create_filter() -> ItemData:
	var item = ItemData.new()
	item.item_id = "item_filter"
	item.display_name = "Gas Mask Filter"
	item.description = "Activated charcoal filter. Lasts ~4 hours in contaminated zones."
	item.item_type = ItemType.FILTER
	item.weight = 0.15
	item.max_stack = 10
	item.value = 40
	return item

static func create_data_disk(disk_id: String, unlocks: Dictionary) -> ItemData:
	var item = ItemData.new()
	item.item_id = "disk_%s" % disk_id
	item.display_name = "Data Disk: %s" % disk_id.capitalize()
	item.description = "Encrypted corporate data disk. Insert into terminal to access."
	item.item_type = ItemType.DATA_DISK
	item.rarity = Rarity.RARE
	item.weight = 0.05
	item.max_stack = 1
	item.value = 500
	item.disk_data = unlocks
	return item