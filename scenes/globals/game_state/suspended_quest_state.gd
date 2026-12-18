# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
class_name SuspendedQuestState
extends Resource
## [QuestState] and [PerSceneState] for a quest that was started then abandoned.

@export var quest: QuestState
@export var scene: PerSceneState

## For an [ExternalQuest]: the state of the StoryQuest when it was abandoned, as
## JSON text from [method to_json_data], to send back when the player continues
## it. This game doesn't read it, because it refers to the scenes and resources
## of the StoryQuest.
@export var external_state: String


func _init(quest_state: QuestState = null, scene_state: PerSceneState = null) -> void:
	quest = quest_state
	scene = scene_state


## Return this state as a JSON-compatible value, so a StoryQuest played as an
## [ExternalQuest] can send it to the game that embeds it. Only the plain values
## are kept: the quest is the one of the StoryQuest, so it's left out, and the
## threads are kept by type.
func to_json_data() -> Variant:
	var items: Array[Dictionary] = []
	for tagged: TaggedItem in quest.inventory.items:
		items.append(
			{
				"type": tagged.item.type_name(),
				"source_scene": tagged.source_scene,
				"source_node": str(tagged.source_node),
			}
		)
	var data := {
		"facts": quest.facts,
		"challenge_start_scene": quest.challenge_start_scene,
		"lives": quest.player.lives,
		"abilities": quest.player.abilities,
		"inventory": items,
		"scene": {
			"path": scene.path,
			"spawn_point": str(scene.spawn_point),
			"intro_dialogue_shown": scene.intro_dialogue_shown,
			"facts": scene.facts,
		},
	}
	return JSON.from_native(data)


## Return the state from [param json_data], made by [method to_json_data], for
## [param story_quest]. Return null if it isn't valid. Objects are never
## decoded, because the data comes from another page.
static func from_json_data(json_data: Variant, story_quest: Quest) -> SuspendedQuestState:
	var data: Variant = JSON.to_native(json_data)
	if data is not Dictionary or data.get("scene") is not Dictionary:
		return null
	var scene_data: Dictionary = data["scene"]
	var scene_path := str(scene_data.get("path", ""))
	if not ResourceLoader.exists(scene_path, "PackedScene"):
		return null

	var player_state := PlayerState.new()
	player_state.lives = int(data.get("lives", PlayerState.MAX_LIVES))
	player_state.abilities = int(data.get("abilities", 0))

	var quest_state := QuestState.new(story_quest, player_state)
	var facts: Variant = data.get("facts")
	if facts is Dictionary:
		for key: Variant in facts:
			if key is String:
				quest_state.facts[key] = facts[key]
	var challenge_start_scene := str(data.get("challenge_start_scene", ""))
	if ResourceLoader.exists(challenge_start_scene, "PackedScene"):
		quest_state.challenge_start_scene = challenge_start_scene

	var items: Variant = data.get("inventory")
	if items is Array:
		for item_data: Variant in items:
			if item_data is not Dictionary:
				continue
			var type_key := str(item_data.get("type", "")).to_upper()
			if not InventoryItem.ItemType.has(type_key):
				continue
			var tagged := TaggedItem.new()
			tagged.item = InventoryItem.with_type(InventoryItem.ItemType[type_key])
			tagged.quest_path = story_quest.resource_path
			tagged.source_scene = str(item_data.get("source_scene", ""))
			tagged.source_node = NodePath(str(item_data.get("source_node", "")))
			quest_state.inventory.items.append(tagged)

	var scene_state := PerSceneState.new(scene_path)
	scene_state.spawn_point = NodePath(str(scene_data.get("spawn_point", "")))
	scene_state.intro_dialogue_shown = bool(scene_data.get("intro_dialogue_shown", false))
	var scene_facts: Variant = scene_data.get("facts")
	if scene_facts is Dictionary:
		scene_state.facts = scene_facts
	return SuspendedQuestState.new(quest_state, scene_state)
