# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
@tool
class_name FollowWalkBehavior
extends BaseCharacterBehavior
## @experimental
##
## Make the character follow a target.
##
## The character retargets after traveling [member travel_distance],
## or when it gets stuck colliding with something, or when a new target
## is set.

## Emitted when [member target] becomes reached or not.
signal target_reached_changed(is_reached: bool)

## Emitted when [member is_stuck] changes.
signal stuck_changed(is_stuck: bool)

## Parameters controlling the speed at which this character walks. If unset, the default values of
## [CharacterSpeeds] are used.
@export var speeds: CharacterSpeeds

## The target to follow.
@export var target: Node2D:
	set = _set_target

## How smooth or sharp is the change of direction.
## Close to zero: smooth.
## Close to one: sharp (immediate).
@export_range(0.1, 1.0, 0.1, "suffix:m") var direction_weight: float = 0.2

## The distance to travel between retargetting.
## If zero, it will constantly retarget.
@export_range(0, 100, 1, "or_greater", "suffix:m") var travel_distance: float = 50.0

## How close should the character be from the target to emit the [signal target_reached_changed]
## signal.
## Note that this distance should be big enough to consider the collision shapes of both
## the target and this character, if they are set to collide, otherwise the
## [signal target_reached_changed] signal may not be ever emitted.
@export_range(0, 400, 1, "or_greater", "suffix:m") var target_reached_distance: float = 200.0

## If the character should stop walking when reaching the target,
## besides emitting [signal target_reached_changed].
@export var stop_when_reached: bool = true

## The current direction as a unit Vector2.
var direction: Vector2

## The current distance travelled since last direction update.
var distance: float = 0

## True if the character has reached the target.
var is_target_reached: bool:
	set = _set_is_target_reached

## True if the character collides and can't walk faster than [member CharacterSpeeds.stuck_speed].
var is_stuck: bool:
	set = _set_is_stuck


func _set_target(new_target: Node2D) -> void:
	target = new_target
	update_configuration_warnings()
	if target and character:
		_update_direction()


func _set_is_target_reached(new_is_target_reached: bool) -> void:
	if is_target_reached == new_is_target_reached:
		return
	is_target_reached = new_is_target_reached
	target_reached_changed.emit(is_target_reached)


func _set_is_stuck(new_is_stuck: bool) -> void:
	if is_stuck == new_is_stuck:
		return
	is_stuck = new_is_stuck
	stuck_changed.emit(is_stuck)


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := super._get_configuration_warnings()
	if not target:
		warnings.append("Target property must be set.")
	return warnings


func _update_direction() -> void:
	direction = character.global_position.direction_to(target.global_position)


func _ready() -> void:
	super._ready()
	if Engine.is_editor_hint():
		return

	if not speeds:
		speeds = CharacterSpeeds.new()

	if target:
		_update_direction()


func _physics_process(delta: float) -> void:
	if not direction:
		_update_direction()

	if stop_when_reached and is_target_reached:
		character.velocity = character.velocity.move_toward(
			Vector2.ZERO,
			speeds.stopping_step * delta,
		)
	else:
		character.velocity = character.velocity.lerp(
			direction * speeds.walk_speed,
			direction_weight,
		)

	var collided := character.move_and_slide()

	is_stuck = collided and character.is_on_wall() and speeds.is_stuck(character)
	if collided and character.is_on_wall():
		if is_stuck:
			_update_direction()
	else:
		distance += speeds.walk_speed * delta
		if distance > travel_distance:
			_update_direction()
			distance = 0.0

	is_target_reached = (
		(character.global_position - target.global_position).length_squared()
		<= target_reached_distance * target_reached_distance
	)
