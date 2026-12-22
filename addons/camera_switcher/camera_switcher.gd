# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
extends Node
## Switch between regular [Camera2D] nodes with a tween, and go back to the previous camera.
##
## Cameras are kept in a stack. The camera that is current when the first switch happens
## is the main camera, at the bottom. [method switch_to] puts a camera on top and tweens to
## it. [method switch_back] takes a camera out of the stack, and tweens to the camera below
## it if it was on top. The stack is cleared when the current scene exits the tree.
## [br][br]
## The camera that is switched to becomes current right away. Its [member Camera2D.offset]
## is set so the screen stays where it was, and tweened back, together with its
## [member Camera2D.zoom]. So the camera follows its target and keeps its limits and smoothing
## during the tween.
## [br][br]
## A camera that is only switched to can start with [member Camera2D.enabled] off, so it
## doesn't become the current camera by itself when it enters the tree. It's enabled when
## it's switched to.

const DEFAULT_DURATION := 1.0
## A curve that starts and stops gently. With [constant Tween.TRANS_LINEAR], the camera would
## start and stop at full speed, and the ease type would make no difference.
const DEFAULT_TRANSITION := Tween.TRANS_SINE
const DEFAULT_EASE := Tween.EASE_IN_OUT

var _stack: Array[Camera2D] = []
var _tween: Tween
## The camera whose offset and zoom are being tweened.
var _tweened_camera: Camera2D
var _original_offset: Vector2
var _original_zoom: Vector2
## Whether the zoom is tweened too. Only when it changes, so other code can tween the zoom
## of a camera that is switched to, like when the player gets the longer thread.
var _tweens_zoom: bool


## Make [param camera] the current camera, tweening to it for [param duration] seconds.
## With a duration of 0, switch right away.
## If the camera is already in the stack, it moves to the top.
## Nothing happens if there is no current camera to go back to later.
func switch_to(
	camera: Camera2D,
	duration: float = DEFAULT_DURATION,
	transition_type: Tween.TransitionType = DEFAULT_TRANSITION,
	ease_type: Tween.EaseType = DEFAULT_EASE,
) -> void:
	if not is_instance_valid(camera):
		push_error("Can't switch to a camera that doesn't exist.")
		return
	_drop_freed_cameras()
	if not _start_stack():
		return
	if not _stack.is_empty() and _stack.back() == camera:
		return
	_stack.erase(camera)
	_stack.append(camera)
	_tween_to(camera, duration, transition_type, ease_type)


## Take [param camera] out of the stack. If it was the current camera, tween to the camera
## below it, which is the one that was current before. The main camera can't be taken out.
func switch_back(
	camera: Camera2D,
	duration: float = DEFAULT_DURATION,
	transition_type: Tween.TransitionType = DEFAULT_TRANSITION,
	ease_type: Tween.EaseType = DEFAULT_EASE,
) -> void:
	_drop_freed_cameras()
	var index := _stack.find(camera)
	if index <= 0:
		return
	var was_on_top := index == _stack.size() - 1
	_stack.remove_at(index)
	if was_on_top:
		_tween_to(_stack.back(), duration, transition_type, ease_type)


## The camera on top of the stack, or the current camera of the viewport if nothing was
## switched yet. During a tween, this is the camera being tweened to.
func get_active_camera() -> Camera2D:
	_drop_freed_cameras()
	if not _stack.is_empty():
		return _stack.back()
	return get_viewport().get_camera_2d()


## Return true while tweening between two cameras.
func is_switching() -> bool:
	return _tween != null and _tween.is_running()


func _drop_freed_cameras() -> void:
	for index in range(_stack.size() - 1, -1, -1):
		if not is_instance_valid(_stack[index]):
			_stack.remove_at(index)


## Put the current camera at the bottom of the stack, if the stack is empty. Return false
## if there is no camera to put there.
func _start_stack() -> bool:
	if not _stack.is_empty():
		return true
	var main_camera := get_viewport().get_camera_2d()
	if not main_camera:
		push_warning("There is no current camera to go back to, so not switching.")
		return false
	_stack.append(main_camera)
	var scene := get_tree().current_scene
	if scene and not scene.tree_exiting.is_connected(_clear):
		scene.tree_exiting.connect(_clear, CONNECT_ONE_SHOT)
	return true


func _clear() -> void:
	_stop_tween()
	_stack.clear()


## Make [param camera] current and tween from what is on the screen now, which can be the
## middle of another tween.
func _tween_to(
	camera: Camera2D,
	duration: float,
	transition_type: Tween.TransitionType,
	ease_type: Tween.EaseType,
) -> void:
	var current_camera := get_viewport().get_camera_2d()
	var start_center := Vector2.ZERO
	var start_zoom := camera.zoom
	if current_camera:
		start_center = current_camera.get_screen_center_position()
		start_zoom = current_camera.zoom
	_stop_tween()

	if not camera.is_inside_tree():
		return
	camera.enabled = true
	camera.make_current()
	# The camera wasn't updating while it wasn't current. Start it where it is now,
	# instead of smoothing from where it was the last time it was current.
	camera.align()
	camera.reset_smoothing()
	if duration <= 0.0 or not current_camera:
		return

	_tweened_camera = camera
	_original_offset = camera.offset
	_original_zoom = camera.zoom
	_tweens_zoom = not start_zoom.is_equal_approx(_original_zoom)
	camera.zoom = start_zoom
	camera.force_update_scroll()
	camera.offset += start_center - camera.get_screen_center_position()

	_tween = create_tween().set_parallel().set_trans(transition_type).set_ease(ease_type)
	_tween.tween_property(camera, "offset", _original_offset, duration)
	if _tweens_zoom:
		_tween.tween_property(camera, "zoom", _original_zoom, duration)
	_tween.finished.connect(_stop_tween)


## Stop the tween, if any, and give the tweened camera back its offset and zoom.
func _stop_tween() -> void:
	if _tween:
		_tween.kill()
		_tween = null
	if is_instance_valid(_tweened_camera):
		_tweened_camera.offset = _original_offset
		if _tweens_zoom:
			_tweened_camera.zoom = _original_zoom
	_tweened_camera = null
