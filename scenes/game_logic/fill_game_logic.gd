# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
class_name FillGameLogic
extends Node
## Manages the logic of the fill-matching game.
##
## @tutorial: https://github.com/endlessm/threadbare/discussions/1323
##
## This is a piece of the fill-matching mechanic.
## [br][br]
## Gives each [Projectile] thrown by a [ThrowProjectileBehavior] the label and optional
## color of a [FillingBarrel] that is not filled yet, picked at random. If that barrel has a
## [member FillingBarrel.projectile_scene], the behavior throws that scene instead of its own.
## So the throwers only throw projectiles that can fill the remaining barrels. Each
## [ThrowingEnemy] gets the labels and colors of the barrels that are not filled yet, and
## picks them itself.
## [br][br]
## [ThrowingEnemy]s start and stop throwing with the game. A [ThrowProjectileBehavior]
## without a character throws when a [Timer] of the level tells it to: connect
## [signal started] to [method Timer.start] and [signal goal_reached] to
## [method Timer.stop].
## [br][br]
## Also keep track of the completed [FillingBarrel]s and emit [signal goal_reached]
## when [member barrels_to_win] is reached.

## Emitted when the game starts, when the throwers are ready to get labels and colors.
signal started

## Emited when [member barrels_completed] reaches [member barrels_to_win].
signal goal_reached

## Emitted when [member barrels_completed] changes.
signal barrels_completed_changed

## How many barrels to complete for winning.
@export var barrels_to_win: int = 1

## Whether to start the game logic automatically.
## If false, make sure to call [method start].
@export var autostart: bool = false

## Counter for the completed barrels.
var barrels_completed: int = 0

## The labels of the barrels that are not filled yet. The projectiles get one of them.
## [br][br]
## Keep the color and scene of each label instead of the barrels: some barrels emit
## [signal FillingBarrel.completed] before they are queued for deletion, so they would still
## be here after they are freed.
var _labels: Array[String]

## The color of the barrel of each label, if it has one.
var _color_per_label: Dictionary[String, Color]

## The projectile scene of the barrel of each label, if it has one.
var _scene_per_label: Dictionary[String, PackedScene]

## The label picked for the current throw of each behavior.
var _label_per_behavior: Dictionary[ThrowProjectileBehavior, String]

## The projectile scene of each behavior before the current throw, if a barrel changed it.
var _scene_before_throw: Dictionary[ThrowProjectileBehavior, PackedScene]


## Connect the throwers and tell enemies to start.
func start() -> void:
	_update_labels()
	for behavior: ThrowProjectileBehavior in get_tree().get_nodes_in_group(
		ThrowProjectileBehavior.GROUP
	):
		_connect_behavior(behavior)
	get_tree().node_added.connect(_on_node_added)
	get_tree().call_group("throwing_enemy", "start")
	started.emit()


func _ready() -> void:
	var filling_barrels: Array = get_tree().get_nodes_in_group("filling_barrels")
	barrels_to_win = clampi(barrels_to_win, 0, filling_barrels.size())
	for barrel: FillingBarrel in filling_barrels:
		barrel.completed.connect(_on_barrel_completed)
	if autostart:
		start()


func _update_labels() -> void:
	_labels.clear()
	_color_per_label.clear()
	_scene_per_label.clear()
	for filling_barrel: FillingBarrel in get_tree().get_nodes_in_group("filling_barrels"):
		if filling_barrel.is_queued_for_deletion() or filling_barrel.label in _labels:
			continue
		_labels.append(filling_barrel.label)
		if filling_barrel.color:
			_color_per_label[filling_barrel.label] = filling_barrel.color
		if filling_barrel.projectile_scene:
			_scene_per_label[filling_barrel.label] = filling_barrel.projectile_scene
	for enemy: ThrowingEnemy in get_tree().get_nodes_in_group("throwing_enemy"):
		enemy.allowed_labels = _labels.duplicate()
		enemy.color_per_label = _color_per_label.duplicate()


func _connect_behavior(behavior: ThrowProjectileBehavior) -> void:
	var on_about_to_throw := _on_about_to_throw.bind(behavior)
	if behavior.about_to_throw.is_connected(on_about_to_throw):
		return
	behavior.about_to_throw.connect(on_about_to_throw)
	behavior.projectile_created.connect(_on_projectile_created.bind(behavior))


func _on_node_added(node: Node) -> void:
	if node is ThrowProjectileBehavior:
		_connect_behavior(node)


## Pick the label of the next projectile, and throw the scene of its barrel if it has one.
func _on_about_to_throw(behavior: ThrowProjectileBehavior) -> void:
	# A throw that failed doesn't create a projectile, so it didn't restore the scene.
	_restore_scene(behavior)
	if _labels.is_empty():
		_label_per_behavior.erase(behavior)
		return
	var label: String = _labels.pick_random()
	_label_per_behavior[behavior] = label
	var barrel_scene: PackedScene = _scene_per_label.get(label)
	if barrel_scene:
		_scene_before_throw[behavior] = behavior.projectile_scene
		behavior.projectile_scene = barrel_scene


## Give the projectile the label picked for it, and the color of its barrel.
func _on_projectile_created(projectile: Projectile, behavior: ThrowProjectileBehavior) -> void:
	_restore_scene(behavior)
	if behavior not in _label_per_behavior:
		return
	var label: String = _label_per_behavior[behavior]
	_label_per_behavior.erase(behavior)
	projectile.label = label
	if label in _color_per_label:
		projectile.color = _color_per_label[label]


func _restore_scene(behavior: ThrowProjectileBehavior) -> void:
	if behavior in _scene_before_throw:
		behavior.projectile_scene = _scene_before_throw[behavior]
		_scene_before_throw.erase(behavior)


func _on_barrel_completed() -> void:
	barrels_completed += 1
	barrels_completed_changed.emit()
	_update_labels()
	if barrels_completed < barrels_to_win:
		return
	get_tree().call_group("throwing_enemy", "remove")
	get_tree().call_group("projectiles", "remove")
	goal_reached.emit()
