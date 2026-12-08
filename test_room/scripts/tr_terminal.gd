class_name TrTerminal
extends TrInteractable

## Terminal station (stage 4+). Owns the CRT console (ui/tr_terminal_ui.gd) as a
## child CanvasLayer, so the station stays self-contained: drop it into any scene
## and it works, remove it and nothing else breaks.

@export var screen_color: Color = Color(0.12, 0.85, 0.4)

var ui: TrTerminalUI

func _ready() -> void:
	super()
	prompt_text = "[E] Термінал"
	_apply_screen_glow()
	ui = TrTerminalUI.new()
	ui.name = "TrTerminalUI"
	ui.setup(state, bus)
	add_child(ui)

func get_prompt() -> String:
	if ui != null and ui.is_open():
		return "Термінал (Esc — вийти)"
	return prompt_text

@warning_ignore("unused_parameter")
func interact(player: Node3D) -> void:
	if ui == null:
		return
	if ui.is_open():
		ui.close()
	else:
		ui.open()

func _apply_screen_glow() -> void:
	var mesh := get_node_or_null("Screen")
	if mesh == null:
		return
	var material := StandardMaterial3D.new()
	material.albedo_color = screen_color.darkened(0.75)
	material.emission_enabled = true
	material.emission = screen_color
	material.emission_energy_multiplier = 1.6
	mesh.material = material
