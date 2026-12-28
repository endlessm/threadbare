# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
class_name Projectile
extends RigidBody2D
## A projectile that moves, bounces, can be repelled, and hits things.
##
## @tutorial: https://github.com/endlessm/threadbare/discussions/1323
##
## When the projectile collides with a body, it calls
## [code]got_hit_by_projectile(projectile, body)[/code] on the body, or on its owner, if they
## have that method. The body decides what happens: for example, it can count the hit, remove
## the projectile, or let it bounce. A wall could break after 3 hits. A scene with several
## bodies can tell which one was hit from [code]body[/code], like a [FillingBarrel], which only
## counts hits on its hit box.
## [br][br]
## The projectile has a [member label], the kind of projectile, which the bodies it hits may
## match or ignore, and an optional [member color] to tint it.
## [br][br]
## Projectiles started as a piece of the fill-matching mechanic, which is still their main use:
## a [ThrowingEnemy] or a [ThrowProjectileBehavior] throws them, [FillGameLogic] gives them the
## label and color of a [FillingBarrel] that is not filled yet, and the barrel fills up when a
## projectile with its label hits it.
## [br][br]
## The projectile will live in the scene until [member duration_timer] times up.
## When the projectile collides with anything, this timer is resetted, so the
## projectile life is expanded.

## The name of the method that the projectile calls on the bodies it hits.
const HIT_METHOD := &"got_hit_by_projectile"

## The kind of projectile. The bodies it hits may match it, like a [FillingBarrel] does with
## its own label, or ignore it.
@export var label: String = "???"

## Optional color to tint the projectile. Use it together with the label to make a
## color-matching game.
@export var color: Color:
	set = _set_color

## Whether this projectile hits the player.
@export var can_hit_player: bool = true:
	set = _set_can_hit_player

## Whether this projectile hits the enemies.
@export var can_hit_enemy: bool = false:
	set = _set_can_hit_enemy

@export_group("Movement")

## The speed of the initial impulse and the bouncing impulse.
@export_range(10., 100., 5., "or_greater", "or_less", "suffix:m/s") var speed: float = 30.0

## The speed after the projectile gets hit.
@export_range(10., 100., 5., "or_greater", "or_less", "suffix:m/s") var hit_speed: float = 100.0

## The fraction of [member speed] that the projectile moves at while slowed down, see
## [method slow_down]. Also after being repelled, so it's never relative to [member hit_speed].
@export_range(0.0, 1.0, 0.05) var slowdown_factor: float = 0.1

## How fast the projectile speeds up to its current speed: [member speed], [member hit_speed], or
## [member speed] multiplied by [member slowdown_factor] while slowed down. For example, after
## [code]slow_down(false)[/code].
@export_range(10, 4000, 10, "or_greater", "suffix:px/s²") var speed_step: float = 400.0

## How fast the projectile slows down to its current speed, when it's faster. For example, after
## [code]slow_down(true)[/code].
@export_range(10, 4000, 10, "or_greater", "suffix:px/s²") var slowdown_step: float = 400.0

## The initial direction.
@export var direction: Vector2 = Vector2(0, -1):
	set = _set_direction

## The life span of the projectile.
@export_range(0., 10., 0.1, "or_greater", "suffix:s") var duration: float = 5.0

## If set, the projectile will constantly adjust itself to target this node. It will still start
## moving in the initial [member direction]. It stops following it once repelled, so it goes in
## the exact direction it was repelled.
@export var node_to_follow: Node2D = null

@export_group("FXs")

## A small visual effect used when the projectile collides with things.
@export var small_fx_scene: PackedScene

## A big visual effect used when the projectile explodes.
@export var big_fx_scene: PackedScene

## A scene with a trail particles visual effect. It should contain a [class GPUParticles2D] as
## root node. When the projectile gets hit, the [member GPUParticles2D.amount_ratio] is set to 1.
@export var trail_fx_scene: PackedScene

@export_group("Dissapear Clue")

## The projectile will blink for a certain amount of times before dissapering. For that, this
## AnimationPlayer should have an animation named "blink".
@export var blink_animation_player: AnimationPlayer

## The time in seconds to show the disappear animation.
@export_range(0.0, 10.0, 0.5) var dissapear_duration: float = 2.0

## The number of times the projectile blinks before disappearing.
@export_range(1, 10, 1) var blink_times: int = 3

var _dissapear_timer: Timer
var _trail_particles: GPUParticles2D

## Set by [method slow_down].
var _is_slowed: bool = false

## True after being repelled, see [method got_repelled].
var _is_repelled: bool = false

@onready var visible_things: Node2D = %VisibleThings
@onready var animated_sprite_2d: AnimatedSprite2D = %AnimatedSprite2D
@onready var trail_fx_marker: Marker2D = %TrailFXMarker

## How long the projectile lives in the scene.
## [br][br]
## This timer is restarted each time the projectile collides with anything.
## So the life of the projectile is extended in each collision.
@onready var duration_timer: Timer = %DurationTimer

@onready var hit_sound: AudioStreamPlayer2D = %HitSound


func _set_color(new_color: Color) -> void:
	color = new_color
	modulate = color if color else Color.WHITE


func _set_direction(new_direction: Vector2) -> void:
	if not new_direction.is_normalized():
		direction = new_direction.normalized()
	else:
		direction = new_direction


func _set_can_hit_player(new_can_hit_player: bool) -> void:
	can_hit_player = new_can_hit_player
	set_collision_mask_value(Enums.CollisionLayers.PLAYERS_HITBOX, can_hit_player)


func _set_can_hit_enemy(new_can_hit_enemy: bool) -> void:
	can_hit_enemy = new_can_hit_enemy
	set_collision_mask_value(Enums.CollisionLayers.ENEMIES_HITBOX, can_hit_enemy)


func _ready() -> void:
	body_entered.connect(_on_body_entered)

	if trail_fx_scene:
		_trail_particles = trail_fx_scene.instantiate()
		trail_fx_marker.add_child(_trail_particles)

	_set_color(color)

	duration_timer.wait_time = duration
	duration_timer.start()
	var impulse: Vector2 = direction * speed
	apply_impulse(impulse)

	if blink_animation_player:
		_dissapear_timer = Timer.new()
		# If the dissapear duration is equal or greater than the duration, start blinking
		# almost immediately.
		if dissapear_duration >= duration:
			_dissapear_timer.wait_time = 0.1
		else:
			_dissapear_timer.wait_time = dissapear_duration
		_dissapear_timer.one_shot = true
		_dissapear_timer.timeout.connect(_on_blink_timer_timeout)
		add_child(_dissapear_timer)
		_dissapear_timer.start()


func _process(_delta: float) -> void:
	visible_things.rotation = linear_velocity.angle()


func _physics_process(delta: float) -> void:
	if node_to_follow and not _is_repelled:
		var direction_to_target: Vector2 = global_position.direction_to(
			node_to_follow.global_position
		)
		var force: Vector2 = direction_to_target * speed
		constant_force = force

	# The impulses of _ready() and got_repelled() are only applied in the next physics step. Until
	# then the velocity is zero, and setting it would cancel them.
	if linear_velocity.is_zero_approx():
		return

	# Keep the direction, which changes with bounces and the force above, and move the speed
	# toward the current one.
	var target_speed := _get_target_speed()
	var step := slowdown_step if linear_velocity.length() > target_speed else speed_step
	var current_speed := move_toward(linear_velocity.length(), target_speed, step * delta)
	linear_velocity = linear_velocity.normalized() * current_speed


## The speed to move at: [member speed] multiplied by [member slowdown_factor] while slowed
## down, [member hit_speed] after being repelled, otherwise [member speed].
func _get_target_speed() -> float:
	var target_speed := speed
	if _is_slowed:
		target_speed = speed * slowdown_factor
	elif _is_repelled:
		target_speed = hit_speed
	# The speeds are applied as impulses (see _ready() and got_repelled()), so the projectile
	# moves at the speed divided by its mass.
	return target_speed / mass


## Slow down the projectile to [member slowdown_factor] of [member speed], by
## [member slowdown_step], if [param slowed] is true. Otherwise, speed it back up, by
## [member speed_step]. Being repelled also speeds it back up.
func slow_down(slowed: bool) -> void:
	_is_slowed = slowed


## Add a small effect scene to the current scene in the current position.
func add_small_fx() -> void:
	if not small_fx_scene:
		return
	var small_fx: Node2D = small_fx_scene.instantiate()
	if color:
		small_fx.modulate = color
	get_tree().current_scene.add_child(small_fx)
	small_fx.global_position = global_position


func _on_body_entered(body: Node2D) -> void:
	# A body that removed the projectile already handled it, maybe together with another body
	# of the same scene in this physics step.
	if is_queued_for_deletion():
		return
	_on_projectile_hit()
	# Bodies like the hit box of a FillingBarrel are part of a scene that handles the hit.
	var target: Node = body if body.has_method(HIT_METHOD) else body.owner
	if target and target.has_method(HIT_METHOD):
		target.call(HIT_METHOD, self, body)


## Called from the Repel component when this body
## enters the repel area.
func got_repelled(repel_direction: Vector2) -> void:
	# Leave at the full repel speed, even if it was slowed.
	_is_slowed = false
	_is_repelled = true
	# The force stays applied until changed, so remove the homing force.
	constant_force = Vector2.ZERO
	_on_projectile_hit()
	var hit_vector: Vector2 = repel_direction * hit_speed
	hit_sound.play()
	animated_sprite_2d.speed_scale = 2
	if _trail_particles:
		_trail_particles.amount_ratio = 1.
	linear_velocity = Vector2.ZERO
	apply_impulse(hit_vector)


func explode() -> void:
	if big_fx_scene:
		var big_fx: Node2D = big_fx_scene.instantiate()
		if color:
			big_fx.modulate = color
		get_tree().current_scene.add_child(big_fx)
		big_fx.global_position = global_position
	queue_free()


func _on_duration_timer_timeout() -> void:
	explode()


## Remove the ball from the scene after the goal is reached.
## Wait a short random time and then explode.
func remove() -> void:
	await get_tree().create_timer(randf_range(0., 3.)).timeout
	explode()


func _on_blink_timer_timeout() -> void:
	var animation_duration := blink_animation_player.get_animation(&"blink").length
	var real_duration := duration - _dissapear_timer.wait_time
	var blink_effect_time := (animation_duration / real_duration) * blink_times
	blink_animation_player.play(&"blink", -1, blink_effect_time)


func _on_projectile_hit() -> void:
	add_small_fx()

	# Reset timers and blink animation:
	duration_timer.start()

	if blink_animation_player:
		# If the projectile collides with another object or is repelled the animation and timer will
		# reset.
		if _dissapear_timer.is_stopped():
			blink_animation_player.play("RESET")
		_dissapear_timer.start()
