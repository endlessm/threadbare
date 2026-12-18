# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
@tool
class_name Elder
extends CharacterBody2D

const STORYBOOK_SCENE := preload("uid://bhm7fdjvppt8b")

## Directory of quests that this Elder offers to the player during interactions.
## This directory should have 1 or more subdirectories, each of which
## have a [code]quest.tres[/code] file within.
@export_dir var quest_directory: String:
	set = _set_quest_directory

## A reference to the loom, so that this Elder can determine whether you have
## the items you need to operate it.
@export var eternal_loom: EternalLoom:
	set(new_value):
		eternal_loom = new_value
		update_configuration_warnings()

## Spawn point to place the player at if they abandon a quest started from this
## elder. Should typically be just in front of the elder so that it is easy to
## interact with the elder again.
@export var abandon_point: SpawnPoint:
	set(new_value):
		abandon_point = new_value
		update_configuration_warnings()

## Optional dialogue passed to `TalkBehavior`. Used when
## instantiating an elder in a scene that doesn't use the standard
## eternal loom dialogue flow.
@export var dialogue: Resource

## The quest chosen by the player from the storybook
var chosen_quest: Quest

## Whether [member chosen_quest] should be restarted rather than resumed
var restart: bool

var _quests: Array[Quest]

@onready var animated_sprite_2d: AnimatedSprite2D = %AnimatedSprite2D
@onready var interact_area: InteractArea = %InteractArea
@onready var talk_behavior: TalkBehavior = %TalkBehavior
@onready var _book_sound: AudioStreamPlayer2D = %BookSound
@onready var _storybook_layer: CanvasLayer = %StorybookLayer


func _ready() -> void:
	if Engine.is_editor_hint():
		return

	if eternal_loom and self not in eternal_loom.elders:
		eternal_loom.elders.append(self)

	if dialogue:
		talk_behavior.dialogue = dialogue

	interact_area.interaction_ended.connect(_on_interaction_ended)
	animated_sprite_2d.connect("frame_changed", _on_frame_changed)

	GameState.quest_changed.connect(_update_dialogue_cue)
	if GameState.quest:
		GameState.quest.inventory.item_collected.connect(_update_dialogue_cue)
		GameState.quest.inventory.item_consumed.connect(_update_dialogue_cue)
	_update_dialogue_cue()


func _set_quest_directory(new_value: String) -> void:
	quest_directory = new_value
	if Engine.is_editor_hint():
		return
	_quests = Quest.enumerate(quest_directory)
	if is_node_ready():
		_update_dialogue_cue()


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: Array[String] = []

	if not quest_directory:
		warnings.append("Quest Directory property should be set")

	return warnings


## Show a storybook to the player, and wait for them to select a story or close the book.
func show_storybook() -> void:
	var storybook := STORYBOOK_SCENE.instantiate()
	storybook.quests = _quests

	_storybook_layer.add_child(storybook)

	# GDScript doesn't support "x, y = await ...". Alas!
	var args: Array = await storybook.selected
	chosen_quest = args[0]
	restart = args[1]

	_storybook_layer.remove_child(storybook)
	storybook.queue_free()


func congratulate_player() -> void:
	DialogueManager.show_dialogue_balloon(talk_behavior.dialogue, "threads_incorporated", [self])
	await DialogueManager.dialogue_ended


func _update_dialogue_cue(_item: TaggedItem = null) -> void:
	if GameState.is_item_offering_possible():
		talk_behavior.dialogue_cue = "go_to_loom"
	elif not _quests:
		talk_behavior.dialogue_cue = "no_quests"
	else:
		talk_behavior.dialogue_cue = ""


func _on_interaction_ended() -> void:
	if chosen_quest is ExternalQuest:
		if restart:
			GameState.global.suspended_quests.erase(chosen_quest.resource_path)
		if ExternalQuestPlayer.enabled:
			# Seamless solution: the quest plays in an iframe on top of this
			# game. Otherwise it opens in the browser, without starting here.
			_set_quest(chosen_quest)
		var quest_player := ExternalQuestPlayer.new()
		quest_player.quest = chosen_quest
		chosen_quest = null
		add_child(quest_player)
	elif chosen_quest:
		interact_area.disabled = true
		_set_quest(chosen_quest)

		if restart and chosen_quest.resource_path in GameState.global.suspended_quests:
			GameState.global.suspended_quests.erase(chosen_quest.resource_path)

		if chosen_quest.resource_path in GameState.global.suspended_quests:
			GameState.restore_quest()
			SceneSwitcher.change_to_file_with_transition(
				GameState.scene.path,
				GameState.scene.spawn_point,
				Transition.Effect.FADE,
				Transition.Effect.FADE,
			)
		else:
			SceneSwitcher.change_to_file_with_transition(
				chosen_quest.first_scene,
				^"",
				Transition.Effect.FADE,
				Transition.Effect.FADE,
			)
		chosen_quest = null


## Set [param quest] as the current quest, coming back to this Elder if the
## player abandons it.
func _set_quest(quest: Quest) -> void:
	GameState.set_quest(quest)
	var current_scene := get_tree().current_scene
	GameState.quest.abandon_scene_path = current_scene.scene_file_path
	GameState.quest.abandon_spawn_point = (
		current_scene.get_path_to(abandon_point) if abandon_point else ^""
	)


func _on_frame_changed() -> void:
	if animated_sprite_2d.frame == 2:
		_book_sound.play()
