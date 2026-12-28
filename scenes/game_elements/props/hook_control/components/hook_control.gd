# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
class_name HookControl
extends Node2D
## @experimental
##
## Control for the grappling hook.
##
## Handles the input to control the aiming and throwing.
## This is a piece of the grappling hook mechanic.
## [br][br]
## The [b]throw[/b] action is used for throwing.
## [br][br]
## The [b]aim_up, aim_down, aim_left and aim_right[/b] actions are used for aiming.
## When playing with keyboard + mouse, the mouse movement aims instead, and the
## aim keys are ignored. They are also the movement keys. See
## [member Settings.keyboard_only]. Aiming with a joypad works in both cases.
## [br][br]
## On touchscreens, swiping aims in the swipe direction, and lifting the finger
## throws. A swipe shorter than [constant SWIPE_MIN_DISTANCE], like a tap, doesn't
## aim or throw.
## [br][br]
## If [member player_controlled] is false, the input is ignored. Call
## [method aim_at] and [method throw_once] instead.
## [br][br]
## Aiming is effectively rotating the [member ray_cast_2d].
## [br][br]
## Visually it displays the [member sprite_2d] texture pointing in the
## ray's direction.
## The arrow is semitransparent when the ray doesn't hit anything.
## [br][br]
## The outcome of a throw is emitted as a signal: [signal hooked] if an area was
## hooked, [signal hit_wall] if it hit a wall, or [signal hit_air] if it hit
## nothing. [signal released] is emitted when the control releases an area
## previously hooked.

## Emitted when a throw hooks [param area]. [param is_loop] is true if the area
## is a connection that already has a string going out from it.
signal hooked(area: HookableArea, is_loop: bool)

## Emitted when a throw hits a wall at [param wall_point].
signal hit_wall(wall_point: Vector2)

## Emitted when a throw hits nothing. [param air_point] is where the string
## ends.
signal hit_air(air_point: Vector2)

## Emitted when the control releases [param area], which it had hooked.
signal released(area: HookableArea)

## The control state.
enum State {
	## The control does not respond to user input and doesn't update.
	DISABLED,
	## The control responds to user input and updates.
	AIMING,
	## The control is temporarily paused from aiming. For example, while throwing.
	AIMING_PAUSED,
}

## How far, in viewport pixels, a finger has to move from where it touched the
## screen to count as a swipe.
const SWIPE_MIN_DISTANCE: float = 40.0

## Ignore the mouse for this long after the last touch, in milliseconds. See
## [method _is_mouse_motion_from_touch].
const IGNORE_MOUSE_AFTER_TOUCH_TIME: int = 500

## How far a throw from this control can reach.
## This is the length of the [member ray_cast_2d].
@export_range(0.0, 500.0, 1.0, "or_greater") var string_length: float = 200.0:
	set(new_value):
		string_length = new_value
		ray_cast_2d.target_position = Vector2(string_length, 0)

## The current state. Starts disabled.
@export var state: State = State.DISABLED:
	set = _set_state

## The initial angle to throw the hook.
## This will be used only until user input is pressed.
@export_range(0, 360, 1, "radians_as_degrees") var initial_hook_angle: float

## The area to which this control is attached, if any.
@export var hook_area: HookableArea

## Exclude these areas from connecting.
## This is used for excluding the immediate previous area, preventing a string
## that goes from A to B, and then immediately from B to A.
@export var exclude_areas: Array[HookableArea]

## The are currently hooked by this control.
var hooked_to: HookableArea

## If false, this control ignores the input, and it's controlled by calling
## [method aim_at] and [method throw_once]. [PlayerHook] sets it on its own
## control, and on the control of each connection that its string goes through.
var player_controlled: bool = true:
	set = _set_player_controlled

## True if the throw action is currently pressed.
var pressing_throw_action: bool = false

## True if during a long press of the throw action, a throw went to the air or wall.
var throw_failed_while_pressing: bool = false

# This boolean is needed because we can't distinguish between a _hook_angle that is
# initially 0.0 from a _hook_angle set to 0.0 by user input.
var _hook_angle_set: bool = false

var _hook_angle: float

var _pointing_at_area: HookableArea

## The index of the finger touching the screen to aim and throw, or -1.
var _touch_index: int = -1

## Where the finger at [member _touch_index] touched the screen, in viewport
## coordinates.
var _touch_start_position: Vector2

## When the last touch event was received, in milliseconds, or -1.
var _last_touch_time: int = -1

## True if the finger was lifted, so the next frame should throw.
var _touch_throw_requested: bool = false

## True while this control holds the [MouseManager], so that the crosshair cursor
## shows when aiming with the mouse.
var _holding_mouse: bool = false

## The visual representation of the [member ray_cast_2d] direction.
## It also indicates if the ray is hitting a [HookableArea] by displaying
## the sprite solid, or semitransparent if not.
@onready var sprite_2d: Sprite2D = %Sprite2D

## The ray cast to handle collisions with hookable areas.
@onready var ray_cast_2d: RayCast2D = %RayCast2D

## Timer to let a directional pad continue aiming in
## diagonal directions when releasing the input actions.
@onready var d_pad_timer: Timer = %DPadTimer


func _unhandled_input(_event: InputEvent) -> void:
	if _event is InputEventScreenTouch or _event is InputEventScreenDrag:
		_handle_touch(_event)
		return

	if _event is InputEventMouseMotion:
		if _is_mouse_motion_from_touch(_event):
			return
		if not Settings.keyboard_only:
			aim_at(get_global_mouse_position())
		return

	# When aiming with keyboard, do not change the hook angle immediately if one of these actions
	# was released. This makes it possible to aim in diagonal directions.
	# Otherwise, if for example left and down are pressed to aim in diagonal and both are released,
	# there is always one that is released first so the aim direction ends up being either left or
	# down, not left AND down.
	if (
		_aims_with_actions() and _event is InputEventKey
		and (
			_event.is_action_released(&"aim_left") or _event.is_action_released(&"aim_right")
			or _event.is_action_released(&"aim_up") or _event.is_action_released(&"aim_down")
		)
	):
		d_pad_timer.start()
		return

	if _aims_with_actions():
		_update_hook_angle()

	if Input.is_action_just_pressed(&"throw"):
		pressing_throw_action = true
		return

	if Input.is_action_just_released(&"throw"):
		pressing_throw_action = false
		throw_failed_while_pressing = false
		return


## Swiping aims in the direction of the swipe, from where the finger touched
## the screen to where it is now. Lifting the finger throws, unless it ends up
## closer than [constant SWIPE_MIN_DISTANCE] to where it touched the screen.
## That way a tap doesn't throw, and moving the finger back cancels the throw.
## Only one finger is followed at a time.
## [br][br]
## Does nothing if [member Settings.touch_controls] is off.
func _handle_touch(event: InputEvent) -> void:
	_last_touch_time = Time.get_ticks_msec()
	if not Settings.touch_controls:
		return
	if event is InputEventScreenDrag:
		if event.index == _touch_index:
			_aim_with_swipe(event.position)
	elif event.pressed:
		# A press from the finger being followed means its release was missed,
		# for example because a dialogue handled it. Follow it again.
		if _touch_index != -1 and event.index != _touch_index:
			return
		_touch_index = event.index
		_touch_start_position = event.position
	elif event.index == _touch_index:
		_touch_index = -1
		if _aim_with_swipe(event.position):
			_touch_throw_requested = true


## True if the mouse motion comes from a finger, so it must not aim. Otherwise a
## tap would aim like the mouse does.
## [br][br]
## Godot marks the mouse motion that it emulates from touch. But some platforms
## also send their own, which looks like a real mouse. For example, web browsers
## do when the finger moves slightly during a tap. So also ignore the mouse while
## a finger is touching the screen, and for a moment after that.
func _is_mouse_motion_from_touch(event: InputEventMouseMotion) -> bool:
	if event.device == InputEvent.DEVICE_ID_EMULATION or _touch_index != -1:
		return true
	return (
		_last_touch_time != -1
		and Time.get_ticks_msec() - _last_touch_time < IGNORE_MOUSE_AFTER_TOUCH_TIME
	)


## Aim in the direction of the swipe that ends at [param swipe_end], in viewport
## coordinates. Returns false without aiming if the swipe is too short.
func _aim_with_swipe(swipe_end: Vector2) -> bool:
	var swipe := swipe_end - _touch_start_position
	if swipe.length() < SWIPE_MIN_DISTANCE:
		return false
	# Convert the direction from viewport to world space, in case the canvas is
	# rotated or scaled unevenly.
	var direction := get_canvas_transform().affine_inverse().basis_xform(swipe)
	_hook_angle = direction.angle()
	_hook_angle_set = true
	return true


## True if the aim actions should aim: when playing with a joypad, or with the
## keyboard only. With keyboard + mouse the mouse aims, and the aim keys, which
## are also the movement keys, must not. With touch, swiping aims.
func _aims_with_actions() -> bool:
	return (
		Settings.keyboard_only
		or InputHelper.device not in [InputHelper.DEVICE_KEYBOARD, InputHelper.DEVICE_TOUCH]
	)


## Aim towards [param target], in global coordinates.
func aim_at(target: Vector2) -> void:
	var axis := target - global_position
	if not axis.is_zero_approx():
		_hook_angle = axis.angle()
		_hook_angle_set = true


func _update_hook_angle() -> void:
	var axis: Vector2
	axis = Input.get_vector(&"aim_left", &"aim_right", &"aim_up", &"aim_down")
	if not axis.is_zero_approx():
		if pressing_throw_action:
			_hook_angle = rotate_toward(_hook_angle, axis.angle(), 0.05)
			_hook_angle_set = true
		else:
			_hook_angle = axis.angle()
			_hook_angle_set = true


func _get_hook_angle() -> float:
	return _hook_angle if _hook_angle_set else initial_hook_angle


func _throw() -> void:
	if ray_cast_2d.is_colliding():
		if _pointing_at_area:
			hooked_to = ray_cast_2d.get_collider() as HookableArea
			var is_loop := false
			if hooked_to.hook_control:
				is_loop = is_instance_valid(hooked_to.hook_control.hooked_to)
				if not is_loop:
					hooked_to.hook_control.state = State.AIMING
					hooked_to.hook_control.initial_hook_angle = _get_hook_angle()
					if hook_area:
						hooked_to.hook_control.exclude_areas.append(hook_area)
				state = State.DISABLED
			else:
				state = State.AIMING_PAUSED
			hooked.emit(hooked_to, is_loop)
		else:
			release()
			var wall_point := ray_cast_2d.get_collision_point()
			hit_wall.emit(wall_point)
			throw_failed_while_pressing = true
			state = State.AIMING_PAUSED
	else:
		release()
		var air_point := global_position + Vector2(string_length, 0).rotated(_get_hook_angle())
		hit_air.emit(air_point)
		throw_failed_while_pressing = true
		state = State.AIMING_PAUSED


## Throw once in the direction aimed, as if the throw action was pressed and
## released. Returns false without throwing if this control isn't aiming, or
## already hooked an area.
func throw_once() -> bool:
	if state != State.AIMING or hooked_to:
		return false
	# The aim may have changed this frame, so update the ray now.
	global_rotation = _get_hook_angle()
	ray_cast_2d.force_raycast_update()
	_update_pointing_at_area()
	_throw()
	throw_failed_while_pressing = false
	return true


## If an area is hooked, disconnect it.
func release() -> void:
	if hooked_to:
		if hooked_to.hook_control:
			hooked_to.hook_control.exclude_areas.erase(hook_area)
		released.emit(hooked_to)
		hooked_to = null


## If an area was being pointed at, clear it.
func clear_pointing_at_area() -> void:
	if _pointing_at_area:
		_pointing_at_area.remove_observer(self)
		_pointing_at_area = null


func _update_pointing_at_area() -> void:
	if not ray_cast_2d.is_colliding():
		clear_pointing_at_area()
		return
	var area := ray_cast_2d.get_collider() as HookableArea
	if not area:
		clear_pointing_at_area()
		return
	if area != _pointing_at_area:
		if area not in exclude_areas:
			clear_pointing_at_area()
			area.add_observer(self)
			_pointing_at_area = area


func _set_state(new_state: State) -> void:
	state = new_state
	if not is_node_ready():
		return
	match state:
		State.DISABLED:
			rotation = 0
			# A disabled control doesn't get the releases.
			_forget_held_input()
			clear_pointing_at_area()
		State.AIMING_PAUSED:
			clear_pointing_at_area()
	if sprite_2d:
		sprite_2d.visible = state != State.DISABLED
	if ray_cast_2d:
		ray_cast_2d.enabled = state != State.DISABLED
	_update_input_processing()
	_update_mouse_hold()


func _set_player_controlled(new_value: bool) -> void:
	player_controlled = new_value
	if not player_controlled:
		_forget_held_input()
	if not is_node_ready():
		return
	_update_input_processing()
	_update_mouse_hold()


## Forget the throw action and the finger being held. Call it when the control
## stops getting input, since it won't get their releases.
func _forget_held_input() -> void:
	pressing_throw_action = false
	throw_failed_while_pressing = false
	_touch_index = -1
	_touch_throw_requested = false


func _notification(what: int) -> void:
	# When the game pauses, or the control is disabled through its process mode,
	# the releases go elsewhere.
	if what == NOTIFICATION_PAUSED:
		_forget_held_input()


func _update_input_processing() -> void:
	set_process_unhandled_input(state != State.DISABLED and player_controlled)


func _ready() -> void:
	Settings.keyboard_only_changed.connect(_update_mouse_hold)
	# A finger being followed would keep the mouse from aiming.
	Settings.touch_controls_changed.connect(_forget_held_input)
	# The player's control stays aiming while the player lacks the grappling
	# ability, but its parent PlayerHook is hidden then.
	visibility_changed.connect(_update_mouse_hold)
	_set_state(state)


func _enter_tree() -> void:
	if is_node_ready():
		_update_mouse_hold()


func _exit_tree() -> void:
	# is_inside_tree() is still true here, so release explicitly.
	if _holding_mouse:
		_holding_mouse = false
		MouseManager.release()


## Hold the [MouseManager] while aiming with the mouse, which is when this
## control is visible, not disabled and [member player_controlled], and
## [member Settings.keyboard_only] is off. This way the crosshair cursor shows
## when moving the mouse to aim.
func _update_mouse_hold() -> void:
	# Keep holding during State.AIMING_PAUSED too, not only State.AIMING. After a
	# throw, the player may want to move the mouse to the next target while the
	# string is out. Releasing would hide the crosshair right away and keep it
	# hidden until aiming resumes, so the player couldn't see where the mouse is.
	var should_hold := (
		is_visible_in_tree() and state != State.DISABLED
		and player_controlled and not Settings.keyboard_only
	)
	if should_hold == _holding_mouse:
		return
	_holding_mouse = should_hold
	if should_hold:
		MouseManager.hold()
	else:
		MouseManager.release()


func _process(_delta: float) -> void:
	if state == State.DISABLED:
		return
	# Another node may have handled the release of the throw action, like a
	# dialogue that started while it was held.
	if pressing_throw_action and not Input.is_action_pressed(&"throw"):
		pressing_throw_action = false
		throw_failed_while_pressing = false
	# The angle is global, so set the global rotation. Otherwise it would point
	# the other way in a mirrored parent, like a character with a negative scale.
	global_rotation = _get_hook_angle()
	var touch_throw := _touch_throw_requested
	_touch_throw_requested = false
	if touch_throw:
		# The finger may have been lifted somewhere else than the last drag, or
		# the swipe may have been too fast for any drag, so update the ray now
		# instead of waiting for the next physics frame.
		ray_cast_2d.force_raycast_update()
	if state == State.AIMING:
		_update_pointing_at_area()
	sprite_2d.modulate = Color.WHITE if _pointing_at_area else Color(Color.WHITE, 0.5)
	if hooked_to:
		# Currently the control can be hooked to a single area.
		return
	if state == State.AIMING_PAUSED:
		return
	if touch_throw:
		_throw()
		# Unlike holding the throw action, a touch throws only once.
		throw_failed_while_pressing = false
	elif pressing_throw_action and not throw_failed_while_pressing:
		_throw()


func _on_d_pad_timer_timeout() -> void:
	if player_controlled and _aims_with_actions():
		_update_hook_angle()
