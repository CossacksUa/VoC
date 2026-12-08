class_name TrBed
extends TrInteractable

## Bed station (stage 3): hold nothing, just press E.
## Fades to black through the HUD, pushes the clock ~7 h forward in a few real
## seconds, restores energy and lets hunger/thirst keep draining (the need grows).
## Refuses to sleep while the player is still rested - with a HUD message.

@export var sleep_hours: float = 7.0
## Clock granularity of one step and how long that step takes in real time.
@export var step_hours: float = 0.25
@export var step_seconds: float = 0.1
@export var cooldown_after_wake: float = 1.0

var _busy: bool = false
var _sleeping: bool = false

func _ready() -> void:
	super()
	prompt_text = "[E] Спати"

func get_prompt() -> String:
	if _sleeping:
		return "Сон…"
	if state != null and not state.can_sleep():
		return "[E] Спати (ще зарано)"
	return "[E] Спати"

@warning_ignore("unused_parameter")
func interact(player: Node3D) -> void:
	if _busy or state == null or bus == null:
		return
	if not state.can_sleep():
		bus.note(
			"Ще зарано спати: відпочинок потрібен при енергії до %d%%. Зараз %d%%." % [
				int(state.sleep_max_energy), int(state.get_stat(&"energy")),
			],
			Color(1.0, 0.82, 0.4)
		)
		return
	_sleep_sequence()

func _sleep_sequence() -> void:
	_busy = true
	_sleeping = true
	bus.ui_lock("bed")
	# The bed drives the clock itself, so automatic drain must stand aside.
	state.sleeping = true
	bus.sleep_started.emit(sleep_hours)
	await get_tree().create_timer(0.6).timeout

	var steps: int = maxi(1, int(round(sleep_hours / step_hours)))
	for i in range(steps):
		state.apply_sleep_step(sleep_hours / float(steps))
		bus.sleep_progress.emit(float(i + 1) / float(steps))
		await get_tree().create_timer(step_seconds).timeout

	state.sleeping = false
	state.slept_once = true
	_sleeping = false
	bus.sleep_finished.emit()
	bus.ui_unlock("bed")
	bus.note("Прокинулись. День %d, %s" % [state.day, state.get_time_text()], Color(0.7, 1.0, 0.7))
	await get_tree().create_timer(cooldown_after_wake).timeout
	_busy = false
