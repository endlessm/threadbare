# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
extends Node

## Emitted when [member player] changes to a new [PlayerState] object, due to a
## quest starting or ending, or the state being cleared. This is used by the
## [Player] scene and the [InputHud] to rebind to signals like
## [signal PlayerState.abilities_changed].
signal player_changed(old: PlayerState, new: PlayerState)

## Emitted when the state is cleared.
signal cleared

## Emitted when [member quest] changes, due to a quest being started, completed,
## or abandoned.
signal quest_changed

## Emitted when [member persist_progress] changes.
signal persist_progress_changed

const SAVE_PATH := "user://saved_game.tres"

## The player abilities to have from the beginning
## when not running the game from the main scene.
const DEBUG_PLAYER_ABILITIES := [Enums.PlayerAbilities.ABILITY_A, Enums.PlayerAbilities.ABILITY_B]

## Scenes to skip from saving.
const TRANSIENT_SCENES := ["res://scenes/menus/title/title_screen.tscn"]

## The progress is persisted only if the game is run normally from the main scene.
## Otherwise, it means we are playing a specific scene: the current scene from the editor or
## with a direct URL hash to a scene in the web build. In the latter cases, this variable is false.
var persist_progress: bool:
	set(new_value):
		if persist_progress == new_value:
			return
		persist_progress = new_value
		persist_progress_changed.emit()

## Game-wide state.
var global: GlobalState:
	get():
		return _saved_game.global if _saved_game else null
	set(new_value):
		push_error("Do not set GameState.global")

## State concerning the current quest, or [code]null[/code] if there is no current quest.
var quest: QuestState:
	get():
		return _saved_game.quest if _saved_game else null
	set(new_value):
		var old_player_state := player
		_saved_game.quest = new_value
		player_changed.emit(old_player_state, player)
		quest_changed.emit()

## State concerning the current scene, or [code]null[/code] if there is no current scene
var scene: PerSceneState:
	get():
		return _saved_game.scene if _saved_game else null
	set(new_value):
		_saved_game.scene = new_value

## If the player is on a quest, the [member QuestState.player] of [member
## quest]. Otherwise, the [member GlobalState.player] of [member global]. Use
## this rather than referring directly to those.
var player: PlayerState:
	get():
		return quest.player if quest else global.player
	set(new_value):
		push_error("Do not set GameState.player")

var _saved_game: SavedGame


func _ready() -> void:
	if Engine.is_editor_hint():
		return

	if ResourceLoader.exists(SAVE_PATH):
		_saved_game = ResourceLoader.load(SAVE_PATH, "", ResourceLoader.CACHE_MODE_REPLACE_DEEP)
		if _saved_game:
			_clear_quest_state_paths()

	if not _saved_game:
		_saved_game = SavedGame.new()

	var current_scene := get_tree().current_scene
	var initial_scene_uid := (
		ResourceLoader.get_resource_uid(current_scene.scene_file_path) if current_scene else -1
	)
	var main_scene_uid := ResourceLoader.get_resource_uid(
		ProjectSettings.get_setting("application/run/main_scene")
	)
	persist_progress = initial_scene_uid == main_scene_uid
	if not persist_progress:
		start_debug_mode(current_scene.scene_file_path if current_scene else "")
		if current_scene:
			set_scene(current_scene.scene_file_path)


## Start Debug Mode, for testing the scene at [param scene_path]: stop persisting the progress,
## set the quest that the scene is part of, and grant [constant DEBUG_PLAYER_ABILITIES].
## [br][br]
## Everything else in the current state is kept. Call [method clear] before for a blank state.
func start_debug_mode(scene_path: String) -> void:
	persist_progress = false
	if scene_path:
		guess_quest(scene_path)
	for ability: Enums.PlayerAbilities in DEBUG_PLAYER_ABILITIES:
		player.set_ability(ability, true)


## Clear the resource paths that the [QuestState] sub-resources get when loaded
## from [constant SAVE_PATH], like [code]user://saved_game.tres::Resource_xxx[/code].
## This is so the Remote inspector shows them as they are while playing.
## [br][br]
## For a resource with a path, the debugger sends the path instead of the object,
## and the editor loads its own copy from disk. So the Remote inspector shows the
## last saved state, not the live one. In that copy, [member QuestState.quest] is
## also empty, see [member QuestState.quest_path].
## [br][br]
## This is a workaround for the following Godot bug:
## [url=https://github.com/godotengine/godot/issues/47237]godot#47237[/url].
func _clear_quest_state_paths() -> void:
	var quest_states: Array[QuestState] = []
	if _saved_game.quest:
		quest_states.append(_saved_game.quest)
	if _saved_game.global:
		for suspended_quest: SuspendedQuestState in _saved_game.global.suspended_quests.values():
			if suspended_quest and suspended_quest.quest:
				quest_states.append(suspended_quest.quest)
	for quest_state in quest_states:
		quest_state.resource_path = ""


## Restores [member quest] and [member scene] from the point where the quest was
## previously suspended. [method can_restore_quest] must return
## [code]true[/code] for this to be legal.
func restore_quest() -> void:
	if not quest:
		push_error("restore_quest() but not on a quest")
		return

	var key := quest.quest.resource_path
	if key not in global.suspended_quests:
		push_error("Tried to restore %s but was not suspended" % key)
		return

	var suspended_quest := global.suspended_quests[key]
	global.suspended_quests.erase(key)

	quest = suspended_quest.quest
	scene = suspended_quest.scene

	if quest.quest is LoreQuest:
		# Add any lore abilities that the player gained since suspending this
		# quest.
		quest.player.abilities |= global.player.abilities
	elif quest.quest is not StoryQuest:
		for ability: Enums.PlayerAbilities in DEBUG_PLAYER_ABILITIES:
			quest.player.set_ability(ability, true)


## Sets [member quest], setting up a new [PlayerState] if necessary.
## Note that this does not switch scenes into the quest.
func set_quest(new_quest: Quest) -> void:
	var quest_player_state: PlayerState
	if new_quest is LoreQuest:
		# Duplicate the current global player state. If the quest is completed,
		# it will be copied back; if abandoned, it will be discarded.
		quest_player_state = global.player.duplicate()
		quest_player_state.reset_lives()
	elif new_quest is not StoryQuest:
		# For quests that are not LoreQuests or StoryQuests (e.g. dev archipelago quests)
		# use a fresh player state and grant all debug player abilities.
		quest_player_state = PlayerState.new()
		for ability: Enums.PlayerAbilities in DEBUG_PLAYER_ABILITIES:
			quest_player_state.set_ability(ability, true)
	else:
		# Use a fresh player state for StoryQuests
		quest_player_state = PlayerState.new()

	quest = QuestState.new(new_quest, quest_player_state)
	quest.inventory.items = global.inventory.items.filter(
		func(i: TaggedItem) -> bool:
			return i.quest_path == new_quest.resource_path,
	)


## Guess which quest the given scene is part of, and set [member quest]
## accordingly. If the quest cannot be determined, unset [member quest].
## [br][br]
## This is for use when jumping to a particular scene during development (e.g.
## with F6 in the editor, the URL hash in the browser, or in future if we add a
## level selector). During normal gameplay it should not be used.
func guess_quest(scene_path_or_uid: String) -> void:
	var scene_path := ResourceUID.ensure_path(scene_path_or_uid)
	var dir_path := scene_path.get_base_dir()
	while dir_path != "res://":
		var quest_path := dir_path.path_join("quest.tres")
		if ResourceLoader.exists(quest_path, "Resource"):
			prints("Guessed quest", quest_path, "from scene", scene_path)
			var q := ResourceLoader.load(quest_path) as Quest
			quest = QuestState.new(q, PlayerState.new())
			quest.challenge_start_scene = scene_path
			return

		dir_path = dir_path.get_base_dir()

	quest = null


## Set the scene path and [member current_spawn_point], and save the game.
func set_scene(scene_path: String, spawn_point: NodePath = ^"") -> void:
	if scene_path in TRANSIENT_SCENES:
		return

	if not scene or scene.path != scene_path:
		scene = PerSceneState.new(scene_path)

	scene.spawn_point = spawn_point
	save()


## Record [member quest] as completed, copying its player state to the global
## state if it was a LoreQuest, and clear [member quest].
func mark_quest_completed() -> void:
	assert(quest)

	if quest.quest is LoreQuest:
		# Copy quest abilities to game abilities.
		global.player = quest.player

	global.set_quest_completed_state(quest.quest, true)
	quest = null


## Abandon the current [member quest] without marking it as completed.
## If [param suspend] is [code]true[/code], progress in the quest will be saved
## so that it can be resumed later.
func abandon_quest(suspend: bool = true) -> void:
	if not quest:
		push_warning("abandon_quest(): no active quest")
		return

	# TODO: only suspend the quest if meaningful progress has been made, not if
	# the player abandons it immediately.
	if suspend:
		global.suspended_quests[quest.quest.resource_path] = SuspendedQuestState.new(quest, scene)

	quest = null


## True if involved in a quest and the current quest has retelling.
func has_retelling() -> bool:
	return GameState.quest and GameState.quest.quest and GameState.quest.quest.retelling


## True if involved in a quest.
func is_item_offering_possible() -> bool:
	if not quest:
		return false

	# TODO: only if there are *new* threads collected. Problem is - what
	# triggers the end-of-quest cutscene if there are no new threads?
	return true


## Clear the persisted state.
func clear() -> void:
	var old_player_state := player
	_saved_game = SavedGame.new()
	player_changed.emit(old_player_state, player)
	cleared.emit()


## Check if there is persisted state.
func can_restore() -> bool:
	return scene != null


## Save the game state (if [persist_progress] is [code]true[/code])
func save() -> void:
	if not persist_progress:
		return

	var e := ResourceSaver.save(_saved_game, SAVE_PATH)
	if e != OK:
		push_error("Failed to save state to %s: %d %s" % [SAVE_PATH, e, error_string(e)])
