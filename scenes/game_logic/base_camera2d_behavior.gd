# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
@tool
@abstract class_name BaseCamera2DBehavior
extends Node
## @experimental
##
## Base class for camera behaviors: nodes that drive a [Camera2D], for example to move it or
## to set its limits. Add them as children of the camera.

## The controlled camera.[br][br]
##
## [b]Note:[/b] If the parent node is a Camera2D and camera isn't set,
## the parent node will be automatically assigned to this variable.
@export var camera: Camera2D:
	set = _set_camera


func _enter_tree() -> void:
	if not camera and get_parent() is Camera2D:
		camera = get_parent()


func _set_camera(new_camera: Camera2D) -> void:
	camera = new_camera
	update_configuration_warnings()


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray
	if not camera:
		warnings.append("Camera must be set.")
	return warnings
