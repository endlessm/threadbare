# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
class_name PlayerDetectBarrels
extends Node2D
## Shows where the nearest projectile would go if repelled now, and highlights the barrel it would
## fill.
##
## It follows the nearest [Projectile] within [member visible_distance], in the direction in which
## the repel would send it. It's placed at the position of [PlayerRepel], so the direction is the
## same: from this node to the projectile.
## [br][br]
## It follows the path of the projectile in that direction, bouncing off walls, up to
## [member max_bounces] times, and shows it with a [MovingDashedLine]. Each straight part of the
## path is up to [member segment_length] long: if it doesn't hit anything in that length, the path
## ends there. If the projectile would fill a [FillingBarrel], the barrel is highlighted with
## [member FillingBarrel.highlighted], and the line goes all the way to the barrel, with
## [member aiming_line_color]. Otherwise, the line is up to [member line_length] long.
## [br][br]
## This comes from Lázaro's blessing in the El Hilo que no tejí StoryQuest.

const PROJECTILES_GROUP: StringName = &"projectiles"
const FILLING_BARRELS_GROUP: StringName = &"filling_barrels"

## The color of the projectile shapes drawn for debugging, see [method _draw].
const DEBUG_PROJECTILE_COLOR := Color(1.0, 0.3, 0.3, 0.8)

## The color of the projectile shapes drawn for debugging when the path ends in a barrel that
## would be filled.
const DEBUG_AIMING_PROJECTILE_COLOR := Color(0.3, 1.0, 0.4, 0.8)

## The color of the hit boxes drawn for debugging.
const DEBUG_HIT_BOX_COLOR := Color(0.3, 0.7, 1.0, 0.6)

## Projectiles farther than this are not followed.
@export_range(10.0, 500.0, 1.0, "or_greater", "suffix:px") var visible_distance: float = 170.0

## How many times the path of the projectile can bounce off walls before giving up.
@export_range(0, 20, 1, "or_greater") var max_bounces: int = 8

## How far the path is followed in a straight line, before giving up if it doesn't hit anything.
@export_range(100.0, 5000.0, 10.0, "or_greater", "suffix:px") var segment_length: float = 1600.0

## The path is followed every this many physics frames. The direction doesn't change that fast.
@export_range(1, 10, 1) var physics_frames_between_checks: int = 3

## How fast the line fades in and out, in opacity per second.
@export_range(0.1, 20.0, 0.1, "or_greater") var fade_speed: float = 6.0

## The length of the line when the projectile wouldn't fill a barrel. When it would, the line goes
## along the whole path to the barrel.
@export_range(10.0, 500.0, 1.0, "or_greater", "suffix:px") var line_length: float = 150.0

## The color of the line.
@export var line_color: Color = Color(1.0, 0.95, 0.82, 0.95)

## The color of the line when the projectile would fill a barrel.
@export var aiming_line_color: Color = Color(1.0, 0.85, 0.4, 1.0)

var _projectile: Projectile
var _direction: Vector2
var _opacity: float = 0.0
var _aimed_barrel: FillingBarrel
var _physics_frames: int = 0

## The hit boxes of the barrels grown by the projectile rectangle, see
## [method _get_grown_hit_box].
var _grown_hit_boxes: Dictionary[FillingBarrel, Rect2] = { }

## The projectile rectangle that [member _grown_hit_boxes] were grown by.
var _grown_by_projectile_rect: Rect2

## The path of the projectile, in global coordinates: where it starts, each bounce, and where it
## ends. Found in the physics process, every few frames, see [method _find_barrel].
var _path: PackedVector2Array

## Whether to draw the collision shapes for debugging, see [method _draw].
var _draws_debug_shapes: bool

## The grown hit boxes of the barrels that can stop the projectile, in global coordinates. Only
## kept when [member _draws_debug_shapes]. Not read from [member _grown_hit_boxes], which can
## have freed barrels.
var _debug_hit_boxes: Array[Rect2]

@onready var line: MovingDashedLine = %MovingDashedLine


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_DISABLED, NOTIFICATION_EXIT_TREE:
			# Turned off, for example when the player is defeated. Don't leave a barrel
			# highlighted.
			_projectile = null
			_opacity = 0.0
			_set_aimed_barrel(null)
			line.color.a = 0.0
			_path.clear()
			_debug_hit_boxes.clear()


func _ready() -> void:
	_draws_debug_shapes = get_tree().debug_collisions_hint


func _process(delta: float) -> void:
	var previous_projectile := _projectile
	_projectile = _get_nearest_projectile()
	if _projectile != previous_projectile:
		# The path was for another projectile, or for none. Find the new one in the next physics
		# frame.
		_path.clear()
		_debug_hit_boxes.clear()
		_physics_frames = physics_frames_between_checks - 1
	if _projectile:
		_direction = global_position.direction_to(_projectile.global_position)
	else:
		_set_aimed_barrel(null)

	# When the projectile goes away, the line fades out where it was.
	var target_opacity := 1.0 if _projectile else 0.0
	_opacity = move_toward(_opacity, target_opacity, fade_speed * delta)

	var is_aiming := _aimed_barrel != null
	if _projectile:
		# When the projectile goes away, the line keeps its last path.
		line.points = _get_line_points()
	line.length = INF if is_aiming else line_length
	var base_color := aiming_line_color if is_aiming else line_color
	line.color = Color(base_color, base_color.a * _opacity)

	if _draws_debug_shapes:
		# The shapes are in global coordinates, so redraw when the player moves too.
		queue_redraw()


## The path moved with the projectile. The path is found every few physics frames, and the
## projectile moves in between.
func _get_line_points() -> PackedVector2Array:
	var line_points := PackedVector2Array()
	if _path.is_empty():
		return line_points
	var moved := _projectile.global_position - _path[0]
	for point in _path:
		line_points.append(point + moved)
	return line_points


## Draw the shape of the projectile at each point of the path, and the hit boxes that can stop
## it, grown by the size of the projectile. Only when Debug > Visible Collision Shapes is on.
func _draw() -> void:
	# Godot also redraws when the node is shown, for example when the ability is turned on.
	if not _draws_debug_shapes:
		return
	var projectile_color := DEBUG_AIMING_PROJECTILE_COLOR if _aimed_barrel else DEBUG_PROJECTILE_COLOR
	for point in _path:
		var projectile_position := to_local(point) + _grown_by_projectile_rect.position
		var projectile_rect := Rect2(projectile_position, _grown_by_projectile_rect.size)
		draw_rect(projectile_rect, projectile_color, false)
	for grown_rect in _debug_hit_boxes:
		draw_rect(Rect2(to_local(grown_rect.position), grown_rect.size), DEBUG_HIT_BOX_COLOR, false)


## Motion tests can only be done in the physics process.
func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_projectile):
		return
	_physics_frames += 1
	if _physics_frames % physics_frames_between_checks != 0:
		return
	_set_aimed_barrel(_find_barrel(_projectile, _direction))


func _get_nearest_projectile() -> Projectile:
	var nearest: Projectile = null
	var nearest_distance := visible_distance
	for node: Node in get_tree().get_nodes_in_group(PROJECTILES_GROUP):
		var projectile := node as Projectile
		if not projectile or projectile.is_queued_for_deletion():
			continue
		var distance := global_position.distance_to(projectile.global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = projectile
	return nearest


func _set_aimed_barrel(barrel: FillingBarrel) -> void:
	if barrel == _aimed_barrel:
		return
	if is_instance_valid(_aimed_barrel):
		_aimed_barrel.highlighted = false
	_aimed_barrel = barrel
	if is_instance_valid(_aimed_barrel):
		_aimed_barrel.highlighted = true


## Follow the path of [param projectile] if repelled in [param direction], bouncing off walls,
## and return the barrel it would fill, or null.
## [br][br]
## The walls are found by testing the motion of the projectile itself, so its shape and its
## collision mask are used. The body of a barrel is a wall too.
## [br][br]
## The hit box of a barrel can't be found that way. It's in no layer, only the projectiles are in
## its mask, and physics queries only find bodies with a layer in the mask of the query. Also, the
## projectile doesn't bounce off it: the contact is only reported, so the projectile goes through
## and [signal RigidBody2D.body_entered] is emitted. So the hit boxes are checked by hand, see
## [method _find_hit_box].
## [br][br]
## When entering a hit box, it does what [method Projectile._on_body_entered] does:
## [br]- A [FillingBarrel] with the same label, not locked, is filled.
## [br]- A locked [FillingBarrel] with the same label, or a [FragileBarrel] with another label,
## stops the projectile without being filled.
## [br]- A [FillingBarrel] with another label does nothing. The projectile goes through the hit
## box and bounces off the body of the barrel.
func _find_barrel(projectile: Projectile, direction: Vector2) -> FillingBarrel:
	var barrels := _get_stopping_barrels(projectile)
	var projectile_rect := _get_projectile_rect(projectile)
	if projectile_rect != _grown_by_projectile_rect:
		_grown_hit_boxes.clear()
		_grown_by_projectile_rect = projectile_rect
	var parameters := PhysicsTestMotionParameters2D.new()
	var result := PhysicsTestMotionResult2D.new()
	var from := projectile.global_transform
	_path = PackedVector2Array([from.origin])
	if _draws_debug_shapes:
		_debug_hit_boxes.assign(barrels.map(_get_grown_hit_box))
	for _bounce in max_bounces + 1:
		parameters.from = from
		parameters.motion = direction * segment_length
		var hit_wall := PhysicsServer2D.body_test_motion(projectile.get_rid(), parameters, result)
		# The motion test finds the wall with a binary search of 8 steps, so it's only precise to
		# 1/256 of the motion, some pixels. The travel stops on the safe side, before touching the
		# wall. Check the hit boxes up to the unsafe side, where it touches the wall, so hitting
		# the body of a barrel (which is inside its hit box) counts as entering the hit box.
		var unsafe_fraction := result.get_collision_unsafe_fraction() if hit_wall else 1.0
		var checked_motion := parameters.motion * unsafe_fraction
		var barrel := _find_hit_box(barrels, from.origin, checked_motion)
		_add_path_point(
			from.origin,
			checked_motion,
			barrel,
			result.get_travel() if hit_wall else checked_motion,
		)
		if barrel:
			return null if barrel.is_locked or barrel.label != projectile.label else barrel
		if not hit_wall:
			return null
		from.origin += result.get_travel()
		direction = direction.bounce(result.get_collision_normal())
	return null


## Add where a part of the path ends to [member _path]: where it enters the hit box of
## [param barrel] if any, otherwise where it bounces or gives up, after [param travel].
func _add_path_point(
	start: Vector2,
	checked_motion: Vector2,
	barrel: FillingBarrel,
	travel: Vector2,
) -> void:
	if barrel:
		var grown_rect := _get_grown_hit_box(barrel)
		travel = checked_motion * _get_entering_fraction(grown_rect, start, checked_motion)
	_path.append(start + travel)


## The barrels that would stop [param projectile] when entering their hit box, see
## [method _find_barrel].
func _get_stopping_barrels(projectile: Projectile) -> Array[FillingBarrel]:
	var barrels: Array[FillingBarrel] = []
	for barrel: FillingBarrel in get_tree().get_nodes_in_group(FILLING_BARRELS_GROUP):
		if not barrel.hit_box.can_process() or barrel.hit_box_collision_shape_2d.disabled:
			# Completed barrels disable the process of their hit box, and broken fragile barrels
			# disable its shape.
			continue
		if barrel is FragileBarrel or barrel.label == projectile.label:
			barrels.append(barrel)
	return barrels


## Return the first barrel whose hit box the projectile would enter when moving by
## [param motion] from [param start], or null.
func _find_hit_box(barrels: Array[FillingBarrel], start: Vector2, motion: Vector2) -> FillingBarrel:
	var first_barrel: FillingBarrel = null
	var first_fraction := INF
	for barrel in barrels:
		var fraction := _get_entering_fraction(_get_grown_hit_box(barrel), start, motion)
		if fraction >= 0.0 and fraction < first_fraction:
			first_fraction = fraction
			first_barrel = barrel
	return first_barrel


## Return the hit box of [param barrel] grown by [member _grown_by_projectile_rect], so the
## projectile can be checked as a point.
## [br][br]
## The hit box is the bounding rectangle of its shape, which is exact because it's a rectangle.
## It's cached, because barrels are [StaticBody2D]s that don't move. The cache is cleared when
## the projectile rectangle changes, not when the projectile changes: the grown hit boxes only
## depend on its size.
func _get_grown_hit_box(barrel: FillingBarrel) -> Rect2:
	if barrel not in _grown_hit_boxes:
		var hit_box_shape := barrel.hit_box_collision_shape_2d
		var hit_box_rect := hit_box_shape.global_transform * hit_box_shape.shape.get_rect()
		_grown_hit_boxes[barrel] = Rect2(
			hit_box_rect.position - _grown_by_projectile_rect.end,
			hit_box_rect.size + _grown_by_projectile_rect.size,
		)
	return _grown_hit_boxes[barrel]


## Return the bounding rectangle of the collision shape of [param projectile], relative to its
## position. We assume that projectiles have a single shape that doesn't rotate. The visuals may
## rotate.
static func _get_projectile_rect(projectile: Projectile) -> Rect2:
	var shape_owner_id := projectile.get_shape_owners()[0]
	var shape := projectile.shape_owner_get_shape(shape_owner_id, 0)
	return projectile.shape_owner_get_transform(shape_owner_id) * shape.get_rect()


## Return the fraction of [param motion] at which a point moving from [param start] enters
## [param rect], or -1 if it doesn't. Also -1 if it starts inside, because then the projectile
## has entered it already.
static func _get_entering_fraction(rect: Rect2, start: Vector2, motion: Vector2) -> float:
	var entering := 0.0
	var leaving := 1.0
	for axis in 2:
		if is_zero_approx(motion[axis]):
			if start[axis] < rect.position[axis] or start[axis] > rect.end[axis]:
				return -1.0
			continue
		var near := (rect.position[axis] - start[axis]) / motion[axis]
		var far := (rect.end[axis] - start[axis]) / motion[axis]
		entering = maxf(entering, minf(near, far))
		leaving = minf(leaving, maxf(near, far))
		if entering > leaving:
			return -1.0
	return entering if entering > 0.0 else -1.0
