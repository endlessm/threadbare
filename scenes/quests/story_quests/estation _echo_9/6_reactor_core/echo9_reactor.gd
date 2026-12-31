# Reactor central del nivel 4. Por ahora solo recibe el módulo de sonido (ala oeste).
extends Area2D

var _done: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if _done or not body is Player:
		return
	_done = true
	$Core.color = Color(0.4, 1.0, 0.6, 0.9)
	var skin := owner.get_node("Echo9Skin")
	skin.call("_show_toast", "Módulo de sonido instalado. Las otras alas siguen selladas.", "REACTOR")
