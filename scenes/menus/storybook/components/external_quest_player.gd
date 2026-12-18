# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
class_name ExternalQuestPlayer
extends Node
## Plays an [ExternalQuest], pausing the game with an [ExternalQuestOverlay].
##
## Add it to the tree with [member quest] set. It opens the quest in the
## browser, and pauses the game, music included, with a message to check the
## browser and a button to resume. That's the fallback solution: the quest
## doesn't start in this game.

## Emitted at the end, after resuming from the message.
signal finished

enum State {
	IN_BROWSER,
	DONE,
}

const OVERLAY_SCENE: PackedScene = preload("uid://gf9fifevgoh9u")

## The quest to play.
var quest: ExternalQuest

var state := State.IN_BROWSER

var _overlay: ExternalQuestOverlay


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_overlay = OVERLAY_SCENE.instantiate()
	add_child(_overlay)
	_overlay.button_pressed.connect(_on_overlay_button_pressed)
	_open_in_browser()


## Fallback solution: the quest plays in the browser, outside this game, which
## stays paused meanwhile.
func _open_in_browser() -> void:
	state = State.IN_BROWSER
	quest.open()
	_overlay.pause_music = true
	_overlay.show_message(
		tr("The StoryQuest opened in your web browser. Check your browser to play it!"),
		tr("Resume"),
	)


func _on_overlay_button_pressed() -> void:
	if state == State.IN_BROWSER:
		_finish()


func _finish() -> void:
	state = State.DONE
	_close_overlay()
	queue_free()
	finished.emit()


## Remove the overlay right away, which unpauses the game.
func _close_overlay() -> void:
	if is_instance_valid(_overlay) and _overlay.is_inside_tree():
		remove_child(_overlay)
		_overlay.queue_free()
