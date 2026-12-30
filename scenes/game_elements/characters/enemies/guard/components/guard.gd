# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
@tool
class_name Guard extends CharacterBody2D
## Enemy type that patrols and raises an alert if the player is detected.
##
## The [member detection_area] tells when the player is seen, lost and detected. With that, the
## guard decides its [enum State], and each state enables one behavior to do the walking, or none:
## the [member patrol_behavior] while nothing happens, the [member investigate_behavior] when it
## loses sight of the player, and the [member return_behavior] to go back to patrol. To make a
## guard that patrols in another way, for example with an [ErraticWalkBehavior], add that behavior
## as a child of the guard and set it as the [member patrol_behavior].

## Emitted when the player is detected.
## [br][br]
## As the name suggests, this is typically a [Player], but may be some
## other [PhysicsBody2D] (or even a [TileMapLayer]) that is in the
## collision layer(s) detected by the guard's detection areas' [member
## Area2D.collision_mask].
signal player_detected(player: Node2D)

enum State {
	## Walking with the [member Guard.patrol_behavior].
	PATROLLING,
	## Standing still for a while at a patrol point, where it got stuck, or where it last saw the
	## player. If the player is in sight, it stays until losing sight of the player.
	WAITING,
	## Player was detected.
	ALERTED,
	## Player was in sight, going to the last point where the player was seen.
	INVESTIGATING,
	## Lost track of player, walking back to where it was patrolling.
	RETURNING,
}

## The side to which the guard turns its light when turning around.
enum TurnAroundSide {
	## Always clockwise, so the light goes through both sides of the path.
	CLOCKWISE,
	## Always counterclockwise, so the light goes through both sides of the path.
	COUNTERCLOCKWISE,
	## Through the left of the path, as seen when walking from its first point to its last one.
	## The right side is safe for the player.
	LEFT_OF_PATH,
	## Through the right of the path, as seen when walking from its first point to its last one.
	## The left side is safe for the player.
	RIGHT_OF_PATH,
}

const DEFAULT_SPRITE_FRAMES = preload("uid://deosvk5k4su5f")

@export_category("Appearance")
@export var sprite_frames: SpriteFrames = DEFAULT_SPRITE_FRAMES:
	set = _set_sprite_frames
@export_category("Sounds")
## Sound played when the guard sees the player, and when its [enum State] enters ALERTED.
@export var alerted_sound_stream: AudioStream:
	set = _set_alerted_sound_stream
## Sound played when a guard's moving from one point to the next.
@export var footsteps_sound_stream: AudioStream:
	set = _set_footsteps_sound_stream
## Sound played continuously.
@export var idle_sound_stream: AudioStream:
	set = _set_idle_sound_stream
## Sound played in bursts after the guard entered [enum State] ALERTED.
@export var alert_others_sound_stream: AudioStream:
	set = _set_alert_other_sound_stream

@export_category("Behaviors")
## The behavior that walks the guard while patrolling. It can be any walk behavior that is a child
## of the guard. Without one, the guard stands still.
@export var patrol_behavior: BaseCharacterBehavior
## The behavior that walks the guard to where it last saw the player. Without one, the guard keeps
## patrolling when it loses sight of the player.
@export var investigate_behavior: FollowWalkBehavior
## The behavior that walks the guard back to where it was before investigating, through the same
## places. Without one, the guard patrols from where it is.
@export var return_behavior: PathWalkBehavior

@export_category("Patrol")
@warning_ignore("unused_private_class_variable")
@export_tool_button("Add/Edit Patrol Path") var _edit_patrol_path: Callable = edit_patrol_path
## The path the guard follows while patrolling, if the [member patrol_behavior] is a
## [PathWalkBehavior]. Other behaviors have their own properties.
## [br][br]
## A [PathWalkBehavior] can also have its own path and speeds. They are used if this is not set.
@export var patrol_path: Path2D:
	set(new_value):
		patrol_path = new_value
		_setup_walk_behaviors()

## The wait time at each patrol point, and at the point where the player was last seen. The patrol
## points are the pointy parts of the path and its endings.
@export_range(0, 5, 0.1, "or_greater", "suffix:s") var wait_time: float = 1.0:
	set(new_value):
		wait_time = new_value
		_setup_walk_behaviors()

## The speed at which the guard moves, if the [member patrol_behavior] follows the
## [member patrol_path]. Other behaviors have their own speeds.
@export_range(20, 300, 5, "or_greater", "or_less", "suffix:m/s") var move_speed: float = 100.0:
	set(new_value):
		move_speed = new_value
		_setup_walk_behaviors()

## The side to which the guard turns its light when turning around, for example at the endings of
## the path. The sides of the path only make sense for a [PathWalkBehavior] that goes back and
## forth.
@export var turn_around_side: TurnAroundSide = TurnAroundSide.CLOCKWISE:
	set(new_value):
		turn_around_side = new_value
		_update_turn_around_side()

@export_category("Player Detection")
## Whether the player is instantly detected upon being seen.
@export var player_instantly_detected_on_sight: bool = false:
	set(new_value):
		player_instantly_detected_on_sight = new_value
		_setup_detection_area()

## Time required to detect the player.
@export_range(0.1, 5, 0.1, "or_greater", "suffix:s") var time_to_detect_player: float = 1.0:
	set(new_value):
		time_to_detect_player = new_value
		_setup_detection_area()

## Scale factor for the detection area.
@export_range(0.1, 5, 0.1, "or_greater", "or_less") var detection_area_scale: float = 1.0:
	set = _set_detection_area_scale

@export_category("Debug")
## Show the current [member state] in a label.
@export var show_debug_info: bool = false:
	set = _set_show_debug_info

## Last position in which the player was seen. It can change while the guard investigates.
var last_seen_position: Vector2:
	set(new_value):
		last_seen_position = new_value
		if is_node_ready():
			_last_seen_marker.global_position = last_seen_position
## Current state of the guard.
var state: State = State.PATROLLING:
	set = _set_state

# The positions from which the guard started to investigate. It walks back through all of them,
# because it can start to investigate again before returning.
var _breadcrumbs: Array[Vector2] = []

# The speeds of the behaviors, from [member move_speed].
var _speeds: CharacterSpeeds = CharacterSpeeds.new()

## Area that represents the sight of the guard. It tells when the player is seen, lost and detected.
@onready var detection_area: DetectionArea = %DetectionArea
## Label that shows the current [member state], if [member show_debug_info] is on.
@onready var debug_info: Label = %DebugInfo

@onready var animated_sprite_2d: AnimatedSprite2D = %AnimatedSprite2D
@onready var _sprite_behavior: CharacterSpriteBehavior = %CharacterSpriteBehavior
@onready var _alert_sound: AudioStreamPlayer = %AlertSound
@onready var _foot_sound: AudioStreamPlayer2D = %FootSound
@onready var _fire_sound: AudioStreamPlayer2D = %FireSound
@onready var _torch_hit_sound: AudioStreamPlayer2D = %TorchHitSound
@onready var _light: PointLight2D = %Light
@onready var _wait_timer: Timer = %WaitTimer
@onready var _rotate_behavior: RotateToVelocityBehavior = %RotateToVelocityBehavior
@onready var _last_seen_marker: Marker2D = %LastSeenMarker
@onready var _return_path: Path2D = %ReturnPath


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray

	if not sprite_frames:
		warnings.push_back("sprite_frames must be set.")

	for required_animation: StringName in [&"attack", &"idle", &"walk"]:
		if sprite_frames and not sprite_frames.has_animation(required_animation):
			warnings.push_back(
				"sprite_frames is missing the following animation: %s" % required_animation
			)

	return warnings


func _ready() -> void:
	_set_sprite_frames(sprite_frames)
	_set_detection_area_scale(detection_area_scale)
	_set_show_debug_info(show_debug_info)

	if Engine.is_editor_hint():
		_reset()
		return

	if patrol_behavior is PathWalkBehavior:
		var path_walk_behavior := patrol_behavior as PathWalkBehavior
		path_walk_behavior.pointy_path_reached.connect(_wait)
		path_walk_behavior.stuck_changed.connect(_on_patrol_stuck_changed)
		path_walk_behavior.direction_changed.connect(_update_turn_around_side)

	animated_sprite_2d.animation_changed.connect(_play_animation_sound)
	animated_sprite_2d.frame_changed.connect(_play_animation_sound)
	# Setting the sprite frames stops the sprite.
	animated_sprite_2d.play(&"idle")

	_setup_detection_area()
	_update_turn_around_side()
	_setup_walk_behaviors()
	if investigate_behavior:
		investigate_behavior.target_reached_changed.connect(_on_investigate_target_reached_changed)
		investigate_behavior.stuck_changed.connect(_on_investigate_stuck_changed)
	if return_behavior:
		return_behavior.pointy_path_reached.connect(_on_return_pointy_path_reached)
		return_behavior.ending_reached.connect(_on_return_ending_reached)
		return_behavior.stuck_changed.connect(_on_return_stuck_changed)
	_update_behaviors()
	if patrol_behavior is PathWalkBehavior:
		# The guard starts at the first point of the path.
		_wait()


## Return whether the player is in sight, or was since entering the [member detection_area].
func is_detecting_player() -> bool:
	return detection_area.is_detecting


## Pass the detection properties of this guard to its [member detection_area]. Called when ready
## and when they change.
func _setup_detection_area() -> void:
	if not is_node_ready() or Engine.is_editor_hint():
		return
	detection_area.player_instantly_detected_on_sight = player_instantly_detected_on_sight
	detection_area.time_to_detect_player = time_to_detect_player


## Choose the side of the light for the next time that the guard turns around. It changes when the
## guard goes back through the path.
func _update_turn_around_side() -> void:
	if not is_node_ready() or Engine.is_editor_hint():
		return
	var is_going_back := (
		patrol_behavior is PathWalkBehavior
		and (patrol_behavior as PathWalkBehavior).direction == -1
	)
	_rotate_behavior.turns_around_clockwise = (
		turn_around_side == TurnAroundSide.CLOCKWISE
		or (turn_around_side == TurnAroundSide.LEFT_OF_PATH and not is_going_back)
		or (turn_around_side == TurnAroundSide.RIGHT_OF_PATH and is_going_back)
	)


## Pass the patrol properties of this guard to its behaviors. Called when ready and when they
## change. Not in the editor, because the scene would save them on the behaviors.
func _setup_walk_behaviors() -> void:
	if not is_node_ready() or Engine.is_editor_hint():
		return
	_speeds.walk_speed = move_speed
	# A guard that slides along a wall is not stuck.
	_speeds.stuck_speed = move_speed * 0.8
	if patrol_behavior is PathWalkBehavior and patrol_path:
		var path_walk_behavior := patrol_behavior as PathWalkBehavior
		path_walk_behavior.speeds = _speeds
		# Setting the path puts the guard at its beginning.
		if path_walk_behavior.walking_path != patrol_path:
			path_walk_behavior.walking_path = patrol_path
	if investigate_behavior:
		investigate_behavior.speeds = _speeds
		# Two steps. With less, the guard could swing around a point that is next to a wall.
		investigate_behavior.target_reached_distance = (
			2.0 * move_speed / Engine.physics_ticks_per_second
		)
	if return_behavior:
		return_behavior.speeds = _speeds


## Return the behavior that walks the guard in the current state. Without one, it stands still.
func _get_walk_behavior() -> BaseCharacterBehavior:
	match state:
		State.PATROLLING:
			return patrol_behavior
		State.INVESTIGATING:
			return investigate_behavior
		State.RETURNING:
			return return_behavior
	return null


## Let only the walk behavior of the current state move the guard, and let the
## [CharacterSpriteBehavior] play the idle and walk animations unless alerted.
func _update_behaviors() -> void:
	var walk_behavior := _get_walk_behavior()
	for child in get_children():
		if child is BaseCharacterBehavior:
			_set_behavior_enabled(child, child == walk_behavior)
	_set_behavior_enabled(_sprite_behavior, state != State.ALERTED)
	if state in [State.WAITING, State.ALERTED]:
		velocity = Vector2.ZERO


## Stand still for the [member wait_time], or while the player is in sight.
func _wait() -> void:
	if wait_time > 0.0 or is_detecting_player():
		state = State.WAITING
	else:
		_stop_waiting()


## Go back to patrol, or to where the guard was patrolling if it was investigating.
func _stop_waiting() -> void:
	state = State.PATROLLING if _breadcrumbs.is_empty() else State.RETURNING


func _on_patrol_stuck_changed(is_stuck: bool) -> void:
	if is_stuck:
		_wait()


func _on_investigate_target_reached_changed(is_reached: bool) -> void:
	if is_reached and state == State.INVESTIGATING:
		_wait()


func _on_investigate_stuck_changed(is_stuck: bool) -> void:
	if not is_stuck or state != State.INVESTIGATING:
		return
	if is_detecting_player():
		_wait()
	else:
		state = State.RETURNING


## Walk back through the breadcrumbs, in a path that starts where the guard is.
func _return() -> void:
	if not return_behavior:
		_breadcrumbs.clear()
	if _breadcrumbs.is_empty() or global_position.is_equal_approx(_breadcrumbs[0]):
		_on_return_ending_reached()
		return
	var curve := Curve2D.new()
	curve.add_point(global_position)
	for index in range(_breadcrumbs.size() - 1, -1, -1):
		curve.add_point(_breadcrumbs[index])
	_return_path.curve = curve
	return_behavior.walking_path = _return_path


func _on_return_pointy_path_reached() -> void:
	_breadcrumbs.pop_back()
	if is_detecting_player():
		_wait()


func _on_return_ending_reached() -> void:
	if state != State.RETURNING:
		return
	_breadcrumbs.clear()
	# Without a path to patrol, nothing else would stop the guard.
	velocity = Vector2.ZERO
	state = State.PATROLLING


func _on_return_stuck_changed(is_stuck: bool) -> void:
	if is_stuck:
		# Let the behavior finish its step before changing its path.
		_skip_breadcrumb.call_deferred()


## Something blocks the way to the next breadcrumb, so try with the one before.
func _skip_breadcrumb() -> void:
	if state != State.RETURNING:
		return
	_breadcrumbs.pop_back()
	_return()


func _set_behavior_enabled(behavior: Node, enabled: bool) -> void:
	behavior.process_mode = (
		ProcessMode.PROCESS_MODE_INHERIT if enabled else ProcessMode.PROCESS_MODE_DISABLED
	)


func _set_state(new_state: State) -> void:
	if state == new_state:
		return

	if state == State.WAITING:
		_wait_timer.stop()
		if patrol_behavior is PathWalkBehavior:
			# Try again. If the guard is still stuck, it will wait again.
			(patrol_behavior as PathWalkBehavior).is_stuck = false
	elif state == State.RETURNING:
		_return_path.curve = null

	state = new_state
	debug_info.text = State.keys()[state]

	match state:
		State.WAITING:
			if not is_detecting_player():
				_wait_timer.start(wait_time)
		State.ALERTED:
			_play_alert_sound()
			var alerted_sprite_animation := _get_alerted_sprite_animation(
				animated_sprite_2d.sprite_frames
			)
			if alerted_sprite_animation:
				animated_sprite_2d.play(alerted_sprite_animation)
		State.RETURNING:
			_return()

	_update_behaviors()


## Play the sounds that go with the frames of the sprite: two footsteps in each loop of the walk
## animation, or one hit in each loop when alerted.
func _play_animation_sound() -> void:
	var frame := animated_sprite_2d.frame
	if state == State.ALERTED:
		if frame == 0:
			_torch_hit_sound.play()
	elif animated_sprite_2d.animation == &"walk":
		var frame_count := animated_sprite_2d.sprite_frames.get_frame_count(&"walk")
		if frame in [0, roundi(frame_count * 2.0 / 3.0)]:
			_foot_sound.play()


func _play_alert_sound() -> void:
	if not _alert_sound.playing:
		_alert_sound.play()


## Return the animation of [param frames] to play when the guard is alerted: attack, as the
## other enemies. Older StoryQuests named it alerted, which still plays, with a warning in
## the editor. Return an empty name if it has neither.
static func _get_alerted_sprite_animation(frames: SpriteFrames) -> StringName:
	if not frames:
		return &""
	for candidate: StringName in [&"attack", &"alerted"]:
		if frames.has_animation(candidate):
			return candidate
	return &""


## Resets the guard to its initial values and placement on screen so it starts
## patrolling again as if the level just started.
func _reset() -> void:
	velocity = Vector2.ZERO
	if not patrol_behavior is PathWalkBehavior:
		return
	if patrol_path:
		global_position = patrol_path.to_global(patrol_path.curve.get_point_position(0))


## When the scene is saved, resets the Guard's position to the beginning of
## the patrol path.
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_EDITOR_PRE_SAVE:
			_reset()


static func _editor_interface() -> Object:
	# TODO: Workaround for https://github.com/godotengine/godot/issues/91713
	# Referencing [class EditorInterface] in scripts that don't run in the editor
	# fails to load the script with a parse error.
	return Engine.get_singleton("EditorInterface")


## Function used for a tool button that either selects the current patrol_path
## in the editor, or creates a new one
func edit_patrol_path() -> void:
	if not Engine.is_editor_hint():
		return

	var editor_interface := _editor_interface()

	if patrol_path:
		editor_interface.edit_node.call_deferred(patrol_path)
	else:
		var new_patrol_path := Path2D.new()
		new_patrol_path.name = "%s-PatrolPath" % name
		new_patrol_path.curve = Curve2D.new()
		new_patrol_path.curve.add_point(Vector2.ZERO)
		new_patrol_path.curve.add_point(Vector2.RIGHT * 150.0)

		# This also marks the scene as unsaved. Otherwise, playing it wouldn't save the path.
		var undo_redo: Object = editor_interface.get_editor_undo_redo()
		undo_redo.create_action("Add Patrol Path", UndoRedo.MERGE_DISABLE, self)
		undo_redo.add_do_method(get_parent(), &"add_child", new_patrol_path, true)
		undo_redo.add_do_property(new_patrol_path, &"owner", owner)
		undo_redo.add_do_property(new_patrol_path, &"global_position", global_position)
		undo_redo.add_do_property(self, &"patrol_path", new_patrol_path)
		undo_redo.add_do_reference(new_patrol_path)
		undo_redo.add_undo_property(self, &"patrol_path", null)
		undo_redo.add_undo_method(get_parent(), &"remove_child", new_patrol_path)
		undo_redo.commit_action()
		editor_interface.edit_node.call_deferred(new_patrol_path)


func _set_show_debug_info(new_show_debug_info: bool) -> void:
	show_debug_info = new_show_debug_info
	if not is_node_ready():
		return
	debug_info.text = State.keys()[state]
	debug_info.visible = show_debug_info


func _set_sprite_frames(new_sprite_frames: SpriteFrames) -> void:
	sprite_frames = new_sprite_frames
	if not is_node_ready():
		return
	animated_sprite_2d.sprite_frames = sprite_frames
	update_configuration_warnings()


func _set_detection_area_scale(new_detection_area_scale: float) -> void:
	detection_area_scale = new_detection_area_scale
	if not is_node_ready():
		return
	if detection_area:
		detection_area.scale = Vector2.ONE * detection_area_scale
	_light.visible = detection_area_scale > 0.1


func _set_alerted_sound_stream(new_value: AudioStream) -> void:
	alerted_sound_stream = new_value
	if not is_node_ready():
		await ready
	_alert_sound.stream = new_value


func _set_footsteps_sound_stream(new_value: AudioStream) -> void:
	footsteps_sound_stream = new_value
	if not is_node_ready():
		await ready
	_foot_sound.stream = new_value


func _set_idle_sound_stream(new_value: AudioStream) -> void:
	idle_sound_stream = new_value
	if not is_node_ready():
		await ready
	_fire_sound.stream = new_value


func _set_alert_other_sound_stream(new_value: AudioStream) -> void:
	alert_others_sound_stream = new_value
	if not is_node_ready():
		await ready
	_torch_hit_sound.stream = new_value


func _on_wait_timer_timeout() -> void:
	_stop_waiting()


func _on_detection_area_player_seen() -> void:
	_play_alert_sound()
	# If the guard is waiting, it stays looking at the player.
	_wait_timer.stop()


func _on_detection_area_player_lost(last_position: Vector2) -> void:
	if state == State.ALERTED:
		return
	last_seen_position = last_position
	if investigate_behavior:
		# Even if the guard was already investigating, start again from here.
		_breadcrumbs.push_back(global_position)
		investigate_behavior.is_stuck = false
		investigate_behavior.is_target_reached = false
		investigate_behavior.target = _last_seen_marker
		state = State.INVESTIGATING
	elif state == State.WAITING:
		_wait_timer.start(maxf(wait_time, 0.01))


func _on_detection_area_player_detected(player: Node2D) -> void:
	state = State.ALERTED
	# The player can touch the guard from behind.
	var player_side := signi(roundi(player.global_position.x - global_position.x))
	_sprite_behavior.look_at_side(player_side as Enums.LookAtSide)
	player_detected.emit(player)
