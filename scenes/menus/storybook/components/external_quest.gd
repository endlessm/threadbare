# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
@tool
class_name ExternalQuest
extends StoryQuest
## A StoryQuest that is not part of this game, but a separate web build.
##
## The Storybook lists it like the other quests. Choosing it opens [member url]
## in the browser, with the game settings in the query string, so the
## StoryQuest plays with the same volumes, language and input settings.
## [br][br]
## This is the fallback solution: the player can't come back from the
## StoryQuest to this game, so the quest can't be completed here.

## Opens a URL. Tests replace it to capture the URL instead of opening it.
static var open_url: Callable = OS.shell_open

## The URL of the web build, like [code]https://example.com/my-quest/[/code].
## The StoryQuest is the opening quest of that build, which starts directly
## with the hash [constant SceneSwitcher.OPENING_QUEST_HASH].
@export var url: String


## Return the URL that starts the StoryQuest directly, with
## [param settings_text] in the query string. Other query parameters in
## [member url] are kept, and a hash in it is replaced.
func get_launch_url(settings_text: String) -> String:
	var base := url.get_slice("#", 0)
	var separator := "&" if "?" in base else "?"
	return (
		base + separator + Settings.URL_PARAMETER + "="
		+ settings_text.uri_encode() + "#" + SceneSwitcher.OPENING_QUEST_HASH
	)


## On the web, return the URL that starts the StoryQuest in an iframe, see
## [ExternalQuestPlayer]. The settings are passed in a message instead.
## [br][br]
## For testing with local servers, the query parameter
## [code]external_quest_origin[/code] of this page replaces the origin of
## [member url], like
## [code]http://127.0.0.1:8060/?external_quest_origin=http://127.0.0.1:8061[/code].
func get_frame_url() -> String:
	var frame_url := url.get_slice("#", 0) + "#" + SceneSwitcher.OPENING_QUEST_HASH
	if not OS.has_feature("web"):
		return frame_url
	var query := "new URLSearchParams(window.location.search).get('external_quest_origin')"
	var origin_override: Variant = JavaScriptBridge.eval(query)
	if origin_override is not String or not origin_override:
		return frame_url
	var parsed: JavaScriptObject = JavaScriptBridge.create_object("URL", frame_url)
	return str(origin_override) + parsed.pathname + parsed.search + parsed.hash


## Open the web build with the current game settings.
func open() -> void:
	var launch_url := get_launch_url(Settings.get_settings_text())
	var err: Variant = open_url.call(launch_url)
	if err is int and err != OK:
		push_error("Failed to open %s: %s" % [launch_url, error_string(err)])
