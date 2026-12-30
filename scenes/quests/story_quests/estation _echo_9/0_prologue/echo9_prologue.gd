# Narración tipo cámara de seguridad entre el menú y la intro. Los textos están en la escena (se editan en el canvas).
extends Control

const NEXT_SCENE := "res://scenes/quests/story_quests/estation _echo_9/1_intro/estation _echo_9_intro.tscn"

## Velocidad de escritura (letras por segundo).
@export var letters_per_second: float = 40.0

@onready var _story: Control = %Story
@onready var _controls: Control = %Controls

var _index: int = 0
var _tween: Tween
var _leaving: bool = false


func _ready() -> void:
	for line: Label in _story.get_children():
		line.visible_ratio = 0.0
	_type_line()


func _type_line() -> void:
	var line := _story.get_child(_index) as Label
	_tween = create_tween()
	_tween.tween_property(line, "visible_ratio", 1.0, maxf(0.3, tr(line.text).length() / letters_per_second))


func _input(event: InputEvent) -> void:
	if _leaving or event.is_echo():
		return
	if event.is_action_pressed(&"dialogue_skip"):
		get_viewport().set_input_as_handled()
		if _controls.visible:
			_go_to_intro()
		else:
			_show_controls()
	elif event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		_advance()


func _advance() -> void:
	if _controls.visible:
		_go_to_intro()
		return
	if _tween != null and _tween.is_running():
		_tween.kill()
		(_story.get_child(_index) as Label).visible_ratio = 1.0
		return
	_index += 1
	if _index >= _story.get_child_count():
		_show_controls()
	else:
		_type_line()


func _show_controls() -> void:
	if _tween != null:
		_tween.kill()
	_story.visible = false
	_controls.visible = true


func _go_to_intro() -> void:
	_leaving = true
	SceneSwitcher.change_to_file_with_transition(
		NEXT_SCENE, ^"", Transition.Effect.FADE, Transition.Effect.FADE
	)
