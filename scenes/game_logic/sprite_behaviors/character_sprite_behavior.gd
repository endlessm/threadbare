# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
@tool
class_name CharacterSpriteBehavior
extends BaseSpriteBehavior
## @experimental
##
## Flip horizontally and/or play animations in [member sprite] according
## to the velocity of [member character].

## The [member CharacterBody2D.velocity] is used to change the [member sprite].
## [br][br]
## [b]Note:[/b] If the grandparent node is a CharacterBody2D and this isn't set,
## the grandparent node will be automatically assigned to this variable.
@export var character: CharacterBody2D

## Whether to play the sprite animations or not. If not, the only thing that will happen is that
## the sprite will be flipped horizontally according to the velocity of [member character].
## Use this when using more advanced animation through an AnimationPlayer node.
@export var play_animations: bool = true

## Whether to flip the sprite horizontally according to the velocity of [member character].
## Turn it off when the character flips in another way, for example with its whole transform.
@export var flip_sprite: bool = true

var _previous_character_velocity: Vector2
var _is_character_running: bool = false


func _enter_tree() -> void:
	super._enter_tree()
	if not character and get_parent() and get_parent().get_parent() is CharacterBody2D:
		character = get_parent().get_parent()


func _ready() -> void:
	if Engine.is_editor_hint():
		set_process(false)
		return


func _process(delta: float) -> void:
	if not character:
		return

	if play_animations:
		_process_animations(delta)

	if flip_sprite and not is_zero_approx(character.velocity.x):
		sprite.flip_h = character.velocity.x < 0


func _process_animations(_delta: float) -> void:
	if character.velocity.is_zero_approx():
		sprite.speed_scale = 1.0
		if not _previous_character_velocity.is_zero_approx():
			sprite.play(&"idle")
			sprite.set_frame_and_progress(0, 0.0)
	else:
		if _is_character_running:
			if sprite.sprite_frames.has_animation(&"run"):
				sprite.speed_scale = 1.0
				sprite.play(&"run")
			else:
				sprite.speed_scale = 2.0
				sprite.play(&"walk" if sprite.sprite_frames.has_animation(&"walk") else &"idle")
		else:
			sprite.speed_scale = 1.0
			sprite.play(&"walk" if sprite.sprite_frames.has_animation(&"walk") else &"idle")
	_previous_character_velocity = character.velocity


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_EDITOR_PRE_SAVE:
			# Since this is a tool script that plays the animations in the
			# editor, reset the frame progress before saving the scene.
			sprite.frame_progress = 0


## Force the sprite to flip to a [enum Enums.LookAtSide] direction.
func look_at_side(side: Enums.LookAtSide) -> void:
	if side == 0:
		return
	sprite.flip_h = side < 0


## You can connect this callback to a [member InputWalkBehavior.running_changed] signal.
func on_running_changed(is_running: bool) -> void:
	_is_character_running = is_running
