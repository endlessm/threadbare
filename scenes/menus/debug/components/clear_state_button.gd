# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
extends Button
## Clears the game state and reloads the current scene, to test it from a blank state.


func _ready() -> void:
	GameState.persist_progress_changed.connect(_update_visibility)
	_update_visibility()


## This button is only for Debug Mode. Otherwise the cleared state would replace the saved game.
func _update_visibility() -> void:
	visible = not GameState.persist_progress


func _on_pressed() -> void:
	if get_tree().paused:
		PauseOverlay.toggle_pause()
	Transitions.do_transition(_clear_and_reload, Transition.Effect.FADE, Transition.Effect.FADE)


func _clear_and_reload() -> void:
	var scene_path := get_tree().current_scene.scene_file_path
	# Reload first, so nodes that store state when leaving the tree don't change the new state.
	# The nodes of the new scene are added later, at the end of the frame.
	get_tree().reload_current_scene()
	GameState.clear()
	GameState.start_debug_mode(scene_path)
	GameState.set_scene(scene_path)
