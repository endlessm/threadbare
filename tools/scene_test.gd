# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
extends Node2D
## Base script for test scenes that can be played in the editor too.
##
## Extend it with [code]extends "res://tools/scene_test.gd"[/code] and override [method run]. Put
## the things to test in the scene, so they can be seen and changed in the editor, and reach them
## with unique names. Report each check with [method check].
## [br][br]
## Headless, it runs as fast as it can and quits at the end, with exit code 1 if a check failed or
## if it took longer than [member headless_timeout]. Played from the editor (Run Current Scene,
## F6), it pauses the game for [member look_time] seconds after each step so you can look at what
## was checked, shows the results on screen, and stays open at the end. To quit at any
## moment use the pause action, for example with the Escape key, instead of opening the pause menu.
## [br][br]
## When recording with Movie Maker mode (for example with [code]--write-movie[/code]), it plays
## like from the editor, with the pauses, and quits at the end like headless, which ends the
## recording. It also quits with exit code 1 if it takes longer than [member recording_timeout].
## [br][br]
## A test can change the settings, for example with [member Settings.left_handed]. The settings
## file is restored when the test scene leaves the tree, so tests don't change the settings of the
## game.
## [br][br]
## Run the tests with [code]tools/run-tests.py[/code].

## Headless, quit with exit code 1 after this many seconds.
@export var headless_timeout: float = 60.0

## Recording, quit with exit code 1 after this many seconds. Longer, because of the pauses.
@export var recording_timeout: float = 300.0

## Played from the editor or recording, how long to pause after each step.
@export var look_time: float = 1.5

var is_headless: bool = DisplayServer.get_name() == "headless"
var is_recording: bool = not Engine.get_write_movie_path().is_empty()

## Headless or recording, nobody is watching to close the window, so quit at the end.
var quits_at_end: bool = is_headless or is_recording

var _failures: int = 0
var _results_label: Label

## The contents of [constant Settings.SETTINGS_PATH] when the test started, or null if there was
## no such file.
var _saved_settings: Variant = null


func _enter_tree() -> void:
	if FileAccess.file_exists(Settings.SETTINGS_PATH):
		_saved_settings = FileAccess.get_file_as_bytes(Settings.SETTINGS_PATH)


func _exit_tree() -> void:
	_restore_settings()


func _ready() -> void:
	if quits_at_end:
		var time_limit := headless_timeout if is_headless else recording_timeout
		get_tree().create_timer(time_limit).timeout.connect(_on_timeout.bind(time_limit))
	_add_results_label()
	if not is_headless:
		# Unlike _input(), this also works while the game is paused.
		get_window().window_input.connect(_on_window_input)
	# The first frames after loading are long, so the engine runs several physics steps in each,
	# and _process() runs less than expected. Let them pass before testing.
	for _frame in 3:
		await get_tree().process_frame
	# Tests override run() with steps that await.
	@warning_ignore("redundant_await")
	await run()
	report("done, " + ("all passed" if _failures == 0 else "%d failed" % _failures))
	if quits_at_end:
		if is_recording:
			# Keep the results on screen for a moment at the end of the video.
			await get_tree().create_timer(look_time).timeout
		get_tree().quit(1 if _failures > 0 else 0)


## Override with the steps of the test.
func run() -> void:
	pass


## Report a check, as "TEST description: ok" or "TEST description: WRONG", plus the details.
func check(description: String, passed: bool, details: String = "") -> void:
	if not passed:
		_failures += 1
	var line := "%s: %s" % [description, "ok" if passed else "WRONG"]
	if details:
		line += ", " + details
	report(line)


## Print a line starting with TEST, and show it on screen.
func report(text: String) -> void:
	print("TEST ", text)
	_results_label.text += text + "\n"


## Wait for [param count] physics frames, and then a process frame so [method Node._process]
## also sees the result.
func wait_physics_frames(count: int) -> void:
	for _frame in count:
		await get_tree().physics_frame
	await get_tree().process_frame


## The end of a step. Played from the editor or recording, pause the game for [member look_time]
## seconds. The game is paused, so what's on screen is what was checked.
func look() -> void:
	if is_headless:
		return
	get_tree().paused = true
	await get_tree().create_timer(look_time).timeout
	get_tree().paused = false


## Run [param run_case] with each child of [param cases], one at a time, and [method look] after
## each. The other cases are hidden and disabled meanwhile, so their bodies are out of the
## physics space and they don't interfere. The camera, if any, moves to the current case.
## [br][br]
## Lay out the cases side by side in the editor, each around its own origin. You can hide them
## with the eye icon while editing: each case is shown when it runs.
func run_cases(cases: Node, run_case: Callable) -> void:
	var children := cases.get_children()
	for child in children:
		_set_case_active(child, false)
	var camera := get_viewport().get_camera_2d()
	for child in children:
		_set_case_active(child, true)
		if camera and child is Node2D:
			camera.global_position = (child as Node2D).global_position
		report("case " + child.name)
		await run_case.call(child)
		await look()
		_set_case_active(child, false)


## Set the abilities of [member GameState.player] to exactly [param enabled_abilities].
## [br][br]
## Running a scene directly grants [constant GameState.DEBUG_PLAYER_ABILITIES], so set the
## abilities that the test needs instead of relying on those.
func set_abilities(enabled_abilities: Array[Enums.PlayerAbilities]) -> void:
	var bits := 0
	for ability in enabled_abilities:
		bits |= ability
	GameState.player.abilities = bits


func _set_case_active(case_node: Node, active: bool) -> void:
	case_node.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	if case_node is CanvasItem:
		(case_node as CanvasItem).visible = active


func _add_results_label() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 128
	add_child(layer)
	_results_label = Label.new()
	_results_label.position = Vector2(8, 8)
	_results_label.add_theme_font_size_override("font_size", 16)
	# The project theme makes labels dark, for light backgrounds.
	_results_label.add_theme_color_override("font_color", Color.WHITE)
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0, 0, 0, 0.6)
	background.set_content_margin_all(6)
	_results_label.add_theme_stylebox_override("normal", background)
	if not quits_at_end:
		_results_label.text = "Press Esc to quit\n"
	layer.add_child(_results_label)


func _restore_settings() -> void:
	if _saved_settings == null:
		DirAccess.remove_absolute(Settings.SETTINGS_PATH)
		return
	var file := FileAccess.open(Settings.SETTINGS_PATH, FileAccess.WRITE)
	if not file:
		push_error(
			"Failed to restore %s: %s"
			% [Settings.SETTINGS_PATH, error_string(FileAccess.get_open_error())]
		)
		return
	file.store_buffer(_saved_settings)


func _on_window_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		report("stopped with the pause action")
		get_tree().quit(1 if _failures > 0 else 0)


func _on_timeout(time_limit: float) -> void:
	report("timed out after %s seconds" % time_limit)
	get_tree().quit(1)
