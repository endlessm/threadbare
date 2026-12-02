# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
@tool
class_name DashedCircle
extends Node2D
## Draws a dashed circle.
##
## For example, [PlayerSlowdownProjectiles] uses it to show its area. It's only redrawn when a
## property changes.

## Number of dashes in the circle.
const DASHES: int = 30

## The part of each dash that is drawn. The rest is the gap until the next dash.
const DASH_PART: float = 0.55

## The line segments that draw each dash.
const SEGMENTS_PER_DASH: int = 6

## The radius of the circle.
@export_range(10.0, 500.0, 1.0, "or_greater", "suffix:px") var radius: float = 130.0:
	set = _set_radius

## The color of the dashes.
@export var color: Color = Color(0.62, 0.82, 1.0, 0.7):
	set = _set_color

## The width of the dashes.
@export_range(1.0, 10.0, 0.5, "or_greater", "suffix:px") var width: float = 3.0:
	set = _set_width


#region Setters

func _set_radius(new_radius: float) -> void:
	radius = new_radius
	queue_redraw()


func _set_color(new_color: Color) -> void:
	color = new_color
	queue_redraw()


func _set_width(new_width: float) -> void:
	width = new_width
	queue_redraw()

#endregion


func _draw() -> void:
	var step := TAU / DASHES
	for i in DASHES:
		var start_angle := i * step
		draw_arc(
			Vector2.ZERO,
			radius,
			start_angle,
			start_angle + step * DASH_PART,
			SEGMENTS_PER_DASH,
			color,
			width,
			true,
		)
