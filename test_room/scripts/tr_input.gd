class_name TrInput
extends RefCounted

## Registers the sandbox input actions fully in code, so project.godot and the
## InputMap of the main game stay untouched (see requirement "no autoload / no
## InputMap changes"). Call TrInput.register_actions() once, from the root scene.
##
## Letters/digits are bound by physical_keycode (layout independent: WASD stays
## under the same fingers on AZERTY/QWERTZ). Modifiers are bound by keycode,
## because KEY_SHIFT/KEY_CTRL are special "either side" keycodes.

const PREFIX := "tr_"

const PHYSICAL_ACTIONS := {
	"tr_forward": KEY_W,
	"tr_back": KEY_S,
	"tr_left": KEY_A,
	"tr_right": KEY_D,
	"tr_jump": KEY_SPACE,
	"tr_interact": KEY_E,
	"tr_inventory": KEY_TAB,
	"tr_flashlight": KEY_F,
	"tr_debug": KEY_F3,
	"tr_ui_close": KEY_ESCAPE,
}

const KEYCODE_ACTIONS := {
	"tr_sprint": KEY_SHIFT,
	"tr_crouch": KEY_CTRL,
}

## Creates every tr_* action if it does not exist yet, and binds its default key
## only when the action has no events (idempotent, so re-running is harmless).
static func register_actions() -> void:
	for action: String in PHYSICAL_ACTIONS:
		_add_if_missing(action)
		if InputMap.action_get_events(action).is_empty():
			var event := InputEventKey.new()
			event.physical_keycode = PHYSICAL_ACTIONS[action]
			InputMap.action_add_event(action, event)
	for action: String in KEYCODE_ACTIONS:
		_add_if_missing(action)
		if InputMap.action_get_events(action).is_empty():
			var event := InputEventKey.new()
			event.keycode = KEYCODE_ACTIONS[action]
			InputMap.action_add_event(action, event)

static func _add_if_missing(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)

## Human readable key list of an action, for HUD hints.
static func key_hint(action: String) -> String:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key: InputEventKey = event
			return OS.get_keycode_string(key.physical_keycode if key.physical_keycode != 0 else key.keycode)
	return "?"
