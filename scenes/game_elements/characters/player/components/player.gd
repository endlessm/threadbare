# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
@tool
class_name Player
extends CharacterBody2D

signal mode_changed(mode: Mode)

## The possible player states.
enum Mode {
	## Player is reacting to user input.
	USER_CONTROLLED,
	## Player is being controlled by other means: interacting,
	## pulling the grappling hook, being put on rails, etc.
	SYSTEM_CONTROLLED,
	## Player can't be controlled anymore.
	DEFEATED,
}

## The animations which must be provided by [member sprite_frames], each with the corresponding
## number of frames.
const REQUIRED_ANIMATION_FRAMES: Dictionary[StringName, int] = {
	&"idle": 10,
	&"walk": 6,
	&"attack_01": 4,
	&"attack_02": 4,
	&"defeated": 11,
}

## Optional animations which, if provided by [member sprite_frames], must have the corresponding
## number of frames.
const OPTIONAL_ANIMATION_FRAMES: Dictionary[StringName, int] = { &"run": 6 }

const DEFAULT_SPRITE_FRAME: SpriteFrames = preload("uid://vwf8e1v8brdp")
const DEFAULT_PLAYER_NAME := "Player Name"

## The character's name. This is used to highlight when the player's character
## is speaking during dialogue.
@export var player_name: String = DEFAULT_PLAYER_NAME

## The current player state.
@export var mode: Mode = Mode.USER_CONTROLLED:
	set = _set_mode

## Parameters controlling the speed at which this player walks. If unset, the default values of
## [CharacterSpeeds] are used.
@export var speeds: CharacterSpeeds:
	set = _set_speeds

## The character speed when aiming with the grappling hook.
@export_range(10, 100000, 10) var aiming_speed: float = 100.0

## The SpriteFrames must have specific animations with a certain amount of frames.
## See [constant REQUIRED_ANIMATION_FRAMES] and [constant OPTIONAL_ANIMATION_FRAMES].
@export var sprite_frames: SpriteFrames = DEFAULT_SPRITE_FRAME:
	set = _set_sprite_frames

@export_group("Sounds")
## Sound that plays for each step during the walk animation
@export var walk_sound_stream: AudioStream = preload("uid://cx6jv2cflrmqu"):
	set = _set_walk_sound_stream

var _initial_speeds: CharacterSpeeds

var _system_controllers: Array[Node] = []

@onready var input_walk_behavior: InputWalkBehavior = %InputWalkBehavior
@onready var player_interaction: PlayerInteraction = %PlayerInteraction
@onready var player_repel: PlayerRepel = %PlayerRepel
@onready var player_hum: PlayerHum = %PlayerHum
@onready var player_slowdown_projectiles: PlayerSlowdownProjectiles = %PlayerSlowdownProjectiles
@onready var player_detect_barrels: PlayerDetectBarrels = %PlayerDetectBarrels
@onready var player_hook: PlayerHook = %PlayerHook
@onready var player_sprite: AnimatedSprite2D = %PlayerSprite
@onready var player_dust_particles: GPUParticles2D = %PlayerDustParticles
@onready var stuck_shaker: Shaker = %StuckShaker
@onready var stuck_timer: Timer = %StuckTimer
@onready var _walk_sound: AudioStreamPlayer2D = %WalkSound


func _set_mode(new_mode: Mode) -> void:
	var previous_mode: Mode = mode
	mode = new_mode
	if Engine.is_editor_hint() or not is_node_ready():
		return
	match mode:
		Mode.USER_CONTROLLED:
			_toggle_player_behavior(input_walk_behavior, true)
			_toggle_player_behavior(player_interaction, true)
			_toggle_abilities()
		Mode.SYSTEM_CONTROLLED:
			_toggle_player_behavior(input_walk_behavior, false)
			_toggle_player_behavior(player_interaction, true)
			_toggle_abilities()
		Mode.DEFEATED:
			_toggle_player_behavior(input_walk_behavior, false)
			_toggle_player_behavior(player_interaction, false)
			_toggle_player_behavior(player_repel, false)
			_toggle_player_behavior(player_hum, false)
			_toggle_player_behavior(player_slowdown_projectiles, false)
			_toggle_player_behavior(player_detect_barrels, false)
			_toggle_player_behavior(player_hook, false)

	if mode != previous_mode:
		mode_changed.emit(mode)


func _set_sprite_frames(new_sprite_frames: SpriteFrames) -> void:
	sprite_frames = new_sprite_frames
	if not is_node_ready():
		return
	if new_sprite_frames == null:
		new_sprite_frames = DEFAULT_SPRITE_FRAME
	player_sprite.sprite_frames = new_sprite_frames
	update_configuration_warnings()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_EDITOR_PRE_SAVE:
			# Save the abilities hidden, even if made visible while editing, so each player in
			# a level doesn't show all of them in the editor. When the game runs, they are shown
			# or hidden from the abilities of the player.
			if not is_node_ready():
				return
			for ability: Node2D in [
				player_repel,
				player_hum,
				player_slowdown_projectiles,
				player_detect_barrels,
				player_hook,
			]:
				ability.visible = false


func _toggle_player_behavior(behavior_node: Node2D, is_active: bool) -> void:
	behavior_node.visible = is_active
	behavior_node.process_mode = (
		ProcessMode.PROCESS_MODE_INHERIT if is_active else ProcessMode.PROCESS_MODE_DISABLED
	)


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray

	for animation: StringName in REQUIRED_ANIMATION_FRAMES:
		if not sprite_frames.has_animation(animation):
			warnings.append("sprite_frames is missing the following animation: %s" % animation)

	var animations: Dictionary[StringName, int] = REQUIRED_ANIMATION_FRAMES.merged(
		OPTIONAL_ANIMATION_FRAMES
	)
	for animation: StringName in animations:
		if not sprite_frames.has_animation(animation):
			continue

		var count := sprite_frames.get_frame_count(animation)
		var expected_count := animations[animation]

		if count != expected_count:
			warnings.append(
				(
					"sprite_frames animation %s has %d frames, but should have %d"
					% [animation, count, expected_count]
				)
			)

	return warnings


func _ready() -> void:
	_set_speeds(speeds)
	_set_mode(mode)
	_set_sprite_frames(sprite_frames)

	if Engine.is_editor_hint():
		return

	input_walk_behavior.stuck_changed.connect(_on_input_walk_behavior_stuck_changed)
	stuck_timer.timeout.connect(defeat)

	GameState.player.abilities_changed.connect(_on_abilities_changed)
	GameState.player_changed.connect(_on_player_state_changed)


func _on_player_state_changed(old: PlayerState, new: PlayerState) -> void:
	old.abilities_changed.disconnect(_on_abilities_changed)
	new.abilities_changed.connect(_on_abilities_changed)
	_on_abilities_changed()


func _on_input_walk_behavior_stuck_changed(is_stuck: bool) -> void:
	if is_stuck:
		stuck_shaker.shake()
		stuck_timer.start()
	else:
		stuck_timer.stop()


func _set_speeds(new_speeds: CharacterSpeeds) -> void:
	speeds = new_speeds
	_initial_speeds = new_speeds.duplicate()
	if not is_node_ready():
		return
	input_walk_behavior.speeds = speeds


func teleport_to(
	tele_position: Vector2,
	smooth_camera: bool = false,
	look_side: Enums.LookAtSide = Enums.LookAtSide.UNSPECIFIED,
) -> void:
	var camera: Camera2D = get_viewport().get_camera_2d()

	if is_instance_valid(camera):
		var smoothing_was_enabled: bool = camera.position_smoothing_enabled
		camera.position_smoothing_enabled = smooth_camera
		global_position = tele_position
		%PlayerSprite.look_at_side(look_side)
		await get_tree().process_frame
		camera.position_smoothing_enabled = smoothing_was_enabled
	else:
		global_position = tele_position


func _set_walk_sound_stream(new_value: AudioStream) -> void:
	walk_sound_stream = new_value
	if not is_node_ready():
		await ready
	_walk_sound.stream = walk_sound_stream


## Sets the player's [member mode] to [constant DEFEATED], if it is
## not already. Handles respawn logic based on remaining lives.
## [br][br]
## If [param falling] is [code]true[/code], scale the player to zero, as if they
## are falling into the screen as they unravel.
func defeat(falling: bool = false) -> void:
	# Prevent multiple defeat calls
	if mode == Player.Mode.DEFEATED:
		return

	mode = Player.Mode.DEFEATED

	# Stop moving the player.
	velocity = Vector2.ZERO

	player_dust_particles.emitting = false

	GameState.player.decrement_lives()

	if falling:
		var tween := create_tween()
		tween.tween_property(self, "scale", Vector2.ZERO, 2.0)

	await get_tree().create_timer(2.0).timeout

	# Check if player has lives remaining
	if GameState.player.lives > 0:
		# Still have lives - reload current scene/checkpoint
		SceneSwitcher.reload_with_transition()
	else:
		# Game over - restart from challenge start
		_handle_game_over()


func take_control(controlled_by: Node) -> void:
	_system_controllers.append(controlled_by)
	mode = Mode.SYSTEM_CONTROLLED


func return_control(controlled_by: Node) -> void:
	_system_controllers.erase(controlled_by)
	if not _system_controllers:
		mode = Mode.USER_CONTROLLED


func _toggle_abilities() -> void:
	var can_repel := GameState.player.has_ability(Enums.PlayerAbilities.ABILITY_A)
	var can_hum := can_repel and GameState.player.has_ability(
			Enums.PlayerAbilities.ABILITY_A_MODIFIER_1
		)
	# Works with either repel or hum.
	var can_slowdown_projectiles := can_repel and GameState.player.has_ability(
			Enums.PlayerAbilities.ABILITY_A_MODIFIER_2
		)
	# Only with repel: the hum is a slow wave, so detecting barrels wouldn't be useful with it.
	var can_detect_barrels := (
		can_repel and not can_hum
		and GameState.player.has_ability(Enums.PlayerAbilities.ABILITY_A_MODIFIER_3)
	)
	var can_grapple := GameState.player.has_ability(Enums.PlayerAbilities.ABILITY_B)
	_toggle_player_behavior(player_repel, can_repel and not can_hum)
	_toggle_player_behavior(player_hum, can_hum)
	_toggle_player_behavior(player_slowdown_projectiles, can_slowdown_projectiles)
	_toggle_player_behavior(player_detect_barrels, can_detect_barrels)
	_toggle_player_behavior(player_hook, can_grapple)
	if can_grapple:
		var has_longer_hook := GameState.player.has_ability(
			Enums.PlayerAbilities.ABILITY_B_MODIFIER_1
		)
		player_hook.string_throw_length = 400.0 if has_longer_hook else 200.0
		player_hook.string_max_length = 450.0 if has_longer_hook else 250.0


func _on_abilities_changed() -> void:
	if mode != Mode.DEFEATED:
		_toggle_abilities()


## Handles game over logic: restarts from the beginning of the current challenge,
## with lives reset.
func _handle_game_over() -> void:
	GameState.player.reset_lives()

	# Get the start of the current challenge
	var challenge_start_scene: String
	if GameState.quest:
		challenge_start_scene = GameState.quest.challenge_start_scene

	if challenge_start_scene.is_empty():
		# Fallback: reload current scene if no challenge start is defined
		# Clear spawn point to start from the beginning of the current scene
		GameState.scene.spawn_point = ^""
		SceneSwitcher.reload_with_transition()
	else:
		# Restart from the challenge start scene
		SceneSwitcher.change_to_file_with_transition(
			challenge_start_scene,
			^"",
			Transition.Effect.FADE,
			Transition.Effect.FADE,
		)


func _on_player_hook_aiming_changed(is_aiming: bool) -> void:
	input_walk_behavior.speeds.walk_speed = (
		aiming_speed if is_aiming else _initial_speeds.walk_speed
	)
	input_walk_behavior.speeds.run_speed = aiming_speed if is_aiming else _initial_speeds.run_speed
