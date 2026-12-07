# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
@tool
class_name RetellingManager
extends Node2D
## @experimental
##
## Manage the retelling at the Eternal Loom.
##
## Coordinate an array of threadlings to join the StoryWeaver at the Eternal Loom
## for listening the retelling.
## Call [method RetellingThreadling.go_to_the_loom] on each threadling so they join.
## Call [method EternalLoom.show_retelling_dialogue] when all threadlings have joined.
## May call [method RetellingThreadling.become_helper] on one threadling (at random).
## Call [method RetellingThreadling.leave_the_loom] on each tothreadling so they leave.

## The array of retelling threadlings in Fray's End.
@export var threadlings: Array[RetellingThreadling] = []

var _waiting_for_threadlings: Array[RetellingThreadling] = []

## The Eternal Loom, for listening to signals and calling
## [method EternalLoom.show_retelling_dialogue].
@onready var eternal_loom: EternalLoom = %EternalLoom


func _ready() -> void:
	if Engine.is_editor_hint():
		return

	eternal_loom.retelling_started.connect(_on_eternal_loom_retelling_started)
	eternal_loom.retelling_finished.connect(_on_eternal_loom_retelling_finished)
	eternal_loom.give_retelling_upgrade.connect(_on_eternal_loom_give_retelling_upgrade)


func _on_eternal_loom_retelling_started() -> void:
	_waiting_for_threadlings = threadlings.duplicate()

	var travel_times: Array[float] = []

	# Prepare each threadling and calculate its travel time.
	for t: RetellingThreadling in threadlings:
		var travel_time: float = t.prepare_walk()
		travel_times.append(travel_time)

	# The slowest threadling determines the target arrival time.
	var target_time: float = float(travel_times.max())

	# Start each threadling with a delay so they arrive together.
	for i in range(threadlings.size()):
		var threadling: RetellingThreadling = threadlings[i]
		var delay: float = target_time - travel_times[i]

		_start_threadling_after_delay(threadling, delay)


func _start_threadling_after_delay(threadling: RetellingThreadling, delay: float) -> void:
	threadling.loom_reached.connect(
		_on_loom_reached,
		CONNECT_ONE_SHOT | CONNECT_APPEND_SOURCE_OBJECT,
	)

	if delay > 0.0:
		await get_tree().create_timer(delay).timeout

	threadling.go_to_the_loom()


func _on_loom_reached(threadling: RetellingThreadling) -> void:
	_waiting_for_threadlings.erase(threadling)

	if _waiting_for_threadlings.size() == 0:
		eternal_loom.show_retelling_dialogue()


func _on_eternal_loom_retelling_finished() -> void:
	for t: RetellingThreadling in threadlings:
		t.leave_the_loom()


func _on_eternal_loom_give_retelling_upgrade(type: InventoryItem.ItemType) -> void:
	var t: RetellingThreadling = threadlings.pick_random()
	t.become_helper(type)
