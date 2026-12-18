# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
class_name ExternalQuestPlayer
extends Node
## Plays an [ExternalQuest], pausing the game with an [ExternalQuestOverlay].
##
## Add it to the tree with [member quest] set. If [member enabled], it plays
## the quest seamlessly, in an iframe on top of this game. Otherwise it opens
## the quest in the browser, and pauses the game, music included, with a message
## to check the browser and a button to resume. That's the fallback solution.
## [br][br]
## For the seamless solution, add it after [method GameState.set_quest] with
## that quest:
## [br]1. It pauses the game with a loading message, keeping the music, and
##    loads the StoryQuest in an iframe behind the game canvas. The message
##    shows the download progress that the StoryQuest page reports, and a
##    button to cancel, which abandons the quest. If loading fails, it abandons
##    the quest and tells the player, who can then resume.
## [br]2. When the StoryQuest is ready, it fades out, pauses the game and the
##    music, shows the iframe on top and sends it the settings.
## [br]3. When the StoryQuest returns, it removes the iframe, applies the
##    settings and the threads that the StoryQuest returned, and fades in.
## [br][br]
## If the player abandons the quest from the pause menu of the StoryQuest, it's
## suspended like the other quests, with the state that the StoryQuest returns.
## Playing it again sends that state back, so the StoryQuest continues there,
## unless the player chose to restart it.
## [br][br]
## Meanwhile the URL hash shows the quest, so reloading the page plays it
## again, see [method SceneSwitcher.set_external_quest_hash].
## [br][br]
## The messages are JSON strings sent with [code]postMessage()[/code], see
## [constant SceneSwitcher.EXTERNAL_QUEST_READY] for the other side.

## Emitted at the end: after returning from the StoryQuest, after cancelling
## or failing to load it, or after resuming from the fallback message.
signal finished

## Emitted when the StoryQuest returns, with the data of the return message.
signal returned(data: Dictionary)

enum State {
	LOADING,
	PLAYING,
	FAILED,
	IN_BROWSER,
	DONE,
}

const OVERLAY_SCENE: PackedScene = preload("uid://gf9fifevgoh9u")

## The style of the iframe while it loads. It's behind the game canvas instead
## of hidden, because browsers may stop running hidden iframes.
const LOADING_STYLE := (
	"position: fixed; inset: 0; width: 100%; height: 100%; border: 0;"
	+ " z-index: -1; pointer-events: none;"
)

## The style of the iframe while it plays, on top of the game canvas.
const PLAYING_STYLE := (
	"position: fixed; inset: 0; width: 100%; height: 100%; border: 0; z-index: 1;"
)

## The id of the iframe element.
const IFRAME_ID := "external-quest"

## Make the iframe fullscreen if the game canvas is. Browsers only allow it
## shortly after a click or key press. If not allowed, leave fullscreen, so the
## iframe is at least visible: only the fullscreen element shows.
const SHOW_FULLSCREEN_SCRIPT := """
(function () {
	const canvas = document.getElementById('canvas');
	if (document.fullscreenElement !== canvas) {
		return;
	}
	const frame = document.getElementById('%s');
	frame.requestFullscreen().catch(() => document.exitFullscreen());
})();
"""

## Make the game canvas fullscreen again if the iframe is. A press in the
## iframe counts for this page too, so it's often allowed when the StoryQuest
## returns. If not, removing the iframe leaves fullscreen.
const HIDE_FULLSCREEN_SCRIPT := """
(function () {
	const frame = document.getElementById('%s');
	if (document.fullscreenElement !== frame) {
		return;
	}
	document.getElementById('canvas').requestFullscreen().catch(() => {});
})();
"""

## Seconds to wait for a message while the StoryQuest loads, before failing.
## The StoryQuest page reports the download progress often, but after the
## download the engine starts silently, which can take a while on slow devices.
## A page that doesn't load at all sends nothing, and the browser doesn't tell
## why for pages of other origins, so this is the only way to notice.
static var load_timeout: float = 30.0

## Whether to play external quests seamlessly. Tests turn it on to play
## without a browser: then messages are passed to [method receive_message].
static var enabled: bool = OS.has_feature("web")

## The quest to play.
var quest: ExternalQuest

var state := State.LOADING

var _overlay: ExternalQuestOverlay
var _timeout_timer: Timer
var _iframe: JavaScriptObject
var _window: JavaScriptObject
var _on_message_ref: JavaScriptObject
var _frame_origin: String


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_overlay = OVERLAY_SCENE.instantiate()
	add_child(_overlay)
	_overlay.button_pressed.connect(_on_overlay_button_pressed)
	if enabled:
		_load()
	else:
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


func _load() -> void:
	# The music keeps playing until the StoryQuest is shown.
	_overlay.show_message(tr("Loading the StoryQuest…"), tr("Cancel"))
	_overlay.show_progress(-1.0)
	_timeout_timer = Timer.new()
	_timeout_timer.one_shot = true
	_timeout_timer.timeout.connect(_fail.bind("No message for %s seconds" % load_timeout))
	add_child(_timeout_timer)
	_timeout_timer.start(load_timeout)
	SceneSwitcher.set_external_quest_hash(quest)
	if OS.has_feature("web"):
		_create_iframe()


func _exit_tree() -> void:
	_remove_iframe()


## Handle a message from the StoryQuest, as a dictionary parsed from its JSON.
func receive_message(data: Dictionary) -> void:
	if state == State.LOADING:
		_timeout_timer.start(load_timeout)
	match data.get("type"):
		SceneSwitcher.EXTERNAL_QUEST_PROGRESS:
			if state == State.LOADING:
				_show_progress(data)
		SceneSwitcher.EXTERNAL_QUEST_ERROR:
			if state == State.LOADING:
				_fail(str(data.get("message", "Unknown error")))
		SceneSwitcher.EXTERNAL_QUEST_READY:
			if state == State.LOADING:
				_play()
		SceneSwitcher.EXTERNAL_QUEST_RETURN:
			if state == State.PLAYING:
				returned.emit(data)


## Show the download progress, or the animation when the total isn't known.
## After the download, the bar stays full while the engine starts, and during
## the fade out.
func _show_progress(data: Dictionary) -> void:
	var loaded := float(data.get("loaded", 0))
	var total := float(data.get("total", 0))
	if total > 0.0:
		_overlay.show_progress(minf(loaded / total, 1.0))
	else:
		_overlay.show_progress(-1.0)


## Loading failed: abandon the quest, and replace the loading message with one
## that the player can dismiss.
func _fail(reason: String) -> void:
	state = State.FAILED
	_timeout_timer.stop()
	push_warning("Could not load the external StoryQuest %s: %s" % [quest.get_frame_url(), reason])
	_remove_iframe()
	GameState.abandon_quest(false)
	SceneSwitcher.restore_scene_hash()
	_overlay.show_message(
		tr("The StoryQuest couldn't be loaded. Check your internet connection and try again."),
		tr("Resume"),
	)


func _on_overlay_button_pressed() -> void:
	match state:
		State.LOADING:
			_cancel()
		State.FAILED, State.IN_BROWSER:
			_finish()


## Stop loading the StoryQuest and abandon the quest.
func _cancel() -> void:
	_timeout_timer.stop()
	_remove_iframe()
	GameState.abandon_quest(false)
	SceneSwitcher.restore_scene_hash()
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


func _play() -> void:
	state = State.PLAYING
	_timeout_timer.stop()
	# The loading message stays during the fade out, which covers it, but it's
	# too late to cancel.
	_overlay.button.hide()
	await Transitions.do_transition(_play_in_frame)
	_finish()


## Between the fade out and the fade in: play the StoryQuest until it returns.
func _play_in_frame() -> void:
	# Close the loading message, keeping the game paused.
	_close_overlay()
	get_tree().paused = true
	MusicPlayer.paused = true
	_show_iframe()
	_send_message(get_start_message())

	var data: Dictionary = await returned

	_remove_iframe()
	apply_return(data)
	SceneSwitcher.restore_scene_hash()
	get_tree().paused = false
	MusicPlayer.paused = false


## Return the message that starts the StoryQuest, with the settings. If the
## player abandoned the quest before from the pause menu of the StoryQuest, it
## also has the state that the StoryQuest returned then, so it continues there.
func get_start_message() -> Dictionary:
	var message := {
		"type": SceneSwitcher.EXTERNAL_QUEST_START,
		"settings": Settings.get_settings_text(),
	}
	var suspended_state: SuspendedQuestState = GameState.global.suspended_quests.get(
		quest.resource_path
	)
	if suspended_state and suspended_state.external_state:
		var suspended: Variant = JSON.parse_string(suspended_state.external_state)
		if suspended != null:
			message["suspended"] = suspended
	return message


## Apply the data of the return message of the StoryQuest: its settings, and
## the threads it collected, in the quest inventory. If it didn't complete,
## abandon the quest. If the player abandoned it from the pause menu of the
## StoryQuest, suspend it with the state that the StoryQuest returned, like the
## other quests, so the player can continue it later from the Storybook.
func apply_return(data: Dictionary) -> void:
	var settings_text: Variant = data.get("settings")
	if settings_text is String:
		Settings.apply_settings_text(settings_text)

	# A previous suspended state is replaced or, if the quest isn't suspended
	# again, discarded, like when continuing other quests.
	GameState.global.suspended_quests.erase(quest.resource_path)

	if not data.get("completed", false):
		var suspended: Variant = data.get("suspended")
		if suspended != null:
			GameState.abandon_quest(true)
			var suspended_state := GameState.global.suspended_quests[quest.resource_path]
			suspended_state.external_state = JSON.stringify(suspended)
		else:
			GameState.abandon_quest(false)
		GameState.save()
		return

	var returned_inventory := InventoryState.new()
	var threads: Variant = data.get("threads", [])
	if threads is Array:
		for index in (threads as Array).size():
			var type_key := str(threads[index]).to_upper()
			if not InventoryItem.ItemType.has(type_key):
				push_warning("Unknown thread type returned: ", threads[index])
				continue
			var item := InventoryItem.with_type(InventoryItem.ItemType[type_key])
			var tagged := TaggedItem.make(item, quest)
			# Threads of the same type need different sources, or they count as one.
			tagged.source_node = NodePath("external_thread_%d" % index)
			returned_inventory.items.append(tagged)
	GameState.quest.inventory.merge(returned_inventory)
	HUD.story_quest_progress.update_visibility()
	GameState.save()


func _create_iframe() -> void:
	var frame_url := quest.get_frame_url()
	var document := JavaScriptBridge.get_interface("document")
	_window = JavaScriptBridge.get_interface("window")
	_frame_origin = JavaScriptBridge.create_object("URL", frame_url).origin

	_on_message_ref = JavaScriptBridge.create_callback(_on_message)
	_window.addEventListener("message", _on_message_ref)

	_iframe = document.createElement("iframe")
	_iframe.id = IFRAME_ID
	_iframe.allow = "autoplay; fullscreen; gamepad"
	_iframe.style.cssText = LOADING_STYLE
	_iframe.src = frame_url
	document.body.appendChild(_iframe)


func _show_iframe() -> void:
	if not _iframe:
		return
	_iframe.style.cssText = PLAYING_STYLE
	JavaScriptBridge.eval(SHOW_FULLSCREEN_SCRIPT % IFRAME_ID)
	_iframe.focus()


func _remove_iframe() -> void:
	if _on_message_ref:
		_window.removeEventListener("message", _on_message_ref)
		_on_message_ref = null
	if _iframe:
		JavaScriptBridge.eval(HIDE_FULLSCREEN_SCRIPT % IFRAME_ID)
		_iframe.remove()
		_iframe = null
		JavaScriptBridge.get_interface("document").getElementById("canvas").focus()


func _send_message(data: Dictionary) -> void:
	if _iframe:
		_iframe.contentWindow.postMessage(JSON.stringify(data), _frame_origin)


func _on_message(args: Array) -> void:
	var event := args[0] as JavaScriptObject
	if str(event.origin) != _frame_origin or event.data is not String:
		return
	var data: Variant = JSON.parse_string(event.data)
	if data is Dictionary:
		receive_message(data)
