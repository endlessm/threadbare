# Explicación que aparece al empezar un nivel. El juego queda en pausa hasta pulsar Espacio.
# Los textos están en la escena echo9_briefing.tscn (un bloque por nivel).
extends CanvasLayer

## Qué bloque mostrar: "Level1", "Level2" o "Level3".
var level: String = "Level1"

var _armed: bool = false


func _ready() -> void:
	visible = false
	for block: Control in $Root/Center.get_children():
		block.visible = block.name == level
	# Se espera a que termine el fundido entre escenas antes de pausar.
	await get_tree().process_frame
	while Transitions.is_running():
		await get_tree().process_frame
	visible = true
	get_tree().paused = true
	_armed = true


func _input(event: InputEvent) -> void:
	if not _armed:
		return
	var accept := event.is_action_pressed(&"ui_accept") and not event.is_echo()
	if accept or event.is_action(&"pause") or event.is_action(&"ui_accept"):
		get_viewport().set_input_as_handled()
	if accept:
		_armed = false
		visible = false
		# Un cuadro de espera para que ese mismo Espacio no haga nada en el juego.
		await get_tree().process_frame
		get_tree().paused = false
		queue_free()


func _exit_tree() -> void:
	if _armed:
		get_tree().paused = false
