# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
extends Node

@export var extra_needles: Array[Node2D]
@onready var helper_camera: Camera2D = %HelperCamera


func _ready() -> void:
	for n in extra_needles:
		n.visible = false
		n.process_mode = Node.PROCESS_MODE_DISABLED


func add_extra_needles() -> void:
	CameraSwitcher.switch_to(helper_camera)
	await get_tree().create_timer(1.0).timeout
	for n in extra_needles:
		n.visible = true
		n.process_mode = Node.PROCESS_MODE_INHERIT
		await get_tree().create_timer(1.0).timeout
	CameraSwitcher.switch_back(helper_camera)
	await get_tree().create_timer(1.0).timeout
