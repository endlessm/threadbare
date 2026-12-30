# Pantalla de idioma y créditos de Estación Echo 9. Todo lo visual está en la escena (se ve y se edita en el canvas).
extends Control

const SKIN := preload("res://scenes/quests/story_quests/estation _echo_9/player_components/skin/echo9_skin.gd")
const SOUND_DOOR := preload("res://scenes/quests/story_quests/estation _echo_9/player_components/sound_door/echo9_sound_door.gd")
const NEXT_SCENE := "res://scenes/quests/story_quests/estation _echo_9/0_prologue/echo9_prologue.tscn"

var _leaving: bool = false

@onready var _language_page: Control = %LanguagePage
@onready var _credits_page: Control = %CreditsPage
@onready var _spanish_button: Button = %SpanishButton
@onready var _english_button: Button = %EnglishButton
@onready var _continue_button: Button = %ContinueButton


func _ready() -> void:
	SOUND_DOOR.reset_progress()
	SKIN.reset_session()
	_language_page.visible = true
	_credits_page.visible = false
	_spanish_button.pressed.connect(_choose_language.bind("es"))
	_english_button.pressed.connect(_choose_language.bind("en"))
	_continue_button.pressed.connect(_go_to_intro)
	_spanish_button.grab_focus()


func _choose_language(code: String) -> void:
	SKIN.set_language(code)
	_language_page.visible = false
	_credits_page.visible = true
	_continue_button.grab_focus()


func _go_to_intro() -> void:
	if _leaving:
		return
	_leaving = true
	SceneSwitcher.change_to_file_with_transition(
		NEXT_SCENE, ^"", Transition.Effect.FADE, Transition.Effect.FADE
	)
