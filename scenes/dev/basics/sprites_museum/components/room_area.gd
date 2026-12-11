# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
extends Area2D

@export var camera: PhantomCamera2D

## The sign that plays the animations of this room. When the player enters the room, its
## sprites play the idle animation, or their current one if they have no idle animation,
## and when the player leaves, they stop.
@export var animation_chooser_sign: AnimationChooserSign


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		camera.priority = 20
		if animation_chooser_sign:
			animation_chooser_sign.play_idle_animations()


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		camera.priority = 0
		if animation_chooser_sign:
			animation_chooser_sign.stop_animations()
