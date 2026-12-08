extends Resource
class_name PlayerStats

## Player Vital Stats Resource
## Attached to Player node, emits signals via EventBus on changes

@export_group("Health & Vitality")
@export var max_health: float = 100.0
@export var health: float = 100.0:
	set(value):
		var old = health
		health = clamp(value, 0.0, max_health)
		if old != health:
			EventBus.emit_player_stat_change("health", old, health)
			EventBus.emit_signal("player_health_changed", health, max_health)
			if health <= 0.0:
				_on_death()

@export var max_hunger: float = 100.0
@export var hunger: float = 100.0:
	set(value):
		var old = hunger
		hunger = clamp(value, 0.0, max_hunger)
		if old != hunger:
			EventBus.emit_player_stat_change("hunger", old, hunger)

@export var max_thirst: float = 100.0
@export var thirst: float = 100.0:
	set(value):
		var old = thirst
		thirst = clamp(value, 0.0, max_thirst)
		if old != thirst:
			EventBus.emit_player_stat_change("thirst", old, thirst)

@export var max_sleep: float = 100.0
@export var sleep: float = 100.0:
	set(value):
		var old = sleep
		sleep = clamp(value, 0.0, max_sleep)
		if old != sleep:
			EventBus.emit_player_stat_change("sleep", old, sleep)

@export_group("Psychological")
@export var max_stress: float = 100.0
@export var stress: float = 0.0:
	set(value):
		var old = stress
		stress = clamp(value, 0.0, max_stress)
		if old != stress:
			EventBus.emit_player_stat_change("stress", old, stress)
			EventBus.emit_signal("player_stress_changed", stress, max_stress)

@export var max_sanity: float = 100.0
@export var sanity: float = 100.0:
	set(value):
		var old = sanity
		sanity = clamp(value, 0.0, max_sanity)
		if old != sanity:
			EventBus.emit_player_stat_change("sanity", old, sanity)

@export var max_radiation: float = 100.0
@export var radiation: float = 0.0:
	set(value):
		var old = radiation
		radiation = clamp(value, 0.0, max_radiation)
		if old != radiation:
			EventBus.emit_player_stat_change("radiation", old, radiation)

@export_group("Drain Rates (per in-game hour)")
@export var hunger_drain_per_hour: float = 5.0
@export var thirst_drain_per_hour: float = 8.0
@export var sleep_drain_per_hour: float = 3.0
@export var stress_passive_gain_per_hour: float = 1.0  # when low stats

@export_group("Stress Thresholds")
@export var stress_hallucination_threshold: float = 60.0
@export var stress_nightmare_threshold: float = 70.0
@export var stress_hud_glitch_threshold: float = 50.0

@export_group("Movement Modifiers")
@export var base_walk_speed: float = 4.0
@export var base_sprint_speed: float = 8.0
@export var low_stamina_speed_mult: float = 0.6
@export var high_stress_speed_mult: float = 0.8

# Computed properties
func get_health_percent() -> float:
	return health / max_health

func get_stress_percent() -> float:
	return stress / max_stress

func is_critical_health() -> bool:
	return health <= max_health * 0.25

func can_sleep_safely() -> bool:
	return stress < stress_nightmare_threshold

func get_movement_speed_multiplier() -> float:
	var mult = 1.0
	if hunger < 20.0 or thirst < 20.0:
		mult *= low_stamina_speed_mult
	if stress > stress_hud_glitch_threshold:
		mult *= high_stress_speed_mult
	return mult

func _on_death() -> void:
	EventBus.emit_signal("hud_show_notification", "VITAL SIGNS CRITICAL", 5.0, "danger")
	# Death handled by PlayerController

## Apply drain based on time passed (in game hours)
func apply_time_drain(hours_passed: float) -> void:
	hunger -= hunger_drain_per_hour * hours_passed
	thirst -= thirst_drain_per_hour * hours_passed
	sleep -= sleep_drain_per_hour * hours_passed

	# Passive stress from low vitals
	var vitals_low = 0
	if hunger < 30.0: vitals_low += 1
	if thirst < 30.0: vitals_low += 1
	if sleep < 30.0: vitals_low += 1
	if vitals_low > 0:
		stress += stress_passive_gain_per_hour * hours_passed * vitals_low

## Consume item effects
func consume_food(amount: float) -> void:
	hunger += amount

func consume_water(amount: float) -> void:
	thirst += amount

func consume_medicine(health_amt: float = 0.0, stress_amt: float = 0.0) -> void:
	if health_amt > 0.0:
		health += health_amt
	if stress_amt > 0.0:
		stress -= stress_amt

func sleep_recover(hours: float) -> void:
	sleep += hours * 15.0  # 15 per hour of sleep
	if stress < stress_nightmare_threshold:
		stress -= hours * 10.0  # stress recovery only if not too high

## Item effects. Inventory.use_item() calls heal()/restore_sanity()/reduce_radiation();
## those methods did not exist, so consuming a medkit or antipsychotics raised
## "Invalid call. Nonexistent function" and the item was still consumed.
func heal(amount: float) -> void:
	health += amount

func restore_sanity(amount: float) -> void:
	sanity += amount

func reduce_radiation(amount: float) -> void:
	radiation = max(0.0, radiation - amount)

## Save / load - GameManager calls both when saving or applying a save file.
func get_save_data() -> Dictionary:
	return {
		"health": health,
		"hunger": hunger,
		"thirst": thirst,
		"sleep": sleep,
		"stress": stress,
		"sanity": sanity,
		"radiation": radiation
	}

func apply_save_data(data: Dictionary) -> void:
	health = data.get("health", health)
	hunger = data.get("hunger", hunger)
	thirst = data.get("thirst", thirst)
	sleep = data.get("sleep", sleep)
	stress = data.get("stress", stress)
	sanity = data.get("sanity", sanity)
	radiation = data.get("radiation", radiation)