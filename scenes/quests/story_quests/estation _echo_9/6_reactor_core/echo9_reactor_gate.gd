# Compuerta con clave de sonido (nivel 2): repite la melodía del cartel para abrirla y entrar por el chip.
extends Node2D

## Una vez resuelta, la compuerta se queda abierta aunque la doctora muera y reaparezca.
static var solved_once: bool = false

@onready var _puzzle: Node = $SequencePuzzle
@onready var _hint_sign: Node = $SequencePuzzle/Signs/HintSign
@onready var _closed: Sprite2D = $Door/DoorClosed
@onready var _opened: Sprite2D = $Door/DoorOpened
@onready var _collider: CollisionShape2D = $Door/Collider/Shape
@onready var _sound: AudioStreamPlayer2D = $Door/DoorSound


## Se llama al empezar la misión desde el menú, para que la compuerta vuelva a cerrarse.
static func reset_progress() -> void:
	solved_once = false


func _ready() -> void:
	_opened.visible = false
	if solved_once:
		_set_open(false)
		if _hint_sign.has_method("set_solved"):
			_hint_sign.call("set_solved")
	else:
		_puzzle.solved.connect(_on_solved)


func _on_solved() -> void:
	solved_once = true
	_set_open(true)


func _set_open(animate: bool) -> void:
	_collider.set_deferred("disabled", true)
	if not animate:
		_closed.visible = false
		_opened.visible = true
		return
	_sound.play()
	_opened.visible = true
	_opened.modulate.a = 0.0
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_closed, "modulate:a", 0.0, 0.6)
	tween.tween_property(_opened, "modulate:a", 1.0, 0.6)
	tween.chain().tween_callback(_closed.hide)
