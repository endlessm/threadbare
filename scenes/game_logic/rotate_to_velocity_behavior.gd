# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
@tool
class_name RotateToVelocityBehavior
extends Node
## @experimental
##
## Rotate [member node] to where the [member character] walks, according to its velocity.
##
## For example, to point the light of an enemy forward. When the character stands still, the node
## keeps its rotation.

## The rotated node.
## [br][br]
## [b]Note:[/b] If the parent node is a Node2D and this isn't set, the parent node will be
## automatically assigned to this variable.
@export var node: Node2D:
	set = _set_node

## The [member CharacterBody2D.velocity] is used to rotate the [member node].
## [br][br]
## [b]Note:[/b] If the grandparent node is a CharacterBody2D and this isn't set, the grandparent
## node will be automatically assigned to this variable.
@export var character: CharacterBody2D:
	set = _set_character

## How fast the node rotates.
@export_range(0.1, 50.0, 0.1, "or_greater", "suffix:rad/s") var turn_speed: float = 10.0


func _enter_tree() -> void:
	if not node and get_parent() is Node2D:
		node = get_parent()
	if not character and get_parent() and get_parent().get_parent() is CharacterBody2D:
		character = get_parent().get_parent()


func _ready() -> void:
	if Engine.is_editor_hint():
		set_physics_process(false)


func _physics_process(delta: float) -> void:
	if character.velocity.is_zero_approx():
		return

	node.rotation = rotate_toward(node.rotation, character.velocity.angle(), delta * turn_speed)


func _set_node(new_node: Node2D) -> void:
	node = new_node
	update_configuration_warnings()


func _set_character(new_character: CharacterBody2D) -> void:
	character = new_character
	update_configuration_warnings()


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray
	if not node:
		warnings.append("Node must be set.")
	if not character:
		warnings.append("Character must be set.")
	return warnings
