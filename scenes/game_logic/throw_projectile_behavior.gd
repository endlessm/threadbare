# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
@tool
class_name ThrowProjectileBehavior
extends Node2D
## @experimental
##
## Behavior to throw [Projectile]s.
##
## It throws from its own position, so place it where the projectiles come out, for example the
## hand of a character. It doesn't need a character: a level can place it anywhere and connect a
## [signal Timer.timeout] signal to [method throw].
## [br][br]
## Each projectile gets a direction and the [member projectile_properties]. A game logic or
## a level script can change each throw through the signals: [signal about_to_throw] to change
## the [member projectile_scene], and [signal projectile_created] to change the projectile, for
## example its [member Projectile.label] and [member Projectile.color].
## [br][br]
## In a fill-matching game, [FillGameLogic] does that for the behaviors in the [constant GROUP]
## group, which all of them join. Connect its [signal FillGameLogic.started] signal to
## [method Timer.start] and its [signal FillGameLogic.goal_reached] signal to
## [method Timer.stop].

## Emitted when throwing, before instantiating [member projectile_scene], so it can be changed
## for this throw.
signal about_to_throw

## Emitted when throwing, with the [param projectile] set up but not added to the scene yet,
## so it can be changed.
signal projectile_created(projectile: Projectile)

## Controls where the projectile instances will be added.
enum AddMode {
	## Add projectiles as child of the reference node.
	CHILD_OF_REFERENCE,
	## Add projectiles to the current scene root.
	CHILD_OF_ROOT,
}

## The group that every ThrowProjectileBehavior joins when the game runs.
const GROUP := &"throw_projectile_behaviors"

## The scene to instantiate when throwing a projectile. Its root node must be a [Projectile].
@export var projectile_scene: PackedScene:
	set = _set_projectile_scene

## The speed, duration and other properties of each [Projectile] thrown. If it's not set,
## the projectiles get the defaults of [ProjectileProperties].
@export var projectile_properties: ProjectileProperties

## The target to aim the throw. It can be left unset when calling [method throw_at] instead.
@export var target: Node2D

## The projectile will be instantiated at this distance from this node,
## in the direction of the [member target].
@export_range(0., 100., 1., "or_greater", "suffix:m") var distance: float = 100.0

## Where to add the projectiles.
@export var add_mode: AddMode:
	set = _set_add_mode

## Projectiles may be added as children of this node depending on [member add_mode].
## [br][br]
## [b]Note:[/b] If there is a grandparent node and this isn't set,
## the grandparent node will be automatically assigned to this variable.
@export var reference: Node2D:
	set = _set_reference


func _set_projectile_scene(new_value: PackedScene) -> void:
	projectile_scene = new_value
	update_configuration_warnings()


func _set_add_mode(new_value: AddMode) -> void:
	add_mode = new_value
	update_configuration_warnings()
	notify_property_list_changed()


func _set_reference(new_value: Node2D) -> void:
	reference = new_value
	update_configuration_warnings()


func _enter_tree() -> void:
	if not reference and get_parent() and get_parent().get_parent() is Node2D:
		reference = get_parent().get_parent()
	if not Engine.is_editor_hint():
		add_to_group(GROUP)


func _validate_property(property: Dictionary) -> void:
	match property["name"]:
		"reference":
			if add_mode == AddMode.CHILD_OF_ROOT:
				property.usage |= PROPERTY_USAGE_READ_ONLY


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray
	if add_mode == AddMode.CHILD_OF_REFERENCE and not reference:
		warnings.append("Reference node must be set if Add Mode is Child of Reference")
	if not projectile_scene:
		warnings.append("Projectile Scene must be set")
	return warnings


## Throw a projectile at the [member target].
## [br][br]
## Hint: You can connect a [signal Timer.timeout] signal to this method
## for periodic throws.
func throw() -> void:
	throw_at(target)


## Instantiate a projectile, aim it at [param throw_target] and add it to the scene. Return the
## projectile, or null if it couldn't be thrown.
func throw_at(throw_target: Node2D) -> Projectile:
	if not is_instance_valid(throw_target):
		push_warning(self, " has no target to throw at")
		return null

	about_to_throw.emit()
	if not projectile_scene:
		push_warning(self, " has no projectile scene")
		return null
	var instance := projectile_scene.instantiate()
	var projectile := instance as Projectile
	if not projectile:
		push_error(self, " can only throw Projectile scenes, not ", projectile_scene.resource_path)
		instance.free()
		return null

	var direction := global_position.direction_to(throw_target.global_position)
	projectile.global_position = global_position + direction * distance
	_setup_projectile(projectile, direction, throw_target)
	projectile_created.emit(projectile)

	match add_mode:
		AddMode.CHILD_OF_REFERENCE:
			reference.add_child(projectile)
		AddMode.CHILD_OF_ROOT:
			get_tree().current_scene.add_child(projectile)
	return projectile


func _setup_projectile(projectile: Projectile, direction: Vector2, throw_target: Node2D) -> void:
	# The projectile applies its impulse when it's ready, from its direction and speed.
	projectile.direction = direction
	if not projectile_properties:
		projectile_properties = ProjectileProperties.new()
	projectile_properties.apply_to(projectile, throw_target)
