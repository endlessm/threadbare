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
## It throws with its [member throw_behavior]. In a fill-matching game, [FillGameLogic] gives
## each projectile the label and color of a barrel. A script can do the same with the signals
## of [member throw_behavior].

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

## The sprite animations of the attack, which the enemy plays itself.
const ATTACK_ANIMATIONS: Array[StringName] = [&"attack anticipation", &"attack once"]

const DEFAULT_SPRITE_FRAME: SpriteFrames = preload("uid://deosvk5k4su5f")

## The projectile will be instantiated at this distance from the [ThrowProjectileBehavior] node,
## in the direction of the player.
@export_range(0., 100., 1., "or_greater", "suffix:m") var distance: float = 20.0:
	set(new_value):
		distance = new_value
		_setup_throw_behavior()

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

## Whether the enemy starts attacking and walking automatically. If false, make sure
## to call [method start].
@export var autostart: bool = false

@export_group("Walking", "walking")

## If this is not zero, the enemy walks this amount of time between throws, with its
## [ErraticWalkBehavior]. If it is bigger than [member throwing_period], the enemy walks all
## the time. Change the speed and the turns in the [ErraticWalkBehavior], and limit where the
## enemy walks with walls or bodies in the npcs_limit physics layer.
@export_range(0., 10., 0.1, "or_greater", "suffix:s") var walking_time: float = 0.0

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
@export var projectile_scene: PackedScene:
	set(new_value):
		projectile_scene = new_value
		update_configuration_warnings()
		_setup_throw_behavior()

## The speed, duration and other properties of each projectile thrown. With
## [member ProjectileProperties.follows_target], the projectile follows the player. If it's not
## set, the projectiles keep the [member Projectile.properties] of their scene.
@export var projectile_properties: ProjectileProperties:
	set(new_value):
		projectile_properties = new_value
		_setup_throw_behavior()

var _player: Node2D
var _is_attacking: bool
var _is_defeated: bool
var _has_started: bool = false

## Whether the enemy already decided how to get to the next throw: with the anticipation, or
## throwing again while "attack once" plays.
var _is_next_throw_prepared: bool = false

@onready var timer: Timer = %Timer
@onready var throw_behavior: ThrowProjectileBehavior = %ThrowProjectileBehavior
@onready var walk_behavior: ErraticWalkBehavior = get_node_or_null("%ErraticWalkBehavior")
@onready var hit_box: Area2D = %HitBox
@onready var animated_sprite_2d: AnimatedSprite2D = %AnimatedSprite2D
@onready var sprite_behavior: CharacterSpriteBehavior = %CharacterSpriteBehavior
@onready var got_hit_animation: AnimationPlayer = %GotHitAnimation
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
	var was_playing := animated_sprite_2d.is_playing()
	animated_sprite_2d.sprite_frames = new_sprite_frames
	if was_playing:
		animated_sprite_2d.play()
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
	if not projectile_scene:
		warnings.append("projectile_scene must be set")
	return warnings


func _ready() -> void:
	_set_sprite_frames(sprite_frames)
	if Engine.is_editor_hint():
		return
	_setup_throw_behavior()
	animated_sprite_2d.animation_changed.connect(_play_idle_sound)
	animated_sprite_2d.animation_looped.connect(_play_idle_sound)
	if animated_sprite_2d.is_playing():
		_play_idle_sound()
	if walk_behavior:
		walk_behavior.set_physics_process(false)
	_player = get_tree().get_first_node_in_group("player") as Node2D
	if is_instance_valid(_player):
		_turn_to(_player)
	if autostart:
		start()


func _get_state() -> State:
	if _is_defeated:
		return State.DEFEATED
	if _is_attacking:
		return State.ATTACKING
	if not walk_behavior or is_zero_approx(walking_time):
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


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_prepare_next_throw()
	var state: State = _get_state()
	_set_walking(state == State.WALKING)
	# The attack animations go on after the throw, so wait for them to end.
	var is_attack_playing := animated_sprite_2d.animation in ATTACK_ANIMATIONS
	_set_sprite_behavior_enabled(state in [State.IDLE, State.WALKING] and not is_attack_playing)
	# Face where it walks, unless it walks mostly up or down.
	if state == State.WALKING and absf(velocity.x) > velocity.length() * 0.2:
		_face(velocity.x)


## Let the [CharacterSpriteBehavior] play the idle and walk sprite animations, or stop it so
## the attack and defeated animations can play.
func _set_sprite_behavior_enabled(enabled: bool) -> void:
	sprite_behavior.process_mode = (
		ProcessMode.PROCESS_MODE_INHERIT if enabled else ProcessMode.PROCESS_MODE_DISABLED
	)


## Play the idle sound on the first frame of the idle sprite animation, each time it starts
## or loops, so it keeps in step with the frames.
func _play_idle_sound() -> void:
	if animated_sprite_2d.animation == &"idle" and not _is_defeated:
		_idle_sound.play()


## Let the [ErraticWalkBehavior] move the enemy only while walking.
func _set_walking(walking: bool) -> void:
	if not walk_behavior or walk_behavior.is_physics_processing() == walking:
		return
	walk_behavior.set_physics_process(walking)
	if not walking:
		velocity = Vector2.ZERO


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
	_set_sprite_behavior_enabled(false)
	_attack_sound.play()
	_play_attack_animation(&"attack anticipation")


## Turn around to face [param target], like when throwing at it.
func _turn_to(target: Node2D) -> void:
	_face(throw_behavior.global_position.direction_to(target.global_position).x)


## Face left if [param direction_x] is negative, or right if not. The art faces right, so
## facing left keeps the scale.
func _face(direction_x: float) -> void:
	# Set the whole transform. Walking moves the body with its global transform, which turns a
	# negative scale.x into a rotation of 180 degrees, so setting scale.x alone would undo it.
	var flip := 1.0 if direction_x < 0 else -1.0
	transform = Transform2D(0.0, Vector2(flip, 1.0), 0.0, position)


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
	_set_sprite_behavior_enabled(false)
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
			# Leave the attack animations, so the CharacterSpriteBehavior takes over.
			animated_sprite_2d.play(&"idle" if velocity.is_zero_approx() else &"walk")


func _on_sprite_animation_finished() -> void:
	_on_attack_animation_ended(animated_sprite_2d.animation)


func _on_sprite_animation_looped() -> void:
	# Some StoryQuests made the attack animations loop. Go on after the first time.
	if animated_sprite_2d.animation in ATTACK_ANIMATIONS:
		_on_attack_animation_ended(animated_sprite_2d.animation)


func shoot_projectile() -> void:
	if shoot_projectile_at(_player):
		_is_attacking = false


func shoot_projectile_at(target: Node2D) -> bool:
	if not is_instance_valid(target):
		return false
	# Turn before throwing, so the projectile comes out of the hand on the side of the target.
	_turn_to(target)
	return throw_behavior.throw_at(target) != null


## Pass the projectile properties of this enemy to its [ThrowProjectileBehavior]. Called when
## ready and when they change. Not in the editor, where the scene would save them on the behavior.
func _setup_throw_behavior() -> void:
	if not is_node_ready() or Engine.is_editor_hint():
		return
	throw_behavior.projectile_scene = projectile_scene
	throw_behavior.distance = distance
	throw_behavior.projectile_properties = projectile_properties


func _on_got_hit(body: Node2D) -> void:
	if body is Projectile and not body.can_hit_enemy and not _is_defeated:
		return
	body.queue_free()
	got_hit_animation.play(&"got hit")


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


## Play the "defeated" sprite animation and then remove the enemy from the scene.
func remove() -> void:
	timer.stop()
	_is_defeated = true
	_set_sprite_behavior_enabled(false)
	await _play_defeated_animation()
	queue_free()


## Play the "defeated" sprite animation once, and return when it ends. Return right away if
## it has no frames or no speed, because then it never ends.
func _play_defeated_animation() -> void:
	var frames := animated_sprite_2d.sprite_frames
	if not frames or not frames.has_animation(&"defeated"):
		return
	if (
		frames.get_frame_count(&"defeated") == 0
		or is_zero_approx(frames.get_animation_speed(&"defeated"))
	):
		return
	animated_sprite_2d.play(&"defeated")
	# A looping animation never finishes, so end it after the first time.
	if frames.get_animation_loop(&"defeated"):
		await animated_sprite_2d.animation_looped
	else:
		await animated_sprite_2d.animation_finished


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
