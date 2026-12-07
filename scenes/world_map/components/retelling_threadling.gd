# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
@tool
class_name RetellingThreadling
extends Node2D
## @experimental
##
## A character to hear the retelling at the Eternal Loom.
##
## It walks a path to join the retelling.
## It may walk a bit closer to the StoryWeaver for offering help.
## It walks the reverse path to leave.
##
## The character only appears and becomes interactible during the retelling.

## Emitted when this threadling reached the Eternal Loom by walking.
signal loom_reached

## The walking path.
@export var enter_path: Path2D

## The closer position to the player
var _closer_position: Vector2

@onready var threadling: CharacterRandomizer = %Threadling
@onready var path_walk_behavior: PathWalkBehavior = %PathWalkBehavior


## Return the reversed version of the given path.
static func reverse_path(path: Path2D) -> Path2D:
	var reversed_path := Path2D.new()
	var curve := Curve2D.new()
	var src := path.curve

	for i in range(src.point_count - 1, -1, -1):
		curve.add_point(src.get_point_position(i), src.get_point_out(i), src.get_point_in(i))

	reversed_path.curve = curve
	return reversed_path


func _ready() -> void:
	if Engine.is_editor_hint():
		return

	hide_threadling()


## Hide and deactivate the threadling.
func hide_threadling() -> void:
	threadling.visible = false
	threadling.process_mode = Node.PROCESS_MODE_DISABLED


## Prepare the threadling's walking speed and calculate its travel time.
func prepare_walk() -> float:
	path_walk_behavior.walking_path = enter_path

	# Randomize the speed of each threadlingthreadling.
	path_walk_behavior.speeds = CharacterSpeeds.new()
	path_walk_behavior.speeds.walk_speed = randf_range(175, 264)

	var path_distance: float = enter_path.curve.get_baked_length()
	var walk_speed: float = path_walk_behavior.speeds.walk_speed
	var travel_time: float = path_distance / walk_speed

	return travel_time


## Walk the path to the loom and then emit loom_reached.
func go_to_the_loom() -> void:
	threadling.randomize_character()
	threadling.visible = true
	threadling.process_mode = Node.PROCESS_MODE_INHERIT

	await path_walk_behavior.ending_reached

	path_walk_behavior.process_mode = Node.PROCESS_MODE_DISABLED
	threadling.velocity = Vector2.ZERO
	loom_reached.emit()


## Walk a bit closer to the StoryWeaver.
func become_helper(type: InventoryItem.ItemType) -> void:
	GameState.global.obtain_help(type, threadling.character_seed)

	var closer_path := Path2D.new()
	enter_path.add_sibling(closer_path)
	closer_path.global_position = enter_path.global_position

	var curve := Curve2D.new()
	curve.add_point(Vector2.ZERO)

	var player := get_tree().get_first_node_in_group("player") as Node2D
	_closer_position = threadling.global_position.direction_to(player.global_position) * 100.0

	curve.add_point(_closer_position)
	closer_path.curve = curve

	path_walk_behavior.walking_path = closer_path
	path_walk_behavior.process_mode = Node.PROCESS_MODE_INHERIT

	await path_walk_behavior.ending_reached

	path_walk_behavior.process_mode = Node.PROCESS_MODE_DISABLED
	threadling.velocity = Vector2.ZERO


## Walk the path to the loom in reverse direction, and then hide.
## If it got closer to the StoryWeaver, also consider that point for the path.
func leave_the_loom() -> void:
	var leave_path := RetellingThreadling.reverse_path(enter_path)
	enter_path.add_sibling(leave_path)
	leave_path.global_position = enter_path.global_position

	if _closer_position:
		leave_path.curve.add_point(_closer_position, Vector2.ZERO, Vector2.ZERO, 0)

	path_walk_behavior.walking_path = leave_path
	path_walk_behavior.process_mode = Node.PROCESS_MODE_INHERIT

	await path_walk_behavior.ending_reached

	hide_threadling()
