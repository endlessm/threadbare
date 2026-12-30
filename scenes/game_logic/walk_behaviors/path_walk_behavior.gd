# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
@tool
class_name PathWalkBehavior
extends BaseCharacterBehavior
## @experimental
##
## Make the character walk along a path.
##
## If the path is closed the character walks in circles. If not, they walk back and forth turning
## around in endings. The path can cross or overlap itself.
## [br][br]
## If the character gets stuck while walking the path, they turn around, unless
## [member turn_around] has been disabled.

## Emitted when [member character] reaches the ending of the path.
## If [member turn_around] is disabled, the character stands still there.
signal ending_reached

## Emitted when [member is_stuck] changes.
signal stuck_changed(is_stuck: bool)

## Emitted when turning around.
signal direction_changed

## Emitted when a "pointy" part of the path is reached.
## This could be used to wait standing for a bit in these points.
## If the path is not closed, both endings are considered pointy so this signal will also
## emit in them.
signal pointy_path_reached

# If the character is farther than this from where its last step left it, something moved it.
const _MOVED_AWAY_DISTANCE := 10.0

## Parameters controlling the speed at which this character walks. If unset, the default values of
## [CharacterSpeeds] are used.
@export var speeds: CharacterSpeeds

## The walking path.
@export var walking_path: Path2D:
	set = _set_walking_path

## If set, the character will turn around when reaching the path ending or when stuck.
@export var turn_around: bool = true

## Make the "is path continuous" calculation more or less sensitive.
@export_range(0, 1, 0.01, "or_greater", "suffix:m") var path_continuous_tolerance: float = 0.01

## Make the "is path pointy" calculation more or less sensitive.
@export_range(0, 100, 1, "or_greater", "suffix:m") var path_pointy_tolerance: float = 20

## Position of the first point relative to the path position.
var initial_position: Vector2

## This is 1 when walking in the path direction, and -1 when walking in the opposite direction.
var direction: int = 1:
	set = _set_direction

## True if the [member walking_path] is closed, in which case the character will walk in
## circles.
var is_path_closed: bool

## True if the character collides and can't walk faster than [member CharacterSpeeds.stuck_speed].
var is_stuck: bool:
	set = _set_is_stuck

# The points of the path, close enough to walk in straight lines between them. If the path is
# closed, the last point is not repeated.
var _points: PackedVector2Array

# Indexes of the pointy points in _points.
var _pointy_indexes: Array[int]

# Index of the first point of the segment where the character is. The segment ends in the next
# point.
var _segment: int = 0

# Whether the character is walking back to the path, because something moved it away.
var _is_returning: bool = false

# Where the last step left the character.
var _last_position: Vector2

# Whether the character is standing still at the ending of the path.
var _is_at_ending: bool = false


func _set_walking_path(new_walking_path: Path2D) -> void:
	walking_path = new_walking_path
	update_configuration_warnings()
	if not is_node_ready() or Engine.is_editor_hint():
		return
	if walking_path:
		# Set initial position and put character in path:
		var initial_position_local := walking_path.curve.get_point_position(0)
		initial_position = walking_path.to_global(initial_position_local)
		character.global_position = initial_position
		_last_position = initial_position
		_is_returning = false
		is_stuck = false
		is_path_closed = _is_path_closed()
		_setup_points()
		_segment = 0
		_is_at_ending = false
		set_physics_process(_points.size() > 1)
	else:
		set_physics_process(false)


func _set_direction(new_direction: int) -> void:
	direction = signi(new_direction)
	if not is_node_ready():
		return
	direction_changed.emit()


func _set_is_stuck(new_is_stuck: bool) -> void:
	if is_stuck == new_is_stuck:
		return
	is_stuck = new_is_stuck
	stuck_changed.emit(is_stuck)


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := super._get_configuration_warnings()
	if not walking_path:
		warnings.append("Walking Path property must be set.")
	return warnings


func _ready() -> void:
	super._ready()
	if Engine.is_editor_hint():
		return

	if not speeds:
		speeds = CharacterSpeeds.new()

	_set_walking_path(walking_path)


func _physics_process(delta: float) -> void:
	var step := speeds.walk_speed * delta
	var is_pointy := false
	var is_ending := false
	var target_position: Vector2

	if character.global_position.distance_to(_last_position) > _MOVED_AWAY_DISTANCE:
		_is_returning = true
		_segment = _find_closest_segment()

	if _is_returning:
		# Walk back to the closest part of the path.
		target_position = _get_closest_position(_segment)
		_is_returning = character.global_position.distance_to(target_position) > step
	else:
		# Find where a step along the path leads, going past the points that are closer than that.
		var step_position := character.global_position
		var remaining := step
		for _index in _points.size():
			var point_index := _get_next_point_index()
			target_position = walking_path.to_global(_points[point_index])
			var distance := step_position.distance_to(target_position)
			if distance > remaining:
				target_position = step_position.move_toward(target_position, remaining)
				break
			if point_index in _pointy_indexes:
				if is_pointy:
					# Leave it for the next step, to tell about each one.
					break
				is_pointy = true
			is_ending = _is_ending(point_index)
			if is_ending:
				break
			remaining -= distance
			step_position = target_position
			_segment = posmod(_segment + direction, _points.size())

	if is_ending and _is_at_ending:
		character.velocity = Vector2.ZERO
		character.move_and_slide()
		return
	_is_at_ending = false

	character.velocity = character.global_position.direction_to(target_position) * speeds.walk_speed
	if is_ending and not turn_around:
		# Stop exactly at the ending.
		character.velocity = (target_position - character.global_position) / delta
	var collided := character.move_and_slide()
	_last_position = character.global_position

	is_stuck = collided and character.is_on_wall() and speeds.is_stuck(character)
	if is_stuck:
		_is_returning = false
	if is_stuck and turn_around:
		direction *= -1
		return

	if is_pointy:
		pointy_path_reached.emit()
	if is_ending:
		_is_at_ending = not turn_around
		ending_reached.emit()
		if turn_around:
			direction *= -1


## Return the index of the point where the character is going.
func _get_next_point_index() -> int:
	return (_segment + 1) % _points.size() if direction == 1 else _segment


## Return true if the path ends in the point, considering the current direction.
func _is_ending(point_index: int) -> bool:
	return not is_path_closed and point_index == (_points.size() - 1 if direction == 1 else 0)


## Return the position in a segment of the path that is closest to the character.
func _get_closest_position(segment: int) -> Vector2:
	return Geometry2D.get_closest_point_to_segment(
		character.global_position,
		walking_path.to_global(_points[segment]),
		walking_path.to_global(_points[(segment + 1) % _points.size()]),
	)


## Return the segment of the path that is closest to the character.
func _find_closest_segment() -> int:
	var closest_segment := 0
	var closest_distance := INF
	for segment in _points.size() if is_path_closed else _points.size() - 1:
		var distance := character.global_position.distance_to(_get_closest_position(segment))
		if distance < closest_distance:
			closest_distance = distance
			closest_segment = segment
	return closest_segment


## Return the distance in pixels along the curve
## from the beginning of the path
## to the point that is closest to the character position.
func get_closest_offset_to_character() -> float:
	return walking_path.curve.get_closest_offset(walking_path.to_local(character.global_position))


func _is_curve_smooth(point_in: Vector2, point_out: Vector2) -> bool:
	# TODO: Compare length_squared() < path_pointy_tolerance
	return (point_in or point_out) and abs(point_in.cross(point_out)) <= path_continuous_tolerance


func _setup_points() -> void:
	var curve := walking_path.curve
	_points = curve.tessellate()
	_pointy_indexes.clear()

	# The points of the curve are also in the tessellated points, in the same order.
	var curve_index := 0
	for index in _points.size():
		if curve_index == curve.point_count:
			break
		if not _points[index].is_equal_approx(curve.get_point_position(curve_index)):
			continue
		if _is_pointy(curve_index):
			_pointy_indexes.append(index)
		curve_index += 1

	if is_path_closed:
		_points.remove_at(_points.size() - 1)


func _is_pointy(curve_index: int) -> bool:
	var curve := walking_path.curve
	var last_index := curve.point_count - 1
	if curve_index in [0, last_index]:
		return (
			not is_path_closed
			or not _is_curve_smooth(curve.get_point_in(last_index), curve.get_point_out(0))
		)
	return not _is_curve_smooth(curve.get_point_in(curve_index), curve.get_point_out(curve_index))


## Return true if the end of the path is the same point as the beginning.
func _is_path_closed() -> bool:
	if walking_path.curve.point_count < 3:
		return false

	var first_point_position: Vector2 = walking_path.curve.get_point_position(0)
	var last_point_position: Vector2 = walking_path.curve.get_point_position(
		walking_path.curve.point_count - 1
	)

	return first_point_position.is_equal_approx(last_point_position)
