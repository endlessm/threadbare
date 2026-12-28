# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
@tool
class_name FragileBarrel
extends FillingBarrel

## Emitted when barrel's health reaches 0.
signal barrel_destroyed(barrel_instance: FragileBarrel)

@onready var crack_overlay_node: AnimatedSprite2D = %CrackOverlay
@onready var crack_sound: AudioStreamPlayer2D = %CrackSound
@onready var shatter_sound: AudioStreamPlayer2D = %ShatterSound
@onready var health_component: HealthComponent = %HealthComponent


func _ready() -> void:
	super._ready()
	crack_overlay_node.visible = false


## Fill the barrel if [param projectile] hits the [member hit_box] with the [member label] of
## the barrel, or damage it if not. The projectile is removed either way. Projectiles that hit
## the body of the barrel, outside of the hit box, bounce.
func got_hit_by_projectile(projectile: Projectile, body: Node2D) -> void:
	if body != hit_box:
		return
	projectile.queue_free()
	# Ignore if already full or destroyed
	if _amount >= needed_amount or health_component.has_depleted_health:
		return

	if projectile.label == self.label:
		increment()
	else:
		health_component.damage(1)


func update_cracks() -> void:
	# IMPROVEMENT: Calculate frame index proportionally based on damage percentage.
	var total_frames: int = crack_overlay_node.sprite_frames.get_frame_count("default")
	var frame_index: int = int(floor((health_component.damage_taken_ratio) * total_frames))

	# Clamp to ensure we don't exceed available frames (0-based index)
	frame_index = clamp(frame_index, 0, total_frames - 1)

	crack_overlay_node.visible = true
	crack_overlay_node.frame = frame_index


func _on_health_component_health_depleted() -> void:
	crack_overlay_node.visible = false

	shatter_sound.play()

	hit_box_collision_shape_2d.set_deferred("disabled", true)
	collision_shape_2d.set_deferred("disabled", true)

	# Play destruction animation directly
	animated_sprite_2d.play("shatter")
	await animated_sprite_2d.animation_finished

	barrel_destroyed.emit(self)


func _on_health_component_health_changed() -> void:
	crack_sound.play()
	update_cracks()
