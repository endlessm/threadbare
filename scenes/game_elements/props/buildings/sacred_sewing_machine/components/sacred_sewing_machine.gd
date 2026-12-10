# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
@tool
extends Node2D
## The Sacred Sewing Machine of WeaveWater, in any of the Loom Colourways.
##
## It plays [member animation], with the sewing sound while it sews.

const DEFAULT_SPRITE_FRAMES: SpriteFrames = preload("uid://c26h43rut0ykc")

## The colourway of the machine. The SpriteFrames must have the [code]idle[/code],
## [code]sewing[/code] and [code]drawer[/code] animations.
@export var sprite_frames: SpriteFrames = DEFAULT_SPRITE_FRAMES:
	set = _set_sprite_frames

## The animation to play: idle, sewing, or the drawer opening, which plays once.
@export_enum("idle", "sewing", "drawer") var animation: String = "idle":
	set = _set_animation

@onready var animated_sprite_2d: AnimatedSprite2D = %AnimatedSprite2D
@onready var sewing_sound: AudioStreamPlayer2D = %SewingSound


func _ready() -> void:
	sewing_sound.finished.connect(_update_sound)
	_set_sprite_frames(sprite_frames)


func _set_sprite_frames(new_sprite_frames: SpriteFrames) -> void:
	sprite_frames = new_sprite_frames
	if not is_node_ready():
		return
	if new_sprite_frames == null:
		new_sprite_frames = DEFAULT_SPRITE_FRAMES
	animated_sprite_2d.sprite_frames = new_sprite_frames
	_set_animation(animation)


func _set_animation(new_animation: String) -> void:
	animation = new_animation
	if not is_node_ready():
		return
	animated_sprite_2d.play(animation)
	_update_sound()


## Play the sewing sound while sewing, again each time it ends, and stop it otherwise.
func _update_sound() -> void:
	if Engine.is_editor_hint():
		return
	if animation != "sewing":
		sewing_sound.stop()
	elif not sewing_sound.playing:
		sewing_sound.play()
