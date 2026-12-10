# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
@tool
extends CharacterBody2D
## A BobbleBleat that can be petted, in any colourway of the animal color standard.

const DEFAULT_SPRITE_FRAMES: SpriteFrames = preload("uid://b0ba41utstkyk")

## The colourway of this BobbleBleat. The SpriteFrames must have the [code]idle[/code] and
## [code]pet[/code] animations.
@export var sprite_frames: SpriteFrames = DEFAULT_SPRITE_FRAMES:
	set = _set_sprite_frames

@onready var animated_sprite_2d: AnimatedSprite2D = %AnimatedSprite2D


func _set_sprite_frames(new_sprite_frames: SpriteFrames) -> void:
	sprite_frames = new_sprite_frames
	if not is_node_ready():
		return
	if new_sprite_frames == null:
		new_sprite_frames = DEFAULT_SPRITE_FRAMES
	animated_sprite_2d.sprite_frames = new_sprite_frames


func _ready() -> void:
	_set_sprite_frames(sprite_frames)
