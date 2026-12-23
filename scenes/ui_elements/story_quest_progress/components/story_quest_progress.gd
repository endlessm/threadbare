# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
class_name StoryQuestProgress
extends PanelContainer

const ITEM_SLOT: PackedScene = preload("uid://1mjm4atk2j6e")
const THREADLING = preload("uid://dgrrudegturnw")

@export var player: CharacterBody2D
@export var sokoban_ruleset: RuleEngine

## The head of the current helper threadling, or null if there is no helper.
var _helper_head: AnimatedSprite2D

@onready var items_container: HBoxContainer = %ItemsContainer
@onready var helper_container: CenterContainer = %HelperContainer
@onready var helper_marker: Marker2D = %HelperMarker
@onready var helper_color: ColorRect = %HelperColor


func _ready() -> void:
	GameState.cleared.connect(_on_gamestate_cleared)
	_on_gamestate_cleared()


func _on_gamestate_cleared() -> void:
	GameState.global.helper_changed.connect(_on_helper_state_changed)
	_on_helper_state_changed()


## Show this if there are threads to collect in the current quest, or if there is a helper
## threadling, even outside quests.
func update_visibility() -> void:
	var threads_to_collect := GameState.quest.quest.threads_to_collect if GameState.quest else 0
	var has_helper := GameState.global.helper != null
	visible = (player or sokoban_ruleset) and (threads_to_collect > 0 or has_helper)
	items_container.visible = threads_to_collect > 0
	if not visible:
		return

	# Add one slot for each item in the current quest.
	for i in items_container.get_children():
		items_container.remove_child(i)
		i.queue_free()
	for _i: int in threads_to_collect:
		items_container.add_child(ITEM_SLOT.instantiate())

	if not threads_to_collect:
		return

	var items_collected := GameState.quest.inventory.items
	for i: int in min(items_collected.size(), threads_to_collect):
		var ti := items_collected[i]
		var ghost := GameState.global.inventory._has(ti)
		var item_slot: ItemSlot = items_container.get_child(i) as ItemSlot
		item_slot.start_as_filled(ti.item, ghost)

	# When each new item is collected, it is added to the progress UI.
	if not GameState.quest.inventory.item_collected.is_connected(self._on_item_collected):
		GameState.quest.inventory.item_collected.connect(self._on_item_collected)
	if not GameState.quest.inventory.item_consumed.is_connected(self._on_item_consumed):
		GameState.quest.inventory.item_consumed.connect(self._on_item_consumed)


func _on_helper_state_changed() -> void:
	var has_helper := GameState.global.helper != null
	helper_container.visible = has_helper
	if _helper_head:
		_helper_head.queue_free()
		_helper_head = null
	if has_helper:
		var helper_character: CharacterRandomizer = THREADLING.instantiate()
		add_child(helper_character)
		helper_character.character_seed = GameState.global.helper.character_seed
		helper_character.apply_character_randomizations()
		_helper_head = helper_character.head
		_helper_head.global_position = helper_marker.global_position
		_helper_head.reparent(helper_container)
		_helper_head.process_mode = Node.PROCESS_MODE_DISABLED
		helper_character.queue_free()
		remove_child(helper_character)
		# TODO: store item in game state instead?
		var item := InventoryItem.with_type(GameState.global.helper.helper_type)
		helper_color.color = item.color
	update_visibility()


func _on_item_collected(item: TaggedItem) -> void:
	var ghost := GameState.global.inventory._has(item)
	for child in items_container.get_children():
		var item_slot := child as ItemSlot
		if not item_slot.is_filled():
			item_slot.fill(item.item, ghost)
			return


func _on_item_consumed(item: TaggedItem) -> void:
	# TODO: backwards
	for child in items_container.get_children():
		var item_slot := child as ItemSlot
		if item_slot.is_filled_with_same_item_type_as(item.item):
			item_slot.free_slot()
			return
