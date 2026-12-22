# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
@tool
class_name CameraLimitsBehavior
extends BaseCamera2DBehavior
## Set the limits of a [Camera2D] to the area covered by the cells of a [TileMapLayer].
##
## Add it as a child of the camera. The layer must use square or rectangular tiles.
## [br][br]
## In the game, the limits are set once, when this node is ready. A script that changes the
## cells of the layer later can call [method update_limits]. In the editor, the limits follow
## the cells as they are painted, so [member Camera2D.editor_draw_limits] shows them.
## [br][br]
## [b]Note:[/b] [signal TileMapLayer.changed] isn't emitted when cells change, so it can't be
## used to follow them.

## The layer whose cells set the limits, usually the one around the level, like water or void.
@export var tile_map_layer: TileMapLayer:
	set = _set_tile_map_layer


func _ready() -> void:
	update_limits()
	set_process(Engine.is_editor_hint())


func _process(_delta: float) -> void:
	update_limits()


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := super._get_configuration_warnings()
	if not tile_map_layer:
		warnings.append("Tile map layer must be set.")
	elif not tile_map_layer.tile_set:
		warnings.append("Tile map layer needs a tile set.")
	return warnings


## Set the limits of the camera to the rectangle that the cells of the layer use, if they
## are different.
func update_limits() -> void:
	if not camera or not tile_map_layer or not tile_map_layer.tile_set:
		return
	var used_rect := tile_map_layer.get_used_rect()
	if not used_rect.has_area():
		return
	var tile_size := Vector2(tile_map_layer.tile_set.tile_size)
	var top_left := Vector2i(tile_map_layer.to_global(Vector2(used_rect.position) * tile_size).round())
	var bottom_right := Vector2i(tile_map_layer.to_global(Vector2(used_rect.end) * tile_size).round())
	if camera.limit_left != top_left.x:
		camera.limit_left = top_left.x
	if camera.limit_top != top_left.y:
		camera.limit_top = top_left.y
	if camera.limit_right != bottom_right.x:
		camera.limit_right = bottom_right.x
	if camera.limit_bottom != bottom_right.y:
		camera.limit_bottom = bottom_right.y


func _set_tile_map_layer(new_tile_map_layer: TileMapLayer) -> void:
	tile_map_layer = new_tile_map_layer
	update_configuration_warnings()
	if is_node_ready():
		update_limits()
