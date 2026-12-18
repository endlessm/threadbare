# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
extends Node

## Prefixes to try adding to non-absolute path in URL hash, which may have been stripped to make it
## more human-readable.
const _SCENE_PREFIXES = ["res://", "res://scenes/"]

## Suffix stripped from path to make it more human-readable
const _SCENE_SUFFIX = ".tscn"

## URL hash that starts the opening quest from its first scene, as a new game.
## It doesn't depend on where the quest files are, so another game can start a
## StoryQuest made with the StoryQuest Kit, see [ExternalQuest].
const OPENING_QUEST_HASH = "opening-quest"

## Message from the web page of a StoryQuest in an iframe to the game that
## embeds it, while the engine downloads: [code]loaded[/code] bytes of
## [code]total[/code], which is 0 when unknown. Sent by web/full-size.html, not
## by this script.
const EXTERNAL_QUEST_PROGRESS = "threadbare:progress"

## Message from the web page of a StoryQuest in an iframe to the game that
## embeds it: the engine failed to download or start, with the reason in
## [code]message[/code]. Sent by web/full-size.html, not by this script.
const EXTERNAL_QUEST_ERROR = "threadbare:error"

## Message from a StoryQuest in an iframe to the game that embeds it: it's
## loaded and waits for [constant EXTERNAL_QUEST_START]. See [ExternalQuestPlayer].
const EXTERNAL_QUEST_READY = "threadbare:ready"

## Message to a StoryQuest in an iframe: start the opening quest, with the
## settings of the game that embeds it in [code]settings[/code]. To continue
## the quest where the player abandoned it, [code]suspended[/code] has the
## state that the StoryQuest returned then.
const EXTERNAL_QUEST_START = "threadbare:start"

## Message from a StoryQuest in an iframe, instead of going to the home scene:
## [code]completed[/code] is false if the quest was abandoned,
## [code]threads[/code] has the names of the thread types collected, in order,
## and [code]settings[/code] has the settings. If the player abandoned the
## quest from the pause menu, [code]suspended[/code] has its state, see
## [method SuspendedQuestState.to_json_data].
const EXTERNAL_QUEST_RETURN = "threadbare:return"

## Proxy object for the 'window' DOM object, or null if not running on the web
var _window: JavaScriptObject

## Proxy object for the [method _on_hash_changed] callback, or null if not running on the web
var _on_hash_changed_ref: JavaScriptObject

## True when running on the web in an iframe, started with
## [constant OPENING_QUEST_HASH]: the game that embeds this one plays it as an
## external StoryQuest.
var _is_external_quest: bool

## Proxy object for the callback of messages from the embedding game.
var _on_parent_message_ref: JavaScriptObject

## The last URL that was set by [method _set_hash], if running on the web.
## If we observe the URL changing to something different, the user has edited the URL manually.
var _current_url: String

## Matches the expected absolute path for a scene, with a capture group
## representing a more human-readable substring.
var _scene_rx := RegEx.create_from_string(
	"^" + _SCENE_PREFIXES[-1] + "(?<scene>.+)\\" + _SCENE_SUFFIX + "$"
)


func _ready() -> void:
	if OS.has_feature("web"):
		_window = JavaScriptBridge.get_interface("window")
		_is_external_quest = (
			JavaScriptBridge.eval("window.parent !== window")
			and _window.location.hash == "#" + OPENING_QUEST_HASH
		)
		if _is_external_quest:
			# Wait silently until the embedding game starts the quest.
			get_tree().paused = true
			AudioServer.set_bus_mute(0, true)
		_restore_from_hash.call_deferred()
		_on_hash_changed_ref = JavaScriptBridge.create_callback(_on_hash_changed)
		_window.onhashchange = _on_hash_changed_ref


## On the web, load the world indicated by the URL hash, if any.
func _restore_from_hash() -> void:
	var url_hash: String = _window.location.hash as String
	if url_hash == "#" + OPENING_QUEST_HASH:
		if _is_external_quest:
			_wait_for_start()
		else:
			_start_opening_quest()
	elif url_hash:
		var path: String = url_hash.right(-1).uri_decode()

		var external_quest := _find_external_quest(path)
		if external_quest:
			_replay_external_quest(external_quest)
			return

		if path.is_relative_path():
			if not path.ends_with(_SCENE_SUFFIX):
				path += _SCENE_SUFFIX

			for prefix: String in _SCENE_PREFIXES:
				if ResourceLoader.exists(prefix + path, "PackedScene"):
					path = prefix + path
					break
		# otherwise, this is an absolute uid:// or res:// path
		if ResourceLoader.exists(path, "PackedScene"):
			if GameState.scene and GameState.scene.path == path:
				# The path matches the saved scene. This would happen
				# if the player reloads the page while playing. Don't clear the state.
				pass
			else:
				# Otherwise, treat it as the player is debugging a scene from the web.
				# In that case, do not persist progress and clear the game state.
				# This is the same behavior as if the scene is ran from the editor
				# for testing or debugging.
				GameState.persist_progress = false
				GameState.clear()
				GameState.guess_quest(path)
				for ability: Enums.PlayerAbilities in GameState.DEBUG_PLAYER_ABILITIES:
					GameState.player.set_ability(ability, true)
				# TODO: this duplicates code in GameState._ready, find a way to consolidate.

			# In theory, we might like to avoid switching scene if the specified
			# scene is the default scene. In practice, that will not happen, and
			# if it does, it's harmless enough.
			change_to_file(path)
		else:
			prints("Path", path, "from URL hash", url_hash, "is not a scene; ignoring")


## Show [param quest] in the URL hash while it plays, as the path of its
## folder, like [code]#quests/story_quests/apple_festival[/code]. Reloading the
## page then plays it again, see [method _replay_external_quest]. Call
## [method restore_scene_hash] when it's done.
func set_external_quest_hash(quest: ExternalQuest) -> void:
	var folder := quest.resource_path.get_base_dir()
	_set_hash(folder.trim_prefix(_SCENE_PREFIXES[-1]))


## Show the current scene in the URL hash again, after
## [method set_external_quest_hash].
func restore_scene_hash() -> void:
	var current_scene := get_tree().current_scene
	if current_scene:
		_set_hash(current_scene.scene_file_path)


## Return the [ExternalQuest] in the folder at [param path], relative like in
## the URL hash, or null if there is none.
func _find_external_quest(path: String) -> ExternalQuest:
	if not path.is_relative_path() or path.ends_with(_SCENE_SUFFIX):
		return null
	for prefix: String in _SCENE_PREFIXES:
		var quest_path := prefix.path_join(path).path_join("quest.tres")
		if ResourceLoader.exists(quest_path, "Resource"):
			return load(quest_path) as ExternalQuest
	return null


## Play [param quest] again, after reloading the page while it played. Go to the
## saved scene, where the player chose it, and play it from the start. The
## progress in the quest is lost, because the StoryQuest always starts over.
func _replay_external_quest(quest: ExternalQuest) -> void:
	if not ExternalQuestPlayer.enabled:
		return
	var scene_path: String
	var spawn_point: NodePath
	if GameState.scene and ResourceLoader.exists(GameState.scene.path, "PackedScene"):
		scene_path = GameState.scene.path
		spawn_point = GameState.scene.spawn_point
	else:
		scene_path = ThreadbareProjectSettings.get_setting(ThreadbareProjectSettings.HOME_SCENE)
	change_to_file(scene_path, spawn_point)
	await get_tree().scene_changed

	GameState.set_quest(quest)
	GameState.quest.abandon_scene_path = scene_path
	GameState.quest.abandon_spawn_point = spawn_point
	var quest_player := ExternalQuestPlayer.new()
	quest_player.quest = quest
	get_tree().current_scene.add_child(quest_player)


## Start [constant ThreadbareProjectSettings.OPENING_QUEST] from its first scene,
## clearing the game state like starting a new game from the title screen.
func _start_opening_quest() -> void:
	var opening_quest := _set_opening_quest()
	if opening_quest:
		change_to_file(opening_quest.first_scene)


## Clear the game state and set [constant ThreadbareProjectSettings.OPENING_QUEST]
## as the current quest. Return it, or null if there is none.
func _set_opening_quest() -> Quest:
	var opening_quest := load(
		ThreadbareProjectSettings.get_setting(ThreadbareProjectSettings.OPENING_QUEST)
	) as Quest
	if not opening_quest:
		push_error("No opening quest to start from the URL hash")
		return null
	GameState.clear()
	GameState.set_quest(opening_quest)
	return opening_quest


## Tell the embedding game that this StoryQuest is ready, and wait for its
## [constant EXTERNAL_QUEST_START] message.
func _wait_for_start() -> void:
	# Black while hidden, to fade in when the embedding game starts the quest.
	Transitions.do_out_transition(Transition.Effect.FADE, 0.0)
	_on_parent_message_ref = JavaScriptBridge.create_callback(_on_parent_message)
	_window.addEventListener("message", _on_parent_message_ref)
	_post_to_parent({ "type": EXTERNAL_QUEST_READY })


func _on_parent_message(args: Array) -> void:
	var event := args[0] as JavaScriptObject
	if event.data is not String:
		return
	var data: Variant = JSON.parse_string(event.data)
	if data is not Dictionary or data.get("type") != EXTERNAL_QUEST_START:
		return
	_window.removeEventListener("message", _on_parent_message_ref)
	_on_parent_message_ref = null
	var settings_text: Variant = data.get("settings")
	if settings_text is String:
		Settings.apply_settings_text(settings_text)
	AudioServer.set_bus_mute(0, false)
	get_tree().paused = false
	if data.has("suspended"):
		_continue_opening_quest(data["suspended"])
	else:
		_start_opening_quest()
	Transitions.do_in_transition()


## Continue [constant ThreadbareProjectSettings.OPENING_QUEST] where the player
## abandoned it, from [param suspended], the state that this StoryQuest returned
## then. If it isn't valid, start the quest over.
func _continue_opening_quest(suspended: Variant) -> void:
	var opening_quest := _set_opening_quest()
	if not opening_quest:
		return
	var suspended_state := SuspendedQuestState.from_json_data(suspended, opening_quest)
	if not suspended_state:
		push_warning("Invalid suspended state of the StoryQuest, starting it over")
		change_to_file(opening_quest.first_scene)
		return
	GameState.global.suspended_quests[opening_quest.resource_path] = suspended_state
	GameState.restore_quest()
	change_to_file(GameState.scene.path, GameState.scene.spawn_point)


## Return the message for the embedding game when leaving the StoryQuest, see
## [constant EXTERNAL_QUEST_RETURN].
func get_return_message() -> Dictionary:
	var threads: Array[String] = []
	if GameState.quest:
		for tagged: TaggedItem in GameState.quest.inventory.items:
			threads.append(tagged.item.type_name())
	var message := {
		"type": EXTERNAL_QUEST_RETURN,
		"completed": GameState.quest != null,
		"threads": threads,
		"settings": Settings.get_settings_text(),
	}
	var opening_quest_path := ResourceUID.ensure_path(
		ThreadbareProjectSettings.get_setting(ThreadbareProjectSettings.OPENING_QUEST)
	)
	var suspended_state: SuspendedQuestState = GameState.global.suspended_quests.get(
		opening_quest_path
	)
	if not GameState.quest and suspended_state:
		message["suspended"] = suspended_state.to_json_data()
	return message


## Instead of going to the home scene, return to the embedding game, and wait
## silently until it removes this one.
func _return_to_parent() -> void:
	_post_to_parent(get_return_message())
	get_tree().paused = true
	AudioServer.set_bus_mute(0, true)


func _post_to_parent(data: Dictionary) -> void:
	# The embedding game checks where messages come from. The data isn't
	# secret, so any parent origin is fine.
	_window.parent.postMessage(JSON.stringify(data), "*")


func _is_home_scene(scene_path: String) -> bool:
	var home_scene: String = ThreadbareProjectSettings.get_setting(
		ThreadbareProjectSettings.HOME_SCENE
	)
	return ResourceUID.ensure_path(home_scene) == ResourceUID.ensure_path(scene_path)


## On the web, update or clear the URL hash to indicate the current world.
func _set_hash(resource_path: String) -> void:
	if _window:
		var rx_match: RegExMatch = _scene_rx.search(resource_path)
		var url_hash: String = rx_match.get_string("scene") if rx_match else resource_path

		var url: JavaScriptObject = JavaScriptBridge.create_object("URL", _window.location.href)
		url.hash = "#" + url_hash
		# Replace the current URL rather than simply updating window.location to
		# avoid creating misleading history entries that don't work if you press
		# the browser's back button.
		_current_url = url.href
		_window.location.replace(url.href)


func _on_hash_changed(_args: Array) -> void:
	# Compare the current URL, not the new URL of the event. The events arrive
	# later, so after two changes in a row from _set_hash(), the event of the
	# first one doesn't match _current_url anymore.
	if _window.location.href != _current_url:
		_restore_from_hash()


## Change to the scene at [param scene_path], placing the player at [param
## spawn_point] if provided, with the given transition. The game is saved in the
## process.
func change_to_file_with_transition(
	scene_path: String,
	spawn_point: NodePath = ^"",
	enter_transition: Transition.Effect = Transition.Effect.LEFT_TO_RIGHT_WIPE,
	exit_transition: Transition.Effect = Transition.Effect.LEFT_TO_RIGHT_WIPE,
) -> void:
	assert(scene_path != "")

	var err := ResourceLoader.load_threaded_request(scene_path)
	if err != OK:
		push_error("Failed to start loading %s: %s" % [scene_path, error_string(err)])
		return

	await Transitions.do_transition(
		func() -> void:
			change_to_packed(ResourceLoader.load_threaded_get(scene_path), spawn_point),
		enter_transition,
		exit_transition,
	)


## Change to [param scene], placing the player at [param spawn_point] if
## provided, with the given transition. The game is saved in the process.
func change_to_packed_with_transition(
	scene: PackedScene,
	spawn_point: NodePath = ^"",
	enter_transition: Transition.Effect = Transition.Effect.LEFT_TO_RIGHT_WIPE,
	exit_transition: Transition.Effect = Transition.Effect.LEFT_TO_RIGHT_WIPE,
) -> void:
	assert(scene != null)

	Transitions.do_transition(
		change_to_packed.bind(scene, spawn_point),
		enter_transition,
		exit_transition,
	)


## Reload the current scene, with a transition, and save the game.
func reload_with_transition(
	enter_transition: Transition.Effect = Transition.Effect.FADE,
	exit_transition: Transition.Effect = Transition.Effect.FADE,
) -> void:
	Transitions.do_transition(_reload, enter_transition, exit_transition)


func _reload() -> void:
	get_tree().reload_current_scene()
	GameState.save()


## Change to the scene at [param scene_path], placing the player at [param
## spawn_point] if provided, with no transition. The game is saved in the
## process.
func change_to_file(scene_path: String, spawn_point: NodePath = ^"") -> void:
	assert(scene_path != "")

	var scene: PackedScene = load(scene_path)
	if scene:
		change_to_packed(scene, spawn_point)


## Change to [param scene], placing the player at [param spawn_point] if
## provided, with no transition. The game is saved in the process.
func change_to_packed(scene: PackedScene, spawn_point: NodePath = ^"") -> void:
	assert(scene != null)

	if _is_external_quest and _is_home_scene(scene.resource_path):
		_return_to_parent()
		return

	if get_tree().change_scene_to_packed(scene) == OK:
		_set_hash(scene.resource_path)

		# This saves the game.
		GameState.set_scene(scene.resource_path, spawn_point)
