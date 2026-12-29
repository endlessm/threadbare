# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
@tool
class_name PlayerSlowdownProjectiles
extends Node2D
## Slows down the projectiles that come within [member radius] of the player, so they are easier
## to repel.
##
## When a projectile enters the area, it's slowed down with [code]slow_down(true)[/code], and when
## it leaves, it speeds back up with [code]slow_down(false)[/code]. Any body with a
## [code]slow_down()[/code] method can be slowed down, see [method Projectile.slow_down]. How much
## and how fast a projectile slows down is set in its [member Projectile.properties].
## [br][br]
## The area is shown with a [DashedCircle], which gets the same [member radius]. Set its look in
## the scene.
## [br][br]
## This comes from Luto's blessing in the El Hilo que no tejí StoryQuest.

## The radius of the area in which projectiles are slowed down.
@export_range(10.0, 500.0, 1.0, "or_greater", "suffix:px") var radius: float = 130.0:
	set = _set_radius

@onready var area_2d: Area2D = %Area2D
@onready var collision_shape_2d: CollisionShape2D = %CollisionShape2D
@onready var dashed_circle: DashedCircle = %DashedCircle


#region Setters

func _set_radius(new_radius: float) -> void:
	radius = new_radius
	if not is_node_ready():
		return
	var circle := collision_shape_2d.shape as CircleShape2D
	if circle:
		circle.radius = radius
	dashed_circle.radius = radius

#endregion


func _ready() -> void:
	_set_radius(radius)
	if Engine.is_editor_hint():
		return
	area_2d.body_entered.connect(_on_body_entered)
	area_2d.body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node2D) -> void:
	if body.has_method("slow_down"):
		body.slow_down(true)


func _on_body_exited(body: Node2D) -> void:
	if body.has_method("slow_down"):
		body.slow_down(false)
