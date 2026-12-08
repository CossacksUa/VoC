extends Control

## Inventory UI - Grid-based inventory with drag & drop, tooltips, and context menus
## Integrates with Inventory resource and ItemDatabase

@onready var grid_container: GridContainer = %GridContainer
@onready var weight_bar: ProgressBar = %WeightBar
@onready var weight_label: Label = %WeightLabel
@onready var slot_count_label: Label = %SlotCountLabel
@onready var sort_dropdown: OptionButton = %SortDropdown
@onready var tooltip_panel: Panel = %TooltipPanel
@onready var tooltip_name: Label = %TooltipName
@onready var tooltip_description: Label = %TooltipDescription
@onready var tooltip_stats: VBoxContainer = %TooltipStats
@onready var tooltip_actions: HBoxContainer = %TooltipActions
@onready var context_menu: PopupMenu = %ContextMenu

var _inventory: Inventory = null
var _hovered_slot_index: int = -1
var _dragged_slot_index: int = -1
var _drag_preview: Control = null
var _is_dragging: bool = false
var _drag_start_pos: Vector2 = Vector2.ZERO

# UI Constants
const SLOT_SIZE = 64
const TOOLTIP_DELAY = 0.3

func _ready() -> void:
	_setup_ui()
	_connect_signals()
	_refresh_ui()

func _setup_ui() -> void:
	# Setup grid
	if grid_container:
		grid_container.columns = 6

	# Setup sort dropdown
	if sort_dropdown:
		sort_dropdown.clear()
		sort_dropdown.add_item("Newest", Inventory.SortMode.NEWEST)
		sort_dropdown.add_item("Name", Inventory.SortMode.NAME)
		sort_dropdown.add_item("Type", Inventory.SortMode.TYPE)
		sort_dropdown.add_item("Rarity", Inventory.SortMode.RARITY)
		sort_dropdown.add_item("Weight", Inventory.SortMode.WEIGHT)
		sort_dropdown.add_item("Value", Inventory.SortMode.VALUE)

	# Setup context menu
	if context_menu:
		context_menu.add_item("Use", 0)
		context_menu.add_item("Drop", 1)
		context_menu.add_item("Split Stack", 2)
		context_menu.add_item("Inspect", 3)
		context_menu.add_separator()
		context_menu.add_item("Destroy", 4)
		context_menu.id_pressed.connect(_on_context_menu_item.bind())

	# Hide tooltip initially
	if tooltip_panel:
		tooltip_panel.visible = false

	# Setup drag preview
	_drag_preview = Control.new()
	_drag_preview.name = "DragPreview"
	_drag_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var drag_icon = TextureRect.new()
	drag_icon.name = "Icon"
	drag_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	drag_icon.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
	_drag_preview.add_child(drag_icon)
	add_child(_drag_preview)
	_drag_preview.visible = false

func _connect_signals() -> void:
	# Inventory signals
	if _inventory:
		# No .bind() here: weight_changed passes (current, max), and a bound callable
		# could not be disconnected again either.
		_inventory.inventory_changed.connect(_refresh_ui)
		_inventory.weight_changed.connect(_update_weight_bar)
		_inventory.slot_updated.connect(_on_slot_updated)

	# Sort dropdown
	if sort_dropdown:
		sort_dropdown.item_selected.connect(_on_sort_changed.bind())

	# Tooltip timer
	var tooltip_timer = Timer.new()
	tooltip_timer.wait_time = TOOLTIP_DELAY
	tooltip_timer.one_shot = true
	tooltip_timer.timeout.connect(_show_tooltip.bind())
	add_child(tooltip_timer)
	set("_tooltip_timer", tooltip_timer)

func set_inventory(inventory: Inventory) -> void:
	if _inventory == inventory:
		return

	# Disconnect old
	if _inventory:
		_inventory.inventory_changed.disconnect(_refresh_ui)
		_inventory.weight_changed.disconnect(_update_weight_bar)
		_inventory.slot_updated.disconnect(_on_slot_updated)

	_inventory = inventory

	# Connect new
	if _inventory:
		_inventory.inventory_changed.connect(_refresh_ui)
		_inventory.weight_changed.connect(_update_weight_bar)
		_inventory.slot_updated.connect(_on_slot_updated)

	_refresh_ui()

func _refresh_ui() -> void:
	if not _inventory or not grid_container:
		return

	# Clear existing slots. queue_free() alone keeps the old nodes in the tree until
	# the end of the frame, so the fresh slots created below collided with their
	# names ("Slot_0" became "Slot_0@2") and every lookup returned the dead node.
	for child in grid_container.get_children():
		if child.name.begins_with("Slot_"):
			grid_container.remove_child(child)
			child.queue_free()

	# Create slot UI for each slot
	for i in range(_inventory.max_slots):
		var slot_data = _inventory.get_slot(i)
		var slot_ui = _create_slot_ui(i, slot_data)
		slot_ui.name = "Slot_%d" % i
		grid_container.add_child(slot_ui)

	_update_weight_bar()
	_update_slot_count()

func _create_slot_ui(index: int, slot_data: Dictionary) -> Control:
	var slot = PanelContainer.new()
	slot.name = "Slot_%d" % index
	slot.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
	# Godot 4: "theme_override_constants" cannot be assigned as a dictionary.
	for side in ["margin_top", "margin_bottom", "margin_left", "margin_right"]:
		slot.add_theme_constant_override(side, 2)

	var vbox = VBoxContainer.new()
	vbox.name = "Content"
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	slot.add_child(vbox)

	var icon = TextureRect.new()
	icon.name = "Icon"
	icon.custom_minimum_size = Vector2(SLOT_SIZE - 8, SLOT_SIZE - 8)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_PASS
	vbox.add_child(icon)

	var count_label = Label.new()
	count_label.name = "Count"
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	count_label.add_theme_font_size_override("font_size", 14)
	count_label.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	count_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	count_label.add_theme_constant_override("outline_size", 2)
	count_label.mouse_filter = Control.MOUSE_FILTER_PASS
	vbox.add_child(count_label)

	# Set data
	slot.set_meta("slot_index", index)
	_update_slot_visual(slot, slot_data)

	# Connect mouse signals
	slot.gui_input.connect(_on_slot_gui_input.bind(index))
	slot.mouse_entered.connect(_on_slot_entered.bind(index))
	slot.mouse_exited.connect(_on_slot_exited.bind(index))

	return slot

func _update_slot_visual(slot: Control, slot_data: Dictionary) -> void:
	# Icon and Count live inside the slot's Content VBox, not directly under it:
	# "slot.get_node('Icon')" raised "Node not found" and no slot ever drew.
	var icon: TextureRect = slot.get_node_or_null("Content/Icon")
	var count_label: Label = slot.get_node_or_null("Content/Count")
	if icon == null or count_label == null:
		return

	if slot_data.item:
		if slot_data.item.icon:
			icon.texture = slot_data.item.icon
		else:
			# Fallback: colored rect based on type
			icon.texture = _get_type_fallback_icon(slot_data.item.item_type)

		# Rarity border
		var rarity_colors = {
			ItemData.Rarity.COMMON: Color(0.7, 0.7, 0.7, 1),
			ItemData.Rarity.UNCOMMON: Color(0.1, 0.8, 0.1, 1),
			ItemData.Rarity.RARE: Color(0.1, 0.5, 1.0, 1),
			ItemData.Rarity.EPIC: Color(0.7, 0.2, 1.0, 1),
			ItemData.Rarity.LEGENDARY: Color(1.0, 0.7, 0.1, 1)
		}
		var border_color = rarity_colors.get(slot_data.item.rarity, Color(1, 1, 1, 1))
		slot.add_theme_color_override("border_color", border_color)

		if slot_data.count > 1:
			count_label.text = str(slot_data.count)
			count_label.visible = true
		else:
			count_label.visible = false
	else:
		icon.texture = null
		count_label.visible = false
		slot.add_theme_color_override("border_color", Color(0.3, 0.3, 0.3, 1))

## Receives (current, max) from Inventory.weight_changed; both are re-read from the
## inventory, so the parameters are only there to match the signal (the old
## zero-argument signature raised "Method expected 0 argument(s), but called with 2").
func _update_weight_bar(_current: float = 0.0, _max: float = 0.0) -> void:
	if not _inventory or not weight_bar or not weight_label:
		return
	var current = _inventory.get_current_weight()
	var max_w = _inventory.max_weight
	weight_bar.max_value = max_w
	weight_bar.value = current
	var pct = (current / max_w * 100.0) if max_w > 0 else 0.0
	weight_label.text = "%.1f / %.1f kg (%.0f%%)" % [current, max_w, pct]
	# Color coding
	if pct >= 90:
		weight_bar.add_theme_color_override("fill_color", Color(1, 0.2, 0.2, 1))
	elif pct >= 70:
		weight_bar.add_theme_color_override("fill_color", Color(1, 0.7, 0.1, 1))
	else:
		weight_bar.add_theme_color_override("fill_color", Color(0.2, 0.8, 0.2, 1))

func _update_slot_count() -> void:
	if not _inventory or not slot_count_label:
		return
	var used = _inventory.max_slots - _inventory.get_free_slots_count()
	slot_count_label.text = "Slots: %d/%d" % [used, _inventory.max_slots]

func _get_type_fallback_icon(item_type: int) -> Texture2D:
	# Create procedural icon based on type
	var img = Image.create_empty(SLOT_SIZE - 8, SLOT_SIZE - 8, false, Image.FORMAT_RGBA8)
	var colors = {
		ItemData.ItemType.FOOD: Color(0.8, 0.4, 0.1, 1),
		ItemData.ItemType.WATER: Color(0.2, 0.6, 1.0, 1),
		ItemData.ItemType.MEDICINE: Color(1.0, 0.2, 0.2, 1),
		ItemData.ItemType.COMPONENT: Color(0.6, 0.6, 0.7, 1),
		ItemData.ItemType.TOOL: Color(0.7, 0.7, 0.3, 1),
		ItemData.ItemType.WEAPON: Color(0.5, 0.2, 0.2, 1),
		ItemData.ItemType.KEY: Color(1.0, 0.8, 0.1, 1),
		ItemData.ItemType.DATA_DISK: Color(0.2, 0.8, 0.8, 1),
		ItemData.ItemType.AMMO: Color(0.8, 0.3, 0.3, 1),
		ItemData.ItemType.FILTER: Color(0.3, 0.5, 0.3, 1),
		ItemData.ItemType.BATTERY: Color(1.0, 0.9, 0.1, 1)
	}
	var col = colors.get(item_type, Color(0.5, 0.5, 0.5, 1))
	img.fill(col)
	var tex = ImageTexture.create_from_image(img)
	return tex

# ===== INPUT HANDLING =====
func _on_slot_gui_input(event: InputEvent, slot_index: int) -> void:
	if not _inventory:
		return

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_on_slot_left_press(slot_index, event.position)
			else:
				_on_slot_left_release(slot_index, event.position)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			_on_slot_right_click(slot_index, event.position)

	elif event is InputEventMouseMotion:
		if _is_dragging:
			_update_drag_preview(event.position)

func _on_slot_left_press(slot_index: int, pos: Vector2) -> void:
	var slot_data = _inventory.get_slot(slot_index)
	if not slot_data.item:
		return

	_dragged_slot_index = slot_index
	_drag_start_pos = pos
	_is_dragging = false  # Wait for drag threshold

	# Start tooltip timer
	var tooltip_timer = get("_tooltip_timer")
	if tooltip_timer:
		tooltip_timer.stop()

func _on_slot_left_release(slot_index: int, pos: Vector2) -> void:
	if _dragged_slot_index < 0:
		return

	var drag_distance = (_drag_start_pos - pos).length()
	if drag_distance < 5 and not _is_dragging:
		# Click without drag - select/use
		_on_slot_click(slot_index)
	else:
		# Drag ended - try to drop
		if _is_dragging:
			_try_drop_item(slot_index)

	_end_drag()

func _on_slot_click(slot_index: int) -> void:
	var slot_data = _inventory.get_slot(slot_index)
	if not slot_data.item:
		return

	# Show context menu
	if context_menu:
		context_menu.set_meta("slot_index", slot_index)
		var item = slot_data.item
		context_menu.set_item_disabled(0, not item.consumable)  # Use
		context_menu.set_item_disabled(1, false)  # Drop
		context_menu.set_item_disabled(2, slot_data.count <= 1)  # Split
		context_menu.set_item_disabled(3, false)  # Inspect
		context_menu.set_item_disabled(4, false)  # Destroy
		context_menu.popup()  # Godot 4: popup_() no longer exists

func _on_slot_right_click(slot_index: int, pos: Vector2) -> void:
	_on_slot_click(slot_index)

func _on_slot_entered(slot_index: int) -> void:
	_hovered_slot_index = slot_index
	var tooltip_timer = get("_tooltip_timer")
	if tooltip_timer:
		tooltip_timer.start()

func _on_slot_exited(slot_index: int) -> void:
	if _hovered_slot_index == slot_index:
		_hovered_slot_index = -1
	var tooltip_timer = get("_tooltip_timer")
	if tooltip_timer:
		tooltip_timer.stop()
	_hide_tooltip()

func _show_tooltip() -> void:
	if _hovered_slot_index < 0 or not _inventory:
		return

	var slot_data = _inventory.get_slot(_hovered_slot_index)
	if not slot_data.item:
		return

	var item = slot_data.item
	tooltip_name.text = item.display_name
	tooltip_description.text = item.description

	# Clear old stats
	for child in tooltip_stats.get_children():
		child.queue_free()

	# Add stat lines
	var stats = []
	if item.health_restore > 0:
		stats.append("Health: +%.0f" % item.health_restore)
	if item.hunger_restore > 0:
		stats.append("Hunger: +%.0f" % item.hunger_restore)
	if item.thirst_restore > 0:
		stats.append("Thirst: +%.0f" % item.thirst_restore)
	if item.stress_reduce > 0:
		stats.append("Stress: -%.0f" % item.stress_reduce)
	if item.sanity_restore > 0:
		stats.append("Sanity: +%.0f" % item.sanity_restore)
	if item.radiation_reduce > 0:
		stats.append("Radiation: -%.0f" % item.radiation_reduce)

	stats.append("Weight: %.2f kg" % item.weight)
	stats.append("Value: %d credits" % item.value)
	stats.append("Stack: %d/%d" % [slot_data.count, item.max_stack])

	for stat in stats:
		var label = Label.new()
		label.text = stat
		label.add_theme_font_size_override("font_size", 13)
		label.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8, 1))
		tooltip_stats.add_child(label)

	# Show actions
	for child in tooltip_actions.get_children():
		child.queue_free()

	if item.consumable:
		var btn_use = Button.new()
		btn_use.text = "Use"
		btn_use.custom_minimum_size = Vector2(80, 30)
		btn_use.pressed.connect(_tooltip_use_item.bind(_hovered_slot_index))
		tooltip_actions.add_child(btn_use)

	if slot_data.count > 1:
		var btn_split = Button.new()
		btn_split.text = "Split"
		btn_split.custom_minimum_size = Vector2(80, 30)
		btn_split.pressed.connect(_tooltip_split_stack.bind(_hovered_slot_index))
		tooltip_actions.add_child(btn_split)

	var btn_drop = Button.new()
	btn_drop.text = "Drop"
	btn_drop.custom_minimum_size = Vector2(80, 30)
	btn_drop.pressed.connect(_tooltip_drop_item.bind(_hovered_slot_index))
	tooltip_actions.add_child(btn_drop)

	# Position tooltip near mouse
	tooltip_panel.visible = true
	tooltip_panel.global_position = get_viewport().get_mouse_position() + Vector2(16, 16)

	# Keep on screen
	var viewport_size = get_viewport_rect().size
	var tooltip_size = tooltip_panel.get_combined_minimum_size()
	if tooltip_panel.global_position.x + tooltip_size.x > viewport_size.x:
		tooltip_panel.global_position.x = viewport_size.x - tooltip_size.x - 16
	if tooltip_panel.global_position.y + tooltip_size.y > viewport_size.y:
		tooltip_panel.global_position.y = viewport_size.y - tooltip_size.y - 16

func _hide_tooltip() -> void:
	if tooltip_panel:
		tooltip_panel.visible = false

func _tooltip_use_item(slot_index: int) -> void:
	if _inventory:
		_inventory.use_item(slot_index, get_tree().current_scene.get_node_or_null("Player"))
	_hide_tooltip()

func _tooltip_split_stack(slot_index: int) -> void:
	_show_split_stack_dialog(slot_index)
	_hide_tooltip()

func _tooltip_drop_item(slot_index: int) -> void:
	if _inventory:
		var player = get_tree().current_scene.get_node_or_null("Player")
		if player:
			var drop_pos = player.global_position + player.global_transform.basis.z * -2
			drop_pos.y += 1
			_inventory.drop_item(slot_index, drop_pos)
	_hide_tooltip()

func _on_context_menu_item(item_id: int) -> void:
	var slot_index = context_menu.get_meta("slot_index", -1)
	if slot_index < 0 or not _inventory:
		return

	var slot_data = _inventory.get_slot(slot_index)
	if not slot_data.item:
		return

	match item_id:
		0:  # Use
			_inventory.use_item(slot_index, get_tree().current_scene.get_node_or_null("Player"))
		1:  # Drop
			var player = get_tree().current_scene.get_node_or_null("Player")
			if player:
				var drop_pos = player.global_position + player.global_transform.basis.z * -2
				drop_pos.y += 1
				_inventory.drop_item(slot_index, drop_pos)
		2:  # Split Stack
			_show_split_stack_dialog(slot_index)
		3:  # Inspect
			_show_inspect_dialog(slot_index)
		4:  # Destroy
			_inventory.remove_from_slot(slot_index, slot_data.count)
			EventBus.emit_signal("play_sfx", "destroy_item", Vector3.ZERO)

	context_menu.set_meta("slot_index", -1)

# ===== DRAG & DROP =====
func _try_drop_item(target_slot_index: int) -> void:
	if _dragged_slot_index < 0 or _dragged_slot_index == target_slot_index:
		return

	var from_slot = _inventory.get_slot(_dragged_slot_index)
	var to_slot = _inventory.get_slot(target_slot_index)

	if not from_slot.item:
		return

	# If target empty, move
	if not to_slot.item:
		_inventory.move_item(_dragged_slot_index, target_slot_index)
		return

	# If same item, try to stack
	if to_slot.item.item_id == from_slot.item.item_id:
		_inventory.move_item(_dragged_slot_index, target_slot_index)
		return

	# Different items - swap
	_inventory.swap_items(_dragged_slot_index, target_slot_index)

func _update_drag_preview(mouse_pos: Vector2) -> void:
	if not _drag_preview or _dragged_slot_index < 0:
		return

	if not _is_dragging:
		# Check drag threshold
		if (_drag_start_pos - mouse_pos).length() > 5:
			_is_dragging = true
			var slot_data = _inventory.get_slot(_dragged_slot_index)
			if slot_data.item:
				var drag_icon = _drag_preview.get_node("Icon")
				if slot_data.item.icon:
					drag_icon.texture = slot_data.item.icon
				else:
					drag_icon.texture = _get_type_fallback_icon(slot_data.item.item_type)
				_drag_preview.visible = true
			_hide_tooltip()
			return
		else:
			return

	_drag_preview.global_position = mouse_pos - Vector2(SLOT_SIZE / 2, SLOT_SIZE / 2)

func _end_drag() -> void:
	_dragged_slot_index = -1
	_is_dragging = false
	if _drag_preview:
		_drag_preview.visible = false
		var drag_icon = _drag_preview.get_node("Icon")
		drag_icon.texture = null

func _on_slot_updated(slot_index: int) -> void:
	if not grid_container:
		return
	var slot_ui = grid_container.find_child("Slot_%d" % slot_index)
	if slot_ui:
		var slot_data = _inventory.get_slot(slot_index)
		_update_slot_visual(slot_ui, slot_data)

func _on_sort_changed(index: int) -> void:
	if not _inventory:
		return
	var sort_mode = sort_dropdown.get_item_metadata(index)
	_inventory.sort(sort_mode)

func _input(event: InputEvent) -> void:
	# While the inventory is open the tree is PAUSED, so the player cannot read
	# input any more: the screen has to close itself (process_mode = ALWAYS).
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_TAB or event.keycode == KEY_ESCAPE:
			close_screen()
			get_viewport().set_input_as_handled()

## Hides the screen and lifts the pause it was opened with.
func close_screen() -> void:
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_tree().paused = false
	EventBus.emit_signal("inventory_closed")

func _process(delta: float) -> void:
	# Update tooltip position if visible
	if tooltip_panel and tooltip_panel.visible:
		tooltip_panel.global_position = get_viewport().get_mouse_position() + Vector2(16, 16)

# ===== DIALOGS =====
func _show_split_stack_dialog(slot_index: int) -> void:
	if not _inventory:
		return
	var slot_data = _inventory.get_slot(slot_index)
	if not slot_data.item or slot_data.count <= 1:
		return

	# Create dialog
	var dialog = AcceptDialog.new()
	dialog.title = "Split Stack: %s" % slot_data.item.display_name
	dialog.ok_button_text = "Split"
	dialog.cancel_button_text = "Cancel"
	dialog.min_size = Vector2(300, 150)

	var vbox = VBoxContainer.new()
	dialog.add_child(vbox)

	var info_label = Label.new()
	info_label.text = "Total: %d (max stack: %d)" % [slot_data.count, slot_data.item.max_stack]
	vbox.add_child(info_label)

	var hbox = HBoxContainer.new()
	vbox.add_child(hbox)

	var count_label = Label.new()
	count_label.text = "Amount to split:"
	hbox.add_child(count_label)

	var spin_box = SpinBox.new()
	spin_box.min_value = 1
	spin_box.max_value = slot_data.count - 1
	spin_box.value = slot_data.count / 2
	spin_box.step = 1
	hbox.add_child(spin_box)

	var error_label = Label.new()
	error_label.add_theme_color_override("font_color", Color(1, 0.3, 0.3, 1))
	error_label.visible = false
	vbox.add_child(error_label)

	dialog.confirmed.connect(_on_split_confirmed.bind(slot_index, spin_box, error_label, dialog))
	dialog.popup_centered()

func _on_split_confirmed(slot_index: int, spin_box: SpinBox, error_label: Label, dialog: AcceptDialog) -> void:
	var amount = int(spin_box.value)
	if amount <= 0 or amount >= _inventory.get_slot(slot_index).count:
		error_label.text = "Invalid amount"
		error_label.visible = true
		return

	# Find first free slot
	var target_slot = -1
	for i in range(_inventory.max_slots):
		var slot = _inventory.get_slot(i)
		if not slot.item:
			target_slot = i
			break

	if target_slot < 0:
		error_label.text = "No free slots"
		error_label.visible = true
		return

	if _inventory.move_item(slot_index, target_slot, amount):
		dialog.queue_free()
	else:
		error_label.text = "Failed to split"
		error_label.visible = true

func _show_inspect_dialog(slot_index: int) -> void:
	if not _inventory:
		return
	var slot_data = _inventory.get_slot(slot_index)
	if not slot_data.item:
		return

	# Create inspect dialog using AcceptDialog with custom content
	var dialog = AcceptDialog.new()
	dialog.title = "Inspect: %s" % slot_data.item.display_name
	dialog.min_size = Vector2(600, 400)
	dialog.hide_ok_button = true  # We'll add our own close button

	var vbox = VBoxContainer.new()
	vbox.custom_minimum_size = Vector2(580, 380)
	dialog.add_child(vbox)

	# Item icon
	var icon = TextureRect.new()
	icon.custom_minimum_size = Vector2(128, 128)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if slot_data.item.icon:
		icon.texture = slot_data.item.icon
	vbox.add_child(icon)

	# Name and type
	var name_label = Label.new()
	name_label.text = slot_data.item.display_name
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 24)
	vbox.add_child(name_label)

	var type_label = Label.new()
	type_label.text = "Type: %s | Rarity: %s | Weight: %.2f kg" % [
		ItemData.ItemType.keys()[slot_data.item.item_type],
		ItemData.Rarity.keys()[slot_data.item.rarity],
		slot_data.item.weight
	]
	type_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	type_label.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8, 1))
	vbox.add_child(type_label)

	# Description
	var desc_label = Label.new()
	desc_label.text = slot_data.item.description
	desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_label.custom_minimum_size = Vector2(500, 0)
	vbox.add_child(desc_label)

	# Lore text for data disks
	if slot_data.item.item_type == ItemData.ItemType.DATA_DISK and slot_data.item.has_method("get_lore_text"):
		var lore_label = Label.new()
		lore_label.text = slot_data.item.get_lore_text()
		lore_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lore_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lore_label.add_theme_font_size_override("font_size", 14)
		lore_label.add_theme_color_override("font_color", Color(0.7, 0.9, 1.0, 1))
		lore_label.custom_minimum_size = Vector2(500, 0)
		vbox.add_child(lore_label)

	# Close button
	var close_btn = Button.new()
	close_btn.text = "Close"
	close_btn.custom_minimum_size = Vector2(100, 40)
	close_btn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	close_btn.pressed.connect(dialog.queue_free.bind())
	vbox.add_child(close_btn)
