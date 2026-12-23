# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
extends VBoxContainer


func _ready() -> void:
	visibility_changed.connect(_on_visibility_changed)
	rebuild()


func _on_visibility_changed() -> void:
	if visible:
		rebuild()


func rebuild() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()

	var helper := GameState.global.helper
	var button_group := ButtonGroup.new()

	var none_button := _add_button("None", helper == null, button_group)
	none_button.pressed.connect(_on_none_button_pressed)

	for helper_type: InventoryItem.ItemType in InventoryItem.ItemType.values():
		var is_current := helper != null and helper.helper_type == helper_type
		var type_name := InventoryItem.with_type(helper_type).type_name()
		var type_button := _add_button(type_name, is_current, button_group)
		type_button.pressed.connect(_on_type_button_pressed.bind(helper_type))


func _add_button(text: String, is_current: bool, button_group: ButtonGroup) -> CheckButton:
	var button := CheckButton.new()
	button.text = text
	button.button_group = button_group
	button.button_pressed = is_current
	add_child(button)
	return button


func _on_none_button_pressed() -> void:
	GameState.global.clear_help()
	GameState.save()


## Pressing the current type again grants another random threadling of that type.
func _on_type_button_pressed(helper_type: InventoryItem.ItemType) -> void:
	GameState.global.obtain_help(helper_type, randi())
	GameState.save()
