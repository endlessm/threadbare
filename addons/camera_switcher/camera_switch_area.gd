# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
@tool
class_name CameraSwitchArea
extends Area2D
## Switch to a camera while the player is in this area, and back when the player leaves.
##
## It uses [method CameraSwitcher.switch_to] and [method CameraSwitcher.switch_back], so areas
## can overlap: leaving one area goes back to the camera of the other. If the player is already
## inside when the level starts, it switches right away, without a tween.
## [br][br]
## Add a [CollisionShape2D] or [CollisionPolygon2D] for the area, and usually the camera as a
## child too.

## Emitted when the player enters the area, after switching to [member camera].
signal player_entered

## Emitted when the player leaves the area, after switching back from [member camera].
signal player_exited

const CameraSwitcherScript := preload("res://addons/camera_switcher/camera_switcher.gd")

## The camera to switch to. If it's not set, the first [Camera2D] child.
@export var camera: Camera2D:
	set = _set_camera

## How long the tween to the camera, and back, takes.
@export_range(0.0, 5.0, 0.1, "suffix:s") var duration := CameraSwitcherScript.DEFAULT_DURATION

## The curve of the tween.
@export var transition_type: Tween.TransitionType = CameraSwitcherScript.DEFAULT_TRANSITION

## Which ends of the curve are eased.
@export var ease_type: Tween.EaseType = CameraSwitcherScript.DEFAULT_EASE

## The process frame in which this area was ready.
var _ready_frame: int


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if not camera:
		camera = _find_child_camera()
	_ready_frame = Engine.get_process_frames()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray
	if not camera and not _find_child_camera():
		warnings.append("Camera must be set, or be a child.")
	return warnings


func _find_child_camera() -> Camera2D:
	for child in get_children():
		if child is Camera2D:
			return child
	return null


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	# Overlaps are found in the first physics frame, before anything is drawn. A player that is
	# inside from the start should see this camera right away, not a tween from the main one.
	var at_start := Engine.get_process_frames() - _ready_frame <= 1
	CameraSwitcher.switch_to(camera, 0.0 if at_start else duration, transition_type, ease_type)
	player_entered.emit()


func _on_body_exited(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	CameraSwitcher.switch_back(camera, duration, transition_type, ease_type)
	player_exited.emit()


func _set_camera(new_camera: Camera2D) -> void:
	camera = new_camera
	update_configuration_warnings()
