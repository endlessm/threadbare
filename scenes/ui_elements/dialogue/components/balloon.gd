# SPDX-FileCopyrightText: 2022-present Nathan Hoad and Dialogue Manager contributors.
# SPDX-License-Identifier: MIT
@tool
extends CanvasLayer
## A basic dialogue balloon for use with Dialogue Manager.

const PLAYER_RIBBON_TYPE_VARIATION := &"PlayerRibbon"
const NPC_RIBBON_TYPE_VARIATION := &"NPCRibbon"

## Theme with a bigger font, used when [member Settings.large_text] is
## on. It uses Jersey 20 instead of Jersey 15, so it's still crisp.
const LARGE_TEXT_THEME := preload("uid://nymvlhys46nm")

## The dialogue resource
@export var dialogue_resource: DialogueResource

## Start from a given cue when using balloon as a [Node] in a scene.
@export var start_from_cue: String = ""

## If running as a [Node] in a scene then auto start the dialogue.
@export var auto_start: bool = false

## If all other input is blocked as long as dialogue is shown.
## [br][br]
## While it is, the balloon also takes control of the [Player]. Marking the
## input events as handled isn't enough to stop the player from walking, because
## [InputWalkBehavior] reads the state of the movement actions.
@export var will_block_other_input: bool = true:
	set = _set_will_block_other_input

## The action to use for advancing the dialogue
@export var next_action: StringName = &"ui_accept"

## The action to use to skip typing the dialogue
@export var skip_action: StringName = &"ui_cancel"

@export_tool_button("Anchor to top") var to_top_editor_button: Callable = anchor_to_top
@export_tool_button("Anchor to bottom") var to_bottom_editor_button: Callable = anchor_to_bottom

## Temporary game states
var temporary_game_states: Array = []:
	set(new_value):
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player:
			new_value.append(player)
		if player and "player_name" in player:
			_player_name = player.player_name
		else:
			# This ensures that the player_name variable is available in any dialogue, also when
			# there is no player or it doesn't have a player_name, like a sprite in a cinematic.
			# With this the dialogue file template can have {{ player_name }}.
			new_value.append({ "player_name": _player_name })
		temporary_game_states = new_value

## See if we are waiting for the player
var is_waiting_for_input: bool = false

## See if we are running a long mutation and should hide the balloon
var will_hide_balloon: bool = false

## A dictionary to store any ephemeral variables
var locals: Dictionary = { }

## The current line
var dialogue_line: DialogueLine:
	set(value):
		if value:
			dialogue_line = value
			apply_dialogue_line()
		else:
			# The dialogue has finished so close the balloon
			queue_free()
	get:
		return dialogue_line

## A cooldown timer for delaying the balloon hide when encountering a mutation.
var mutation_cooldown: Timer = Timer.new()

var _locale: String = TranslationServer.get_locale()
var _player_name: String = Player.DEFAULT_PLAYER_NAME

## The player whose control this balloon took. See
## [member will_block_other_input].
var _controlled_player: Player

## A sound player for voice lines (if they exist).
@onready var audio_stream_player: AudioStreamPlayer = %AudioStreamPlayer

## The base balloon anchor
@onready var balloon: Control = %Balloon

## The balloon container to anchor it to the top or bottom
@onready var balloon_container: VBoxContainer = %BalloonContainer

## The panel holding the label showing the name of the currently-speaking character
@onready var character_panel: PanelContainer = %CharacterPanel

## The label showing the name of the currently speaking character
@onready var character_label: Label = %CharacterLabel

## The label showing the currently spoken dialogue
@onready var dialogue_label: DialogueLabel = %DialogueLabel

## The menu of responses
@onready var responses_menu: DialogueResponsesMenu = %ResponsesMenu

## Clickable indicator to show that player can progress dialogue.
@onready var progress_button: Button = %ProgressButton

@onready var talk_sound_player: AudioStreamPlayer = $TalkSoundPlayer

@onready var writing_sound_player: AudioStreamPlayer = $WritingSoundPlayer


func _set_will_block_other_input(new_value: bool) -> void:
	will_block_other_input = new_value
	if is_inside_tree():
		_update_player_control()


func _enter_tree() -> void:
	_update_player_control()


func _exit_tree() -> void:
	_return_player_control()


func _update_player_control() -> void:
	if Engine.is_editor_hint():
		return
	if will_block_other_input:
		_take_player_control()
	else:
		_return_player_control()


func _take_player_control() -> void:
	if _controlled_player:
		return
	_controlled_player = get_tree().get_first_node_in_group(&"player") as Player
	if _controlled_player:
		_controlled_player.take_control(self)
		_controlled_player.velocity = Vector2.ZERO


func _return_player_control() -> void:
	if is_instance_valid(_controlled_player):
		_controlled_player.return_control(self)
	_controlled_player = null


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if Settings.large_text:
		balloon.theme = LARGE_TEXT_THEME
	balloon.hide()
	Engine.get_singleton("DialogueManager").mutated.connect(_on_mutated)

	# If the responses menu doesn't have a next action set, use this one
	if responses_menu.next_action.is_empty():
		responses_menu.next_action = next_action

	mutation_cooldown.timeout.connect(_on_mutation_cooldown_timeout)
	progress_button.pressed.connect(
		func() -> void:
			next(dialogue_line.next_id),
	)
	add_child(mutation_cooldown)

	if auto_start:
		if not is_instance_valid(dialogue_resource):
			assert(
				false,
				DMConstants.get_error_message(DMConstants.ERR_MISSING_RESOURCE_FOR_AUTOSTART),
			)
		start()


func _unhandled_input(_event: InputEvent) -> void:
	# Only the balloon is allowed to handle input while it's showing
	if will_block_other_input:
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	## Detect a change of locale and update the current dialogue line to show the new language
	if (
		what == NOTIFICATION_TRANSLATION_CHANGED
		and _locale != TranslationServer.get_locale() and is_instance_valid(dialogue_label)
	):
		_locale = TranslationServer.get_locale()
		var visible_ratio: float = dialogue_label.visible_ratio
		await dialogue_line.refresh()
		if visible_ratio < 1:
			dialogue_label.skip_typing()
	elif what == NOTIFICATION_EDITOR_PRE_SAVE:
		anchor_to_bottom()


## Start some dialogue
func start(
	with_dialogue_resource: DialogueResource = null,
	cue: String = "",
	extra_game_states: Array = [],
) -> void:
	temporary_game_states = [self] + extra_game_states
	is_waiting_for_input = false
	if is_instance_valid(with_dialogue_resource):
		dialogue_resource = with_dialogue_resource
	if not cue.is_empty():
		start_from_cue = cue
	dialogue_line = await dialogue_resource.get_next_dialogue_line(
		start_from_cue,
		temporary_game_states,
	)
	show()


## Apply any changes to the balloon given a new [DialogueLine].
func apply_dialogue_line() -> void:
	mutation_cooldown.stop()

	progress_button.hide()
	is_waiting_for_input = false
	balloon.focus_mode = Control.FOCUS_ALL
	balloon.grab_focus()

	character_panel.visible = not dialogue_line.character.is_empty()
	character_panel.theme_type_variation = (
		PLAYER_RIBBON_TYPE_VARIATION
		if _player_name == dialogue_line.character
		else NPC_RIBBON_TYPE_VARIATION
	)
	character_label.text = tr(dialogue_line.character, "dialogue")

	dialogue_label.hide()
	dialogue_label.dialogue_line = dialogue_line

	responses_menu.hide()
	responses_menu.responses = dialogue_line.responses

	# Assumes that the balloon scene is anchored to the bottom by default:
	if _is_player_at_bottom():
		anchor_to_top()

	# Show our balloon
	balloon.show()
	will_hide_balloon = false

	# Add a squash-stretch effect when the dialogue appears.
	balloon_container.scale = Vector2(1.15, 0.7)
	var tween := create_tween().set_parallel(true)
	tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(balloon_container, "scale:x", 1.0, 0.25)
	tween.tween_property(balloon_container, "scale:y", 1.0, 0.25)

	dialogue_label.show()
	if not dialogue_line.text.is_empty():
		dialogue_label.type_out()
		if dialogue_line.character.is_empty():
			if not writing_sound_player.playing:
				writing_sound_player.play()
			writing_sound_player.stream_paused = false
		await dialogue_label.finished_typing
		writing_sound_player.stream_paused = true

	# Wait for next line
	if dialogue_line.has_tag("voice"):
		audio_stream_player.stream = load(dialogue_line.get_tag_value("voice"))
		audio_stream_player.play()
		await audio_stream_player.finished
		next(dialogue_line.next_id)
	elif dialogue_line.responses.size() > 0:
		balloon.focus_mode = Control.FOCUS_NONE
		responses_menu.show()
	elif dialogue_line.time != "":
		var time := (
			dialogue_line.text.length() * 0.02
			if dialogue_line.time == "auto"
			else dialogue_line.time.to_float()
		)
		await get_tree().create_timer(time).timeout
		next(dialogue_line.next_id)
	else:
		is_waiting_for_input = true
		balloon.focus_mode = Control.FOCUS_ALL
		balloon.grab_focus()
		progress_button.show()


## True if the player position is at the bottom vertical quarter of the screen.
func _is_player_at_bottom() -> bool:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if not player:
		return false
	return CameraUtilities.is_node_at_bottom(player)


## Anchor container to top:
func anchor_to_top() -> void:
	balloon_container.anchor_top = 0
	balloon_container.anchor_bottom = 0
	balloon_container.offset_top = 0
	balloon_container.offset_bottom = -4096
	balloon_container.grow_vertical = Control.GROW_DIRECTION_END


## Anchor container to bottom:
func anchor_to_bottom() -> void:
	balloon_container.anchor_top = 1
	balloon_container.anchor_bottom = 1
	balloon_container.offset_top = 4096
	balloon_container.offset_bottom = 0
	balloon_container.grow_vertical = Control.GROW_DIRECTION_BEGIN


## Go to the next line
func next(next_id: String) -> void:
	dialogue_line = await dialogue_resource.get_next_dialogue_line(next_id, temporary_game_states)


#region Signals

func _on_mutation_cooldown_timeout() -> void:
	if will_hide_balloon:
		will_hide_balloon = false
		balloon.hide()


func _on_mutated(mutation: Dictionary) -> void:
	if not mutation.is_inline:
		is_waiting_for_input = false
		will_hide_balloon = true
		mutation_cooldown.start(0.1)


func _on_balloon_gui_input(event: InputEvent) -> void:
	# See if we need to skip typing of the dialogue
	if dialogue_label.is_typing:
		var mouse_was_clicked: bool = (
			event is InputEventMouseButton
			and event.button_index == MOUSE_BUTTON_LEFT and event.is_pressed()
		)
		var skip_button_was_pressed: bool = event.is_action_pressed(skip_action)
		if mouse_was_clicked or skip_button_was_pressed:
			get_viewport().set_input_as_handled()
			dialogue_label.skip_typing()
			return

	if not is_waiting_for_input:
		return
	if dialogue_line.responses.size() > 0:
		return

	# When there are no response options the balloon itself is the clickable thing
	get_viewport().set_input_as_handled()

	if (
		event is InputEventMouseButton and event.is_pressed()
		and event.button_index == MOUSE_BUTTON_LEFT
	):
		next(dialogue_line.next_id)
	elif event.is_action_pressed(next_action) and get_viewport().gui_get_focus_owner() == balloon:
		next(dialogue_line.next_id)


func _on_responses_menu_response_selected(response: DialogueResponse) -> void:
	next(response.next_id)


func _on_dialogue_label_spoke(letter: String, _letter_index: int, _speed: float) -> void:
	if (
		dialogue_line.character and not talk_sound_player.playing
		and letter not in dialogue_label.pause_at_characters
	):
		talk_sound_player.play()

#endregion
