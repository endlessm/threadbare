# Botones en la parte baja de la pantalla. La posición y el tamaño se editan en echo9_button_hints.tscn.
extends CanvasLayer

## Texto del botón Espacio: "Interactuar" o, en el combate, "Defender".
var action_text: String = "Interactuar"


func _ready() -> void:
	($Row/Action/Label as Label).text = action_text
