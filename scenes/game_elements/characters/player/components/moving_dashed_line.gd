# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
@tool
class_name MovingDashedLine
extends Node2D
## Draws dashes that move along a path of [member points], and fade out toward the end of the
## line.
##
## The movement shows which way the line goes. The dashes follow the corners of the path. For
## example, [PlayerDetectBarrels] uses it to show where a projectile would go if repelled, bouncing
## off walls.
## [br][br]
## The points are in global coordinates, so enable [member CanvasItem.top_level] in the scene where
## it's used, and leave the node at the origin. The editor warns if it's not enabled.

## The length of each dash.
@export_range(1.0, 100.0, 1.0, "or_greater", "suffix:px") var dash_length: float = 14.0

## The gap between dashes.
@export_range(0.0, 100.0, 1.0, "or_greater", "suffix:px") var gap_length: float = 9.0

## The width of the dashes.
@export_range(1.0, 20.0, 0.5, "or_greater", "suffix:px") var width: float = 4.0

## How fast the dashes move along the line.
@export_range(0.0, 200.0, 1.0, "or_greater", "suffix:px/s") var speed: float = 38.0

## The distance along the path where the line starts. The path before it isn't drawn.
@export_range(0.0, 100.0, 1.0, "or_greater", "suffix:px") var start_offset: float = 26.0

## The path to draw the line along, in global coordinates.
var points: PackedVector2Array

## The maximum length of the line, from [member start_offset]. If the path is shorter, the line
## ends with the path.
var length: float = 150.0

## The color of the dashes. Its alpha is the opacity of the whole line, so it also fades the line
## in and out. Transparent at first, so the line is hidden.
var color: Color = Color.TRANSPARENT


func _set(property: StringName, _value: Variant) -> bool:
	if property == &"top_level" and Engine.is_editor_hint():
		# This is called before the value is set, so update the warning afterwards.
		update_configuration_warnings.call_deferred()
	# Let the property be set as usual.
	return false


func _get_configuration_warnings() -> PackedStringArray:
	if not top_level:
		return ["Enable Top Level, in Visibility, because the points are in global coordinates."]
	return []


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	# Hiding the node hides what it drew, without a redraw. Showing it again redraws it.
	visible = color.a > 0.0 and points.size() >= 2
	if visible:
		queue_redraw()


## Draw all the dashes in a single call.
func _draw() -> void:
	var colors := PackedColorArray()
	var pieces := get_dash_pieces(colors)
	# Drawing an empty multiline is an error.
	if pieces.is_empty():
		return
	draw_multiline_colors(pieces, colors, width)


## Return the start and end of each piece of dash, in pairs, and add the color of each piece to
## [param colors]. A dash that goes around a corner of the path is made of one piece on each side
## of the corner.
func get_dash_pieces(colors: PackedColorArray) -> PackedVector2Array:
	var pieces := PackedVector2Array()
	if points.size() < 2:
		return pieces
	# The distance along the path to each point.
	var distances := PackedFloat32Array([0.0])
	for index in range(1, points.size()):
		distances.append(distances[index - 1] + points[index - 1].distance_to(points[index]))
	var line_end := minf(start_offset + length, distances[-1])
	var line_length := line_end - start_offset
	if line_length <= 0.0:
		return pieces
	var step := dash_length + gap_length
	var offset := fposmod(Time.get_ticks_msec() / 1000.0 * speed, step)

	var segment := 0
	var distance := start_offset + offset - step
	while distance < line_end:
		var dash_start := maxf(distance, start_offset)
		var dash_end := minf(distance + dash_length, line_end)
		distance += step
		if dash_end <= dash_start:
			continue
		var along := (dash_start + dash_end - 2.0 * start_offset) * 0.5 / line_length
		var dash_color := color
		dash_color.a *= 1.0 - along * along
		while distances[segment + 1] < dash_start:
			segment += 1
		var piece_start := dash_start
		while true:
			var piece_end := minf(dash_end, distances[segment + 1])
			pieces.append(_get_point_at(distances, segment, piece_start))
			pieces.append(_get_point_at(distances, segment, piece_end))
			colors.append(dash_color)
			if dash_end <= distances[segment + 1]:
				break
			segment += 1
			piece_start = distances[segment]
	return pieces


## The point at [param distance] along the path, which is in the [param segment] that starts at
## that index of [member points].
func _get_point_at(distances: PackedFloat32Array, segment: int, distance: float) -> Vector2:
	var segment_length := distances[segment + 1] - distances[segment]
	if is_zero_approx(segment_length):
		return points[segment]
	var weight := (distance - distances[segment]) / segment_length
	return points[segment].lerp(points[segment + 1], weight)
