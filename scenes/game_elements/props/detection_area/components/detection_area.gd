# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
@tool
class_name DetectionArea
extends Area2D
## @experimental
##
## Area for stealth games that tells when the player is seen, lost and detected.
##
## The player is in sight when inside this area, without anything in between that blocks the
## [member sight_ray_cast]. After being in sight for [member time_to_detect_player], the player is
## detected. Connect to the signals to decide what to do about it.
## [br][br]
## It can be the sight of an enemy like the [Guard], or be alone in the level. To point it to where
## a character walks, add a [RotateToVelocityBehavior] as a child.
## [br][br]
## This script automatically configures the correct [member collision_layer] and
## [member collision_mask] values to detect the player.

## Emitted when the player is in sight for the first time since entering this area.
signal player_seen

## Emitted when the player leaves this area after being seen.
signal player_lost(last_position: Vector2)

## Emitted when the player is detected.
signal player_detected(player: Node2D)

## Transparent, so the shapes are displayed as outlines. This area usually overlaps others.
const SHAPE_DEBUG_COLOR := Color(1.0, 0.35, 0.2, 0.0)

## RayCast used to detect if the sight to the player is blocked. It should only collide with sight
## occluders and not with walls, so for example water doesn't block the sight. Without one, nothing
## blocks the sight.
@export var sight_ray_cast: RayCast2D

## Optional progress bar that shows how close the player is to being detected.
@export var awareness_bar: TextureProgressBar

## Optional area in which the player is instantly detected, if nothing blocks the sight. For
## example, to detect a player that touches an enemy from behind.
@export var instant_detection_area: Area2D

## Whether the player is instantly detected if it's in sight when entering this area.
@export var player_instantly_detected_on_sight: bool = false

## Time required to detect the player.
@export_range(0.1, 5, 0.1, "or_greater", "suffix:s") var time_to_detect_player: float = 1.0:
	set = _set_time_to_detect_player

## Whether the player was seen and is still in this area. It can be hidden behind something.
var is_detecting: bool = false:
	set = _set_is_detecting

var _player: Node2D
var _is_player_detected: bool = false

# For how many seconds the player was in sight. The [member awareness_bar] can't keep it, because
# it rounds its value, which adds up in each frame.
var _awareness: float = 0.0


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_CHILD_ORDER_CHANGED when Engine.is_editor_hint():
			_recolor_shapes()


func _ready() -> void:
	collision_layer = 0
	collision_mask = 0
	set_collision_mask_value(Enums.CollisionLayers.PLAYERS, true)
	if Engine.is_editor_hint():
		set_process(false)
		return

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if instant_detection_area:
		instant_detection_area.body_entered.connect(_on_instant_detection_area_body_entered)
	_set_time_to_detect_player(time_to_detect_player)
	_update_processing()


func _process(delta: float) -> void:
	var is_in_sight := _player != null and not _is_sight_blocked(_player)
	if is_in_sight:
		is_detecting = true

	_awareness = move_toward(_awareness, time_to_detect_player if is_in_sight else 0.0, delta)
	_update_awareness_bar()

	if _awareness >= time_to_detect_player:
		_detect(_player)
	_update_processing()


## Only process while the awareness is changing.
func _update_processing() -> void:
	set_process(not _is_player_detected and (_player != null or _awareness > 0.0))


func _update_awareness_bar() -> void:
	if not awareness_bar:
		return
	awareness_bar.value = _awareness
	awareness_bar.visible = awareness_bar.ratio > 0.0
	awareness_bar.modulate.a = clampf(awareness_bar.ratio, 0.5, 1.0)


func _is_sight_blocked(body: Node2D) -> bool:
	if not sight_ray_cast:
		return false
	sight_ray_cast.target_position = sight_ray_cast.to_local(body.global_position)
	sight_ray_cast.force_raycast_update()
	return sight_ray_cast.is_colliding()


func _detect(player: Node2D) -> void:
	_is_player_detected = true
	if awareness_bar:
		awareness_bar.ratio = 1.0
		awareness_bar.tint_progress = Color.RED
		awareness_bar.visible = true
	_update_processing()
	player_detected.emit(player)


func _set_is_detecting(new_is_detecting: bool) -> void:
	if is_detecting == new_is_detecting:
		return
	is_detecting = new_is_detecting
	if is_detecting:
		player_seen.emit()


func _set_time_to_detect_player(new_time_to_detect_player: float) -> void:
	time_to_detect_player = new_time_to_detect_player
	if awareness_bar and not Engine.is_editor_hint():
		awareness_bar.max_value = time_to_detect_player


func _on_body_entered(body: Node2D) -> void:
	_player = body
	_update_processing()
	if _is_sight_blocked(body):
		return
	if player_instantly_detected_on_sight or _is_player_detected:
		_detect(body)
	else:
		is_detecting = true


func _on_body_exited(body: Node2D) -> void:
	_player = null
	_update_processing()
	if is_detecting:
		is_detecting = false
		player_lost.emit(body.global_position)


func _on_instant_detection_area_body_entered(body: Node2D) -> void:
	if not _is_sight_blocked(body):
		_detect(body)


## Note: A CollisionPolygon2D doesn't have a debug color.
func _recolor_shapes() -> void:
	for child: Node in get_children():
		if child is CollisionShape2D:
			child.debug_color = SHAPE_DEBUG_COLOR
