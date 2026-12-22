# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
@tool
class_name CameraPathBehavior
extends BaseCamera2DBehavior
## Keep a [Camera2D] on a [Path2D], at the point of the path closest to a target.
##
## Add it as a child of the camera. The camera moves along the path as the target moves.
## Turn on position smoothing in the camera, so it glides instead of following the target
## exactly.

## The path that the camera follows.
@export var follow_path: Path2D:
	set = _set_follow_path

## The node that the camera follows, usually the player.
@export var target: Node2D:
	set = _set_target


func _ready() -> void:
	if Engine.is_editor_hint():
		set_physics_process(false)
		return
	# Deferred, so a SpawnPoint has moved the target already.
	_place_camera_now.call_deferred()


func _physics_process(_delta: float) -> void:
	_move_camera()


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := super._get_configuration_warnings()
	if not follow_path:
		warnings.append("Follow path must be set.")
	elif not follow_path.curve or follow_path.curve.point_count == 0:
		warnings.append("Follow path needs a curve with points.")
	if not target:
		warnings.append("Target must be set.")
	return warnings


## Move the camera to the point of the path closest to the target. Return false if there is
## nothing to move.
func _move_camera() -> bool:
	if not camera or not follow_path or not follow_path.curve or not target:
		return false
	if follow_path.curve.point_count == 0:
		return false
	var closest_point := follow_path.curve.get_closest_point(
		follow_path.to_local(target.global_position)
	)
	camera.global_position = follow_path.to_global(closest_point)
	return true


## Move the camera without smoothing, so it doesn't glide from where it was in the scene.
func _place_camera_now() -> void:
	if not _move_camera():
		return
	camera.reset_smoothing()
	camera.force_update_scroll()


func _set_follow_path(new_follow_path: Path2D) -> void:
	follow_path = new_follow_path
	update_configuration_warnings()


func _set_target(new_target: Node2D) -> void:
	target = new_target
	update_configuration_warnings()
