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
	# Deferred, so a SpawnPoint has moved the player already.
	_activate_camera_if_player_inside.call_deferred()


## Activate the camera right away if the player starts in this room. The PhantomCameraHost
## picks its first camera without a tween, but body_entered comes a frame later, so
## waiting for it would tween the camera from the player's position in the scene.
func _activate_camera_if_player_inside() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if not player:
		return
	for child in get_children():
		var collision_shape := child as CollisionShape2D
		if not collision_shape or not collision_shape.shape:
			continue
		var rect := collision_shape.global_transform * collision_shape.shape.get_rect()
		if rect.has_point(player.global_position):
			camera.priority = 20
			return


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
