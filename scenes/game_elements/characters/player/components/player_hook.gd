# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
class_name PlayerHook
extends Node2D
## @experimental
##
## Grappling hook tool.
##
## The player can use it to hook things in the world: collect items,
## reach otherwise unreachable places, solve puzzles.
## [br][br]
## This is a piece of the grappling hook mechanic.
## [br][br]
## It listens to the signals of its [member hook_control], and of the control of
## each connection that the string goes through, so [method hooked],
## [method hit_wall] and [method hit_air] are called.
## [br][br]
## It can also be used non-interactively, like [PlayerRepel]: set
## [member player_controlled] to false, then call [method aim_at] and
## [method throw_once].

## Emitted when the string is thrown from the primary control.
signal string_thrown

## Emitted when character using the grappling hook starts or stops aiming.
## [br][br]
## This could be used to reduce the character movement while aiming with the same input controls
## (the case of keyboard).
signal aiming_changed(is_aiming: bool)

## The character using the grapping hook tool.
## [br][br]
## [b]Note:[/b] If the parent node is a CharacterBody2D and character isn't set,
## the parent node will be automatically assigned to this variable.
@export var character: CharacterBody2D:
	set = _set_character

## If false, the grappling hook ignores the input, and it's controlled by calling
## [method aim_at] and [method throw_once].
@export var player_controlled: bool = true:
	set = _set_player_controlled

## How far can the initial throw reach.
@export_range(0.0, 500.0, 1.0, "or_greater") var string_throw_length: float = 200.0:
	set(new_val):
		string_throw_length = new_val
		if is_node_ready():
			hook_control.string_length = string_throw_length

## The velocity of both the character and the thing being pulled, while pulling.
@export_range(0.0, 5000.0, 1.0, "or_greater", "or_less") var pull_velocity: float = 1000.0

## The speed below which the character or the thing being pulled are considered stuck.
@export_range(0, 100000, 10, "or_greater", "suffix:m/s") var stuck_speed: float = 100.0

## Maximum length of the first section of the string.
## [br][br]
## If the string is connected and the player walks in the opposite direction,
## going further this distance cancels all the connections, removing the string.
## Must be bigger than [member string_throw_length].
@export_range(0.0, 500.0, 1.0, "or_greater") var string_max_length: float = 250.0

## The string minimum length while pulling.
## [br][br]
## When this length is reached, The pull will be cancelled and the string will be removed.
@export_range(0.0, 500.0, 1.0, "or_greater") var string_stop_pulling_length: float = 10.0

## The string minimum length when thrown to the air and returning.
## [br][br]
## While returning, the string will be removed when this length is reached.
@export_range(0.0, 500.0, 1.0, "or_greater") var string_air_min_length: float = 10.0

## How much faster than the character the string comes back, at least, when thrown
## to the air or to a wall.
## [br][br]
## The string comes back quickly at first, and slows down as it gets shorter. This
## keeps it from slowing down below the speed of the character, so it reaches
## [member string_air_min_length] even while the character walks or runs away.
@export_range(0, 1000, 10, "or_greater", "suffix:px/s") var string_return_min_speed: float = 300.0

## Repeatable texture to dress the line. It should wrap horizontally.
@export var hook_string_texture: Texture2D = preload("uid://q3c2qavtccvu")

## Scene containing a particle effect to display along the line,
## when the string is removed.
@export var hook_string_fx: PackedScene = preload("uid://boh6na4fuj0mv")

## All the areas that have been hooked and through which anchor points
## the [member hook_string] passes.
## [br][br]
## If this array has more than one area, then all except the last one must
## be connections.
## [br][br]
## If the last area is not a connection, the player pulls it.
## While pulling, the area controlled entity and the player get closer and closer,
## passing through all the connections in between, until the hook string
## is consumed.
var areas_hooked: Array[HookableArea]

## True if a pull is happening.
var pulling: bool = false

## The hook string.
## [br][br]
## This line starts at the player and goes through all [member areas_hooked].
## The last point can also be in the air.
var hook_string: Line2D

## The primary control.
## [br][br]
## It is set to aiming when there is no [member hook_string].
@onready var hook_control: HookControl = $HookControl

## Marker which position is set to the ending of the hook.
## [br][br]
## This can be used to pan or zoom the camera to frame the ending of the grappling hook.
@onready var hook_ending: Marker2D = $HookEnding

## A [Camera2D] at the tip of the string, switched to while the string is hooked to a
## connection. Its drag margins keep the camera still until the tip gets close to the
## edges of the screen.
@onready var hook_camera: Camera2D = %HookCamera

## Plays a sound effect when the string is thrown.
@onready var throw_audio_player: AudioStreamPlayer2D = %ThrowAudioPlayer

## Plays a sound effect while the string hits the air.
@onready var hit_air_audio_player: AudioStreamPlayer2D = %HitAirAudioPlayer

## Plays a sound effect when the string hits a hookable area.
@onready var hooked_audio_player: AudioStreamPlayer2D = %HookedAudioPlayer

## Plays a sound effect when the string hits a wall.
@onready var hit_wall_audio_player: AudioStreamPlayer2D = %HitWallAudioPlayer


func _enter_tree() -> void:
	if not character and get_parent() is CharacterBody2D:
		character = get_parent()


func _set_character(new_character: CharacterBody2D) -> void:
	character = new_character
	if character is Player:
		(character as Player).mode_changed.connect(_on_player_mode_changed)
	update_configuration_warnings()


func _set_player_controlled(new_value: bool) -> void:
	player_controlled = new_value
	if not is_node_ready():
		return
	hook_control.player_controlled = player_controlled
	for area: HookableArea in areas_hooked:
		if is_instance_valid(area) and area.hook_control:
			if area.hook_control.hooked.is_connected(hooked):
				area.hook_control.player_controlled = player_controlled


func _on_player_mode_changed(mode: Player.Mode) -> void:
	if mode == Player.Mode.DEFEATED:
		if hook_string:
			shatter_string()


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray
	if not character:
		warnings.append("Character must be set.")
	return warnings


func _ready() -> void:
	hook_control.string_length = string_throw_length
	_listen_to(hook_control)


## Handle the throws from [param control]: the control of this node, or the
## control of a connection that the string goes through.
func _listen_to(control: HookControl) -> void:
	if control.hooked.is_connected(hooked):
		return
	control.player_controlled = player_controlled
	control.hooked.connect(hooked)
	control.hit_wall.connect(hit_wall)
	control.hit_air.connect(hit_air)


## Stop handling the throws from the control of a connection, once the string
## is removed.
func _stop_listening_to(control: HookControl) -> void:
	if control == hook_control or not control.hooked.is_connected(hooked):
		return
	control.hooked.disconnect(hooked)
	control.hit_wall.disconnect(hit_wall)
	control.hit_air.disconnect(hit_air)
	# The connection may be used later by another grappling hook, which sets it
	# again. Leave it as a control is by default.
	control.player_controlled = true


## The control that aims the next throw: the control of the last connection that
## the string goes through, if it's aiming, or [member hook_control].
func get_aiming_control() -> HookControl:
	for i in range(areas_hooked.size() - 1, -1, -1):
		var area := areas_hooked[i]
		if is_instance_valid(area) and area.hook_control:
			if area.hook_control.state == HookControl.State.AIMING:
				return area.hook_control
	return hook_control


## Aim the next throw towards [param target], in global coordinates. See
## [method get_aiming_control].
func aim_at(target: Vector2) -> void:
	get_aiming_control().aim_at(target)


## Throw once in the direction aimed, from the control returned by
## [method get_aiming_control]. Returns false without throwing if it isn't
## aiming, for example because a string thrown from it is still out.
func throw_once() -> bool:
	return get_aiming_control().throw_once()


func _new_hook_string() -> Line2D:
	var new_hook_string := Line2D.new()
	new_hook_string.width = 16
	new_hook_string.texture = hook_string_texture
	new_hook_string.texture_mode = Line2D.LINE_TEXTURE_TILE
	new_hook_string.joint_mode = Line2D.LINE_JOINT_ROUND
	new_hook_string.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	new_hook_string.add_point(global_position)
	character.add_sibling(new_hook_string)
	new_hook_string.owner = character.owner
	string_thrown.emit()
	return new_hook_string


## Called when the area was hooked. See [signal HookControl.hooked].
func hooked(_new_hooked_to: HookableArea, is_loop: bool) -> void:
	var p: Vector2 = _new_hooked_to.get_anchor_position()
	if not hook_string:
		hook_string = _new_hook_string()
	hook_string.add_point(p, 0)
	hook_ending.global_position = p
	throw_audio_player.play()
	hooked_audio_player.play()
	areas_hooked.append(_new_hooked_to)
	if not _new_hooked_to.hook_control:
		# The area hooked doesn't have a control to aim from it, so start pulling.
		# The camera keeps following the character, who is pulled towards the area:
		pull_string()
		return
	_switch_to_hook_camera()
	if is_loop:
		# Play a blink animation and then remove the string:
		var tween: Tween = create_tween()
		tween.tween_property(hook_string, "modulate:a", 0.0, 0.1).set_trans(
			Tween.TransitionType.TRANS_LINEAR
		)
		tween.tween_property(hook_string, "modulate:a", 1.0, 0.1).set_trans(
			Tween.TransitionType.TRANS_LINEAR
		)
		tween.set_loops(8)
		tween.play()
		await tween.finished
		remove_string()
	else:
		# Start aiming from the connection, so handle its throws too:
		_listen_to(_new_hooked_to.hook_control)
		aiming_changed.emit(true)


## Switch to [member hook_camera], with the limits and zoom of the camera on the screen,
## so the view doesn't go out of the level or zoom in or out.
func _switch_to_hook_camera() -> void:
	var active_camera := CameraSwitcher.get_active_camera()
	if active_camera and active_camera != hook_camera:
		hook_camera.limit_enabled = active_camera.limit_enabled
		for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			hook_camera.set_limit(side, active_camera.get_limit(side))
		hook_camera.zoom = active_camera.zoom
	CameraSwitcher.switch_to(hook_camera)


## Called when a throw has hit a wall. See [signal HookControl.hit_wall].
func hit_wall(wall_point: Vector2) -> void:
	if not hook_string:
		hook_string = _new_hook_string()
	hook_string.add_point(wall_point, 0)
	areas_hooked.append(null)
	throw_audio_player.play()
	hit_wall_audio_player.play()


## Called when a throw has hit the air. See [signal HookControl.hit_air].
func hit_air(air_point: Vector2) -> void:
	if not hook_string:
		hook_string = _new_hook_string()
	hook_string.add_point(air_point, 0)
	areas_hooked.append(null)
	throw_audio_player.play()
	hit_air_audio_player.play()


## Remove the [member hook_string].
func remove_string() -> void:
	if hook_string:
		hook_string.queue_free()

	for area: HookableArea in areas_hooked:
		# The area may be freed. For example, when the player
		# collects a button.
		if not is_instance_valid(area):
			continue
		if area.hook_control:
			area.hook_control.release()
			area.hook_control.state = HookControl.State.DISABLED
			_stop_listening_to(area.hook_control)
	areas_hooked.clear()

	aiming_changed.emit(false)

	# Wait for the string to be freed before reenabling aiming:
	if is_instance_valid(hook_string):
		await hook_string.tree_exited

	# Reenable aiming so a new string can be thrown:
	hook_control.release()
	hook_control.state = HookControl.State.AIMING

	CameraSwitcher.switch_back(hook_camera)
	hook_ending.global_position = global_position


## Return points distributed evenly along the string
func tessellate_string(tolerance_length: int = 20) -> PackedVector2Array:
	var curve: Curve2D = Curve2D.new()
	for p in hook_string.points:
		curve.add_point(p)
	return curve.tessellate_even_length(5, tolerance_length)


## Remove the string adding a shatter FX to it.
func shatter_string() -> void:
	var points: PackedVector2Array = tessellate_string(30)
	# It is a bit odd to emit particles in several points.
	# Ideally the particle system should provide a line shape emission.
	# The closest is to use "Points" as emission shape, and provide a texture.
	# But that seems more complex than tessellating the line.
	for p in points:
		var fx: GPUParticles2D = hook_string_fx.instantiate()
		add_sibling(fx)
		fx.global_position = p
		fx.emitting = true
		fx.finished.connect(fx.queue_free)
	remove_string()


## Start pulling.
## [br][br]
## While pulling, the player is allowed to go through non-walkable floor.
func pull_string() -> void:
	pulling = true

	# While pulling, this class takes control over the player movement.
	if character.has_method("take_control"):
		character.take_control(self)
	character.set_collision_mask_value(Enums.CollisionLayers.NON_WALKABLE_FLOOR, false)
	CameraSwitcher.switch_back(hook_camera)

	# If the entity has a got_pulled handler, call it and connect to the pull_released signal
	# of the HookableArea. The entity is responsible to call it.
	var ending_area := get_ending_area()
	if ending_area.controlled_entity.has_method("got_pulled"):
		ending_area.pull_released.connect(_on_pull_released, CONNECT_ONE_SHOT)
		var direction := hook_string.points[0].direction_to(hook_string.points[1])
		ending_area.controlled_entity.got_pulled(direction)


func _on_pull_released(cancelled: bool) -> void:
	if cancelled and hook_string:
		shatter_string()
	stop_pulling()


## Stop pulling and remove the [member hook_string].
## [br][br]
## After pulling, the player is back to normal and not able to go through
## non-walkable floor.
func stop_pulling() -> void:
	character.set_collision_mask_value(Enums.CollisionLayers.NON_WALKABLE_FLOOR, true)
	pulling = false
	# After pulling, return control to the user.
	if character.has_method("return_control"):
		character.return_control(self)
	remove_string()


## Helper function to return the last area hooked, or
## null if nothing was hooked.
func get_ending_area() -> HookableArea:
	if areas_hooked.is_empty():
		return null
	return areas_hooked[-1]


func _physics_process(delta: float) -> void:
	if not is_instance_valid(hook_string):
		return
	if pulling:
		# When pulling, update the player position and / or the target position.
		_process_pulling(delta)
	# Update the points in the grappling hook string.
	_process_hook_string(delta)


func _process_hook_string(delta: float) -> void:
	# Only one point in the Line2D, so not a line.
	# This shouldn't ever happen.
	if hook_string.get_point_count() < 2:
		push_error("Only one point in hook_string.")
		return

	# Update the string points to match the position of the things hooked.
	# TODO: Only updates the endings. Connections are assumed static for now.

	# Move last point to the player position.
	hook_string.set_point_position(hook_string.get_point_count() - 1, character.position + position)

	var ending_area := get_ending_area()
	if ending_area:
		# Move first point to the hooked position.
		hook_string.set_point_position(0, ending_area.get_anchor_position())

	else:
		# Not hooked, so a throw that hit air or wall.
		# Progressively shorten the line: quickly at first, and never slower than
		# the character moves plus string_return_min_speed.
		var tip := hook_string.points[0]
		var return_speed := maxf(
			10.0 * tip.distance_to(hook_string.points[1]),
			character.velocity.length() + string_return_min_speed,
		)
		hook_string.set_point_position(
			0,
			tip.move_toward(hook_string.points[1], return_speed * delta),
		)
		# Remove the string when the line is short enough.
		if (
			(hook_string.points[1] - hook_string.points[0]).length_squared()
			< string_air_min_length * string_air_min_length
		):
			remove_string()

	if not pulling:
		# Remove the string (shatter it) when the line exceeds the max length.
		var v: Vector2 = hook_string.points[-1] - hook_string.points[-2]
		if v.length_squared() > string_max_length * string_max_length:
			shatter_string()


func _process_pulling(_delta: float) -> void:
	# Return if the thing that was being pulled was removed:
	var ending_area := get_ending_area()
	if not is_instance_valid(ending_area):
		stop_pulling()
		return

	var target := ending_area.controlled_entity
	var weight := ending_area.weight

	# Vector from player to first point:
	var player_distance: Vector2 = hook_string.points[-2] - hook_string.points[-1]

	# Vector from target to previous point:
	var target_distance: Vector2 = hook_string.points[1] - hook_string.points[0]

	# The player moves if the target weight isn't zero:
	if weight != 0:
		if (
			player_distance.length_squared()
			< string_stop_pulling_length * string_stop_pulling_length
		):
			if hook_string.get_point_count() > 2:
				# TODO upstream: Line2D.remove_point() doesn't accept negative index:
				hook_string.remove_point(hook_string.get_point_count() - 1)
				return
			stop_pulling()
			return

	# The target moves if its weight isn't one:
	if weight != 1:
		if (
			target_distance.length_squared()
			< string_stop_pulling_length * string_stop_pulling_length
		):
			if hook_string.get_point_count() > 2:
				hook_string.remove_point(0)
				return
			stop_pulling()
			return

	character.velocity = player_distance.normalized() * pull_velocity * weight
	if weight != 0:
		var player_collided := character.move_and_slide()

		if player_collided:
			if character.get_real_velocity().length_squared() <= stuck_speed * stuck_speed:
				stop_pulling()

	if target is CharacterBody2D:
		target.velocity = target_distance.normalized() * pull_velocity * (1 - weight)
		var target_collided := (target as CharacterBody2D).move_and_slide()
		if target_collided:
			if target.get_real_velocity().length_squared() <= stuck_speed * stuck_speed:
				stop_pulling()
