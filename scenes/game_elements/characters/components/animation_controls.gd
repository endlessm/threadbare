# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
extends CanvasLayer

const DEFAULT_ANIMATION: StringName = &"idle"

var _sprites: Array[AnimatedSprite2D]

@onready var animation_option_button: OptionButton = %AnimationOptionButton


func _enter_tree() -> void:
	MouseManager.hold()


func _exit_tree() -> void:
	MouseManager.release()


func _ready() -> void:
	var animation_names: Array[String]
	for node in get_tree().current_scene.find_children("*", "AnimatedSprite2D", true, false):
		var sprite := node as AnimatedSprite2D
		if not sprite.sprite_frames:
			continue
		_sprites.append(sprite)
		for animation_name in sprite.sprite_frames.get_animation_names():
			if animation_name not in animation_names:
				animation_names.append(animation_name)
	animation_names.sort()

	for animation_name in animation_names:
		animation_option_button.add_item(animation_name)
		if animation_name == DEFAULT_ANIMATION:
			animation_option_button.select(animation_option_button.item_count - 1)
	animation_option_button.item_selected.connect(_on_animation_option_button_item_selected)

	if animation_option_button.selected != -1:
		change_animation(animation_names[animation_option_button.selected])


func change_animation(new_animation: StringName) -> void:
	for sprite in _sprites:
		if sprite.sprite_frames.has_animation(new_animation):
			sprite.play(new_animation)


func _on_animation_option_button_item_selected(index: int) -> void:
	change_animation(animation_option_button.get_item_text(index))
