# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
extends Node2D

var zoom_tween: Tween

@onready var player: Player = %Player
@onready var void_chasing: CharacterBody2D = %VoidChasing


func _ready() -> void:
	GameState.player.abilities_changed.connect(_on_abilities_changed)

	# TODO: This level removes the longer thread modifier when started.
	# Otherwise the Void chase can't be triggered.
	GameState.player.set_ability(Enums.PlayerAbilities.ABILITY_B_MODIFIER_1, false)


func _on_abilities_changed() -> void:
	var has_longer_thread := GameState.player.has_ability(
		Enums.PlayerAbilities.ABILITY_B_MODIFIER_1
	)
	var camera_zoom := Vector2(0.5, 0.5) if has_longer_thread else Vector2(1.0, 1.0)
	# Zoom out when the player can throw a longer thread:
	if zoom_tween:
		zoom_tween.kill()
	zoom_tween = create_tween()
	zoom_tween.set_parallel()
	# All the cameras of the level, including the one of the player hook:
	for camera: Camera2D in find_children("*", "Camera2D", true, false):
		zoom_tween.tween_property(camera, "zoom", camera_zoom, 1.0)


func _on_longer_thread_powerup_collected() -> void:
	void_chasing.start(player)
