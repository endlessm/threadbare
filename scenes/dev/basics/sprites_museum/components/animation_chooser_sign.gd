# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
@tool
class_name AnimationChooserSign
extends Node2D
## A sign to play the animations of some sprites.
##
## Interacting with it shows a dialogue with a response for each animation of the
## [member animated_sprites]. Choosing one plays it in every sprite that has it.

## The most animations that the dialogue can list.
const MAX_ANIMATIONS := 12

## The sprites whose animations can be played.
@export var animated_sprites: Array[AnimatedSprite2D]:
	set = _set_animated_sprites

## The animation and frame of each sprite when the scene starts, to go back to them when
## stopping.
var _initial_states: Dictionary[AnimatedSprite2D, Array]


func _set_animated_sprites(new_value: Array[AnimatedSprite2D]) -> void:
	animated_sprites = new_value
	update_configuration_warnings()


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	for sprite in animated_sprites:
		if sprite:
			_initial_states[sprite] = [sprite.animation, sprite.frame]


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray
	if animated_sprites.is_empty():
		warnings.append("Add the sprites to animate in Animated Sprites.")
	elif get_animation_names().size() > MAX_ANIMATIONS:
		warnings.append(
			"The sprites have more than %d animations, the dialogue lists only the first ones."
			% MAX_ANIMATIONS
		)
	return warnings


## Return the names of the animations of the [member animated_sprites], sorted.
func get_animation_names() -> Array[String]:
	var animation_names: Array[String]
	for sprite in animated_sprites:
		if not sprite or not sprite.sprite_frames:
			continue
		for animation_name in sprite.sprite_frames.get_animation_names():
			if animation_name not in animation_names:
				animation_names.append(animation_name)
	animation_names.sort()
	return animation_names


## Return true if there is an animation at [param index] of [method get_animation_names].
func has_animation_at(index: int) -> bool:
	return index < get_animation_names().size()


## Return the name of the animation at [param index], to show in the dialogue, or an empty
## string if there is none. The dialogue resolves the text of hidden responses too.
func get_animation_label(index: int) -> String:
	var animation_names := get_animation_names()
	if index >= animation_names.size():
		return ""
	return animation_names[index].capitalize()


## Play the animation at [param index] of [method get_animation_names].
func play_animation_at(index: int) -> void:
	play_animation(get_animation_names()[index])


## Play [param animation_name] in every sprite that has it.
func play_animation(animation_name: StringName) -> void:
	for sprite in animated_sprites:
		if sprite and sprite.sprite_frames and sprite.sprite_frames.has_animation(animation_name):
			sprite.play(animation_name)


## Play the idle animation of each sprite, or its current animation if it has no idle one.
func play_idle_animations() -> void:
	for sprite in animated_sprites:
		if not sprite or not sprite.sprite_frames:
			continue
		if sprite.sprite_frames.has_animation(&"idle"):
			sprite.play(&"idle")
		else:
			sprite.play(sprite.animation)


## Stop the animations, and show each sprite as it was when the scene started.
func stop_animations() -> void:
	for sprite: AnimatedSprite2D in _initial_states:
		sprite.stop()
		sprite.animation = _initial_states[sprite][0]
		sprite.frame = _initial_states[sprite][1]
