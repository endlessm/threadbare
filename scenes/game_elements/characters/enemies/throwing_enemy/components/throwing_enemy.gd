# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
@tool
class_name ThrowingEnemy
extends CharacterBody2D
## Enemy that throws [Projectile]s to the player.
##
## @tutorial: https://github.com/endlessm/threadbare/discussions/1323
##
## This is a piece of the fill-matching mechanic.
## [br][br]
## When throwing, the label/color of the [member projectile_scene] that is
## thrown are picked from [member allowed_labels] and [member color_per_label].
## These are typically updated by a [FillGameLogic] node in the scene.
## [br][br]
## If you want to throw different scenes depending on the target label, use
## [member projectile_scene_for_label].

enum State {
	IDLE,
	WALKING,
	ATTACKING,
	DEFEATED,
}

## Animations that [member sprite_frames] is expected to have.
const REQUIRED_ANIMATIONS: Array[StringName] = [
	&"idle",
	&"walk",
	&"attack",
	&"attack anticipation",
	&"defeated",
]

const DEFAULT_SPRITE_FRAME: SpriteFrames = preload("uid://deosvk5k4su5f")

## When targetting the next walking position, skip this slice of the circle.
const WALK_TARGET_SKIP_ANGLE: float = PI / 4.

## When targetting the next walking position, skip an inner circle. The radius of the inner
## circle is this proportion of the [member walking_range].
const WALK_TARGET_SKIP_RANGE: float = 0.25

## The projectile will be instantiated at this distance from the [member projectile_marker] node,
## in the direction of the player.
@export_range(0., 100., 1., "or_greater", "suffix:m") var distance: float = 20.0

## The period of time between throwing projectiles.
## [br][br]
## The enemy throws first when it starts, after the "attack anticipation" animation of
## [member sprite_frames], and then every period, while "attack once" plays. The anticipation
## starts before each throw, so it doesn't add to the period. If the period is shorter than
## the whole attack, the next throw comes while "attack once" plays: then the enemy throws
## again without the anticipation, and plays "attack once" from the start.
@export_range(0.1, 10., 0.1, "or_greater", "suffix:s") var throwing_period: float = 5.0:
	set(value):
		throwing_period = value
		if timer:
			timer.wait_time = throwing_period

## Use this to have 2 enemies throwing projectiles alternatively and at the same pace
## (same [member throwing_period]).
@export var odd_shoot: bool = false

## Whether the enemy starts attacking or walking automatically. If false, make sure
## to call [method start].
@export var autostart: bool = false

@export_group("Visuals")

## The SpriteFrames must have specific animations.
## See [constant REQUIRED_ANIMATIONS].
@export var sprite_frames: SpriteFrames = DEFAULT_SPRITE_FRAME:
	set = _set_sprite_frames

@export_group("Sounds")

## Sound that plays while this enemy is not attacking
@export var idle_sound_stream: AudioStream:
	set = _set_idle_sound_stream
## Sound that plays when this enemy starts its attack.
@export var attack_sound_stream: AudioStream:
	set = _set_attack_sound_stream

@export_group("Projectile", "projectile")

## The scene to instantiate when spawning a projectile. The scene's root node
## should be a [Projectile].
## [br][br]
## If this is not set, then [member projectile_scene_for_label] must contain a
## scene for every possible label.
@export var projectile_scene: PackedScene:
	set(new_value):
		projectile_scene = new_value
		update_configuration_warnings()

## Alternative projectile scenes to spawn based on the target label.
## [br][br]
## When launching a projectile, if the chosen label is found in this dictionary,
## the associated scene will be used. If not, the default [member projectile_scene]
## will be used.
@export var projectile_scene_for_label: Dictionary[String, PackedScene]:
	set(new_value):
		projectile_scene_for_label = new_value
		update_configuration_warnings()

## The speed of the projectile initial impulse and the projectile bouncing impulse.
# fmt: off
# gdscript-formatter joins the annotation with the variable, going over the
# maximum line length.
@export_range(10., 100., 5., "or_greater", "or_less", "suffix:m/s")
var projectile_speed: float = 30.0
# fmt: on

## The life span of the projectile.
@export_range(0., 10., 0.1, "or_greater", "suffix:s") var projectile_duration: float = 5.0

## If true, the projectile will constantly adjust itself to target the player.
@export var projectile_follows_player: bool = false

@export_group("Walking", "walking")

## If this is not zero, the enemy walks this amount of time between being idle and
## throwing. If it is bigger than [member throwing_period], the enemy walks all the
## time.
@export_range(0., 10., 0.1, "or_greater", "suffix:s") var walking_time: float = 0.0:
	set(value):
		walking_time = value
		queue_redraw()

## The range that the enemy is allowed to walk. This is the radius of a circle that
## has the initial position as center. The range is visible in the editor when
## [member walking_time] is not zero.
@export_range(0., 500., 1., "or_greater", "suffix:m") var walking_range: float = 300.0:
	set(value):
		walking_range = value
		queue_redraw()

## The moving speed of the enemy when walking.
@export_range(20, 300, 5, "or_greater", "or_less", "suffix:m/s") var walking_speed: float = 50.0

## The label of each projectile thrown will be a random choice from this array.
## So if a label appears more than once, this will increase the chance that it is thrown.
var allowed_labels: Array[String] = ["???"]

## Optional mapping of color per label. This is used to tint projectiles to make a
## color-matching game.
var color_per_label: Dictionary[String, Color]

var _player: Node2D
var _initial_position: Vector2
var _target_position: Vector2
var _is_attacking: bool
var _is_defeated: bool
var _has_started: bool = false

## Whether the enemy already decided how to get to the next throw: with the anticipation, or
## throwing again while "attack once" plays.
var _is_next_throw_prepared: bool = false

@onready var timer: Timer = %Timer
@onready var projectile_marker: Marker2D = %ProjectileMarker
@onready var hit_box: Area2D = %HitBox
@onready var animated_sprite_2d: AnimatedSprite2D = %AnimatedSprite2D
@onready var animation_player: AnimationPlayer = %AnimationPlayer
@onready var _idle_sound: AudioStreamPlayer2D = %IdleSound
@onready var _attack_sound: AudioStreamPlayer2D = %AttackSound


func _set_sprite_frames(new_sprite_frames: SpriteFrames) -> void:
	sprite_frames = new_sprite_frames
	if not is_node_ready():
		return
	if new_sprite_frames == null:
		new_sprite_frames = DEFAULT_SPRITE_FRAME
	if not Engine.is_editor_hint():
		_add_attack_once_fallback(new_sprite_frames)
	animated_sprite_2d.sprite_frames = new_sprite_frames
	update_configuration_warnings()


## The attack plays the "attack once" sprite animation after "attack anticipation".
## Older [SpriteFrames] don't have it, and their "attack" animation is
## the equivalent, so add "attack once" as a copy of it.
static func _add_attack_once_fallback(frames: SpriteFrames) -> void:
	if frames.has_animation(&"attack once") or not frames.has_animation(&"attack"):
		return
	frames.add_animation(&"attack once")
	frames.set_animation_speed(&"attack once", frames.get_animation_speed(&"attack"))
	frames.set_animation_loop(&"attack once", false)
	for i in frames.get_frame_count(&"attack"):
		frames.add_frame(
			&"attack once",
			frames.get_frame_texture(&"attack", i),
			frames.get_frame_duration(&"attack", i),
		)


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: Array = []
	for animation in REQUIRED_ANIMATIONS:
		if not sprite_frames.has_animation(animation):
			warnings.append("sprite_frames is missing the following animation: %s" % animation)
	if not projectile_scene and not projectile_scene_for_label:
		warnings.append(
			"At least one of projectile_scene and projectile_scene_for_label must be set"
		)
	return warnings


func _ready() -> void:
	_initial_position = position
	_set_sprite_frames(sprite_frames)
	if Engine.is_editor_hint():
		return
	_player = get_tree().get_first_node_in_group("player") as Node2D
	if is_instance_valid(_player):
		_turn_to(_player)
	if autostart:
		start()


func _draw() -> void:
	if walking_time == 0 or walking_range == 0:
		return
	if Engine.is_editor_hint() or get_tree().is_debugging_collisions_hint():
		draw_circle(_initial_position - position, walking_range, Color(0.0, 1.0, 1.0, 0.3))
		draw_circle(
			_initial_position - position,
			walking_range * WALK_TARGET_SKIP_RANGE,
			Color(0.0, 0.0, 0.0, 0.3),
		)
		if get_tree().is_debugging_collisions_hint():
			## Only when playing with collision shapes visible, draw a dot for the target position:
			draw_circle(_target_position - position, 10., Color(1.0, 0.0, 0.0, 0.7))


func _get_state() -> State:
	if _is_defeated:
		return State.DEFEATED
	if _is_attacking:
		return State.ATTACKING
	if is_zero_approx(walking_time) or is_zero_approx(walking_range):
		return State.IDLE
	if timer.is_stopped() or timer.paused:
		return State.IDLE
	var walk_start_time: float
	var walk_end_time: float
	if walking_time > timer.wait_time:
		walk_start_time = 0.0
		walk_end_time = timer.wait_time
	else:
		walk_start_time = (timer.wait_time - walking_time) / 2
		walk_end_time = walk_start_time + walking_time
	if walk_end_time < timer.time_left or timer.time_left < walk_start_time:
		return State.IDLE
	return State.WALKING


func _get_velocity() -> Vector2:
	var delta: Vector2 = _target_position - position
	if delta.is_zero_approx():
		return Vector2.ZERO
	return position.direction_to(_target_position) * min(delta.length(), walking_speed)


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_prepare_next_throw()
	var state: State = _get_state()
	match state:
		State.ATTACKING, State.DEFEATED:
			return
		State.IDLE:
			if animated_sprite_2d.animation not in [&"attack anticipation", &"attack once"]:
				animation_player.play("idle")
			return
		State.WALKING:
			velocity = _get_velocity()
			move_and_slide()
			if get_tree().is_debugging_collisions_hint():
				# Update the debug shapes when the position changes:
				queue_redraw()
			if not velocity.is_zero_approx():
				animated_sprite_2d.play(&"walk")


func _set_target_position() -> void:
	var current_angle := _initial_position.angle_to_point(position)
	var start_angle := current_angle + WALK_TARGET_SKIP_ANGLE / 2.
	var end_angle := 2 * PI - current_angle - WALK_TARGET_SKIP_ANGLE / 2.
	_target_position = (
		_initial_position
		+ (
			Vector2.LEFT.rotated(randf_range(start_angle, end_angle))
			* walking_range * randf_range(WALK_TARGET_SKIP_RANGE, 1.0)
		)
	)


## The timer ticks when the enemy throws, so the throws are [member throwing_period] apart
## from the first one.
func _on_timeout() -> void:
	if not is_instance_valid(_player):
		return
	if not _is_anticipating():
		# Throwing again while "attack once" plays, without the anticipation.
		_attack_sound.play()
	_throw()


## Start the anticipation before the next tick, so it ends when the enemy throws. If
## "attack once" still plays then, the period is shorter than the whole attack: skip the
## anticipation, and throw again on the tick.
func _prepare_next_throw() -> void:
	if not _has_started or _is_defeated or _is_next_throw_prepared or timer.is_stopped():
		return
	if timer.time_left > _get_anticipation_length():
		return
	_is_next_throw_prepared = true
	if _is_throwing():
		return
	_start_anticipation()


## Start an attack with the "attack anticipation" sprite animation.
func _start_anticipation() -> void:
	if not is_instance_valid(_player):
		return
	_is_attacking = true
	_turn_to(_player)
	# The idle animation keys the sprite animation, so stop it. Keep the state, or
	# stopping would apply the idle animation to the sprite once more.
	animation_player.stop(true)
	_attack_sound.play()
	_play_attack_animation(&"attack anticipation")


## Turn around to face [param target], like when throwing at it.
func _turn_to(target: Node2D) -> void:
	var direction := projectile_marker.global_position.direction_to(target.global_position)
	scale.x = 1 if direction.x < 0 else -1


## How long the "attack anticipation" sprite animation lasts, once, in seconds.
func _get_anticipation_length() -> float:
	var frames := animated_sprite_2d.sprite_frames
	if not frames or not frames.has_animation(&"attack anticipation"):
		return 0.0
	var speed := frames.get_animation_speed(&"attack anticipation") * animated_sprite_2d.speed_scale
	if is_zero_approx(speed):
		return 0.0
	var length := 0.0
	for index in frames.get_frame_count(&"attack anticipation"):
		length += frames.get_frame_duration(&"attack anticipation", index)
	return length / speed


func _is_anticipating() -> bool:
	return animated_sprite_2d.animation == &"attack anticipation"


func _is_throwing() -> bool:
	return animated_sprite_2d.animation == &"attack once" and animated_sprite_2d.is_playing()


## Throw, and play "attack once" from its first frame. The first throw starts the timer.
func _throw() -> void:
	if _is_defeated:
		return
	_is_attacking = true
	_is_next_throw_prepared = false
	animation_player.stop(true)
	_play_attack_animation(&"attack once")
	animated_sprite_2d.set_frame_and_progress(0, 0.0)
	shoot_projectile()
	if timer.is_stopped():
		timer.start()


## Play [param animation_name] of the sprite, or go on with the attack right away if it has
## no frames, because then the sprite never finishes it.
func _play_attack_animation(animation_name: StringName) -> void:
	var frames := animated_sprite_2d.sprite_frames
	if frames.has_animation(animation_name) and frames.get_frame_count(animation_name) > 0:
		animated_sprite_2d.play(animation_name)
	else:
		_on_attack_animation_ended(animation_name)


## Go on with the attack when the sprite finishes [param animation_name]. After the first
## anticipation, throw. After the next ones, wait for the tick of the timer to throw, holding
## the last frame. After "attack once", go back to idle.
func _on_attack_animation_ended(animation_name: StringName) -> void:
	if _is_defeated:
		return
	match animation_name:
		&"attack anticipation":
			if timer.is_stopped():
				_throw()
			else:
				animated_sprite_2d.pause()
		&"attack once":
			animation_player.play(&"idle")


func _on_sprite_animation_finished() -> void:
	_on_attack_animation_ended(animated_sprite_2d.animation)


func _on_sprite_animation_looped() -> void:
	# Some StoryQuests made the attack animations loop. Go on after the first time.
	if animated_sprite_2d.animation in [&"attack anticipation", &"attack once"]:
		_on_attack_animation_ended(animated_sprite_2d.animation)


func shoot_projectile() -> void:
	if not allowed_labels:
		_is_attacking = false
		return

	if shoot_projectile_at(_player):
		_set_target_position()
		_is_attacking = false


func shoot_projectile_at(target: Node2D) -> bool:
	if not is_instance_valid(target):
		return false

	var target_label: String = allowed_labels.pick_random()
	var projectile := _spawn_projectile(target_label)
	if projectile == null:
		return false

	projectile.direction = projectile_marker.global_position.direction_to(target.global_position)
	projectile.global_position = projectile_marker.global_position + projectile.direction * distance
	scale.x = 1 if projectile.direction.x < 0 else -1

	if projectile_follows_player:
		projectile.node_to_follow = target

	projectile.speed = projectile_speed
	projectile.duration = projectile_duration

	get_tree().current_scene.add_child(projectile)
	return true


func _spawn_projectile(target_label: String) -> Projectile:
	var scene: PackedScene = self.projectile_scene_for_label.get(target_label, projectile_scene)
	if scene == null:
		push_warning(self, " has null projectile scene for label ", target_label)
		return null

	var projectile: Projectile = scene.instantiate()

	projectile.label = target_label
	if projectile.label in color_per_label:
		projectile.color = color_per_label[projectile.label]

	return projectile


func _on_got_hit(body: Node2D) -> void:
	if body is Projectile and not body.can_hit_enemy and not _is_defeated:
		return
	body.queue_free()
	animation_player.play(&"got hit")


## Start attacking and/or walking. The enemy will be idle until this is called.
## See [member autostart].
func start() -> void:
	if _has_started:
		return
	_has_started = true
	if not is_node_ready():
		await ready
	timer.wait_time = throwing_period
	timer.timeout.connect(_on_timeout)
	hit_box.body_entered.connect(_on_got_hit)
	animated_sprite_2d.animation_finished.connect(_on_sprite_animation_finished)
	animated_sprite_2d.animation_looped.connect(_on_sprite_animation_looped)
	if odd_shoot:
		await get_tree().create_timer(throwing_period / 2).timeout
	# Attack immediately. The first throw starts the timer.
	_start_anticipation()
	_initial_position = position
	_set_target_position()


## Play a remove animation and then remove the enemy from the scene.
func remove() -> void:
	timer.stop()
	_is_defeated = true
	animation_player.play(&"defeated")
	await animation_player.animation_finished
	queue_free()


func _set_idle_sound_stream(new_value: AudioStream) -> void:
	idle_sound_stream = new_value
	if not is_node_ready():
		await ready
	_idle_sound.stream = new_value


func _set_attack_sound_stream(new_value: AudioStream) -> void:
	attack_sound_stream = new_value
	if not is_node_ready():
		await ready
	_attack_sound.stream = new_value
