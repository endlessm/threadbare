# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
class_name ExternalQuestOverlay
extends CanvasLayer
## Pauses the game with a message, while an [ExternalQuest] loads or plays
## outside the game. Added by [ExternalQuestPlayer].
##
## It blocks the input to the game and the pause menu. Below the message, it can
## show a progress bar and a button, which the pause action presses too. It
## unpauses the game when it leaves the tree.

## Emitted when the player presses the button, or the pause action while the
## button shows.
signal button_pressed

## Whether to pause the music too, which otherwise keeps playing because the
## music player processes while paused. It resumes when this leaves the tree.
var pause_music: bool = false:
	set = set_pause_music

@onready var message_label: Label = %MessageLabel
@onready var progress_bar: ProgressBar = %ProgressBar
@onready var button: Button = %Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	button.pressed.connect(button_pressed.emit)
	get_tree().paused = true
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	MouseManager.hold()


func _exit_tree() -> void:
	if pause_music:
		MusicPlayer.paused = false
	get_tree().paused = false
	Input.set_default_cursor_shape(Input.CURSOR_CROSS)
	MouseManager.release()


func _unhandled_input(event: InputEvent) -> void:
	# Keep the pause menu closed. This gets the input first, because it's added
	# to the tree after the pause menu.
	if event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		if button.visible:
			button_pressed.emit()


func set_pause_music(new_value: bool) -> void:
	pause_music = new_value
	MusicPlayer.paused = new_value


## Show [param message]. With a [param button_text], show a button with that
## text below it. Hide the progress bar, see [method show_progress].
func show_message(message: String, button_text: String = "") -> void:
	message_label.text = message
	progress_bar.hide()
	button.text = button_text
	button.visible = not button_text.is_empty()
	if button.visible:
		button.grab_focus()


## Show a progress bar below the message, filled up to [param ratio], from 0.0
## to 1.0. With a negative [param ratio], when the progress isn't known, show an
## animation instead.
func show_progress(ratio: float) -> void:
	progress_bar.show()
	progress_bar.indeterminate = ratio < 0.0
	if ratio >= 0.0:
		progress_bar.value = ratio
