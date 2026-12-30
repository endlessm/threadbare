# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
@tool
class_name StealthGameLogic
extends Node
## Defeat the player when detected by a [Guard] or by one of the [member detection_areas].

## Areas that detect the player without a guard. The guards of the level don't need to be here,
## all of them are considered.
@export var detection_areas: Array[DetectionArea] = []


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	for guard: Guard in get_tree().get_nodes_in_group(&"guard_enemy"):
		guard.player_detected.connect(self._on_player_detected)
	for area in detection_areas:
		# The list can have empty elements.
		if area:
			area.player_detected.connect(_on_player_detected)


func _on_player_detected(player: Node2D) -> void:
	if player.has_method("defeat"):
		player.defeat()
	else:
		push_warning("Detected node does not have defeat() method", player)
