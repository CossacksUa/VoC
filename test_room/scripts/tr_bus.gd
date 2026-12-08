class_name TrBus
extends Node

## Signal hub + UI lock for the sandbox. Lives in test_room.tscn as the node
## "TrBus" and is handed to the player and to every station through the
## @export "bus" property, with the "tr_bus" group as a fallback lookup.
##
## The real game does this with the EventBus autoload; the sandbox must run on
## its own, so the same idea is repeated here as a plain scene node.
##
## Most signals are emitted by the other sandbox nodes (TrState, stations, UI),
## so the "declared but never used" warning is silenced here on purpose.

@warning_ignore_start("unused_signal")

signal stat_changed(stat: StringName, value: float, max_value: float)
signal time_changed(day: int, hour: float)
signal day_changed(day: int)
signal prompt_changed(text: String)
signal notify(text: String, color: Color)
signal interaction_performed(id: String)
signal sleep_started(hours: float)
signal sleep_progress(progress: float)
signal sleep_finished()
signal terminal_opened()
signal terminal_closed()
signal debug_toggled(open: bool)
signal ui_block_changed(blocked: bool, owner_id: String)

@warning_ignore_restore("unused_signal")

## "" means nothing holds the UI; otherwise the owner name ("terminal", "bed", "debug").
var _ui_owner: String = ""

func _enter_tree() -> void:
	add_to_group("tr_bus")

## Takes the UI lock (mouse look and movement stop). The last caller wins.
func ui_lock(owner_id: String) -> void:
	_ui_owner = owner_id
	ui_block_changed.emit(true, owner_id)

## Releases the lock, but only if the caller is the current owner.
func ui_unlock(owner_id: String) -> void:
	if _ui_owner == owner_id:
		_ui_owner = ""
		ui_block_changed.emit(false, "")

func is_ui_locked() -> bool:
	return _ui_owner != ""

func get_ui_owner() -> String:
	return _ui_owner

## Shortcut for a HUD notification.
func note(text: String, color: Color = Color.WHITE) -> void:
	notify.emit(text, color)
