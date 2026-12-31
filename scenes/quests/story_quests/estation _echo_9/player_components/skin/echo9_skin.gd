# Apariencia e idioma propios de Estación Echo 9.
#
# Cada escena de este juego lleva un nodo Echo9Skin (echo9_skin.tscn). Solo mientras estás en
# Estación Echo 9 cambia: la tejedora, los guardias, los coleccionables, el cuadro de diálogo y el idioma.
# No modifica ningún archivo compartido ni las mecánicas: lo que no configures se queda igual.
extends Node

const BALLOON_SETTING := "dialogue_manager/runtime/balloon_path"
const SKIN_GROUP := &"echo9_skin"
const I18N := preload("res://scenes/quests/story_quests/estation _echo_9/player_components/i18n/echo9_i18n.gd")
const FACING_SCRIPT := preload("res://scenes/quests/story_quests/estation _echo_9/player_components/skin/echo9_guard_facing.gd")
const THROWER_FACING_SCRIPT := preload("res://scenes/quests/story_quests/estation _echo_9/player_components/skin/echo9_thrower_facing.gd")

static var _original_balloon_path: String = ""
static var _original_saved: bool = false
static var _language: String = ""
static var _original_locale: String = ""
static var _locale_saved: bool = false
static var _translations: Array[Translation] = []
static var _toasted: Dictionary = {}
static var _briefed: Dictionary = {}
const BRIEFING := preload("res://scenes/quests/story_quests/estation _echo_9/player_components/briefing/echo9_briefing.tscn")
const BRIEFING_LEVELS: Dictionary = {
	"2_sequence_puzzle": "Level1",
	"3_containment_passages": "Level2",
	"4_combat": "Level3",
	"6_reactor_core": "Level4",
}

## Conversación de cada checkpoint (título = nombre del nodo).
const CHECKPOINT_TALK := "res://scenes/quests/story_quests/estation _echo_9/player_components/dialogue/echo9_checkpoints.dialogue"

var _paused_by_talk: bool = false

## Mostrar abajo los botones (flechas, correr, interactuar) en los niveles.
@export var button_hints_enabled: bool = true
const BUTTON_HINTS := preload("res://scenes/quests/story_quests/estation _echo_9/player_components/ui/echo9_button_hints.tscn")

## Mostrar la explicación al empezar cada nivel.
@export var level_briefings_enabled: bool = true

## Cuadros de la tejedora. Debe tener las animaciones "idle" y "appear" (esta última sin loop).
## Si se deja vacío, se queda la tejedora original.
@export var checkpoint_frames: SpriteFrames

## Cuadros de los monstruos que patrullan dando vueltas (rutas "RunningInCircles").
## Necesita las animaciones "idle", "walk" y "alerted". Vacío = se queda el guardia original.
@export var guard_circle_frames: SpriteFrames

## Cuadros de los guardias de tramos largos (rutas "GoingBackAndForth" y "PatrolPath").
## Necesita las animaciones "idle", "walk" y "alerted". Vacío = se queda el guardia original.
@export var guard_long_frames: SpriteFrames

## Cuadros de los enemigos que lanzan proyectiles (los de las mil caras en el combate).
## Necesita las animaciones "idle", "walk", "attack", "attack anticipation" y "defeated".
## Vacío = se queda el enemigo original.
@export var thrower_frames: SpriteFrames
## Los mismos lanzadores de lado y "sin ojos" (para que miren al jugador y parpadeen). Vacío = siempre de frente.
@export var thrower_side_frames: SpriteFrames
@export var thrower_back_frames: SpriteFrames

## Los mismos guardias de lado y de espalda (para que volteen al caminar). Vacío = siempre de frente.
@export var guard_circle_side_frames: SpriteFrames
@export var guard_circle_back_frames: SpriteFrames
@export var guard_long_side_frames: SpriteFrames
@export var guard_long_back_frames: SpriteFrames

## Ícono de cada tipo de coleccionable en el HUD de arriba. Vacío = se queda el original.
@export var hud_memory_texture: Texture2D
@export var hud_imagination_texture: Texture2D
@export var hud_spirit_texture: Texture2D

## Pasillos horizontales: tiempo (en segundos) que el guardia necesita ver a la doctora para detectarla.
## El normal es 1.0; corriendo, ella cruza su campo de visión en unos 0.7 s y no la detectaba.
## Con 0.45 ya no se puede pasar corriendo sin jugar con el sigilo. 0 = no cambiar.
@export var horizontal_guard_detect_time: float = 0.45

## Si es verdadero, el checkpoint solo guarda cuando interactúas con la tejedora (y no al pasar cerca).
@export var checkpoints_need_interaction: bool = false

## Aviso en pantalla cuando un checkpoint guarda el progreso solo (al acercarte, sin pulsar nada).
@export var checkpoint_toast_enabled: bool = true

## Luz de los guardias: más fuerte y de otro color para que se distinga de las demás luces.
@export var guard_light_energy: float = 2.0
@export var guard_light_color: Color = Color(1.0, 0.62, 0.35, 1.0)

## Tamaño del texto y ancho del cartel de instrucciones.
@export var sign_font_size: int = 30
@export var sign_label_width: float = 380.0

## Cartel de instrucciones (el que muestra texto al acercarte). Vacío = se queda el original.
@export var sign_texture: Texture2D
## Cuánto se sube el texto del cartel para que no tape la imagen nueva.
@export var sign_label_raise: float = 48.0

## Marco del HUD de arriba (donde aparecen los 3 coleccionables). Vacío = se queda el original.
@export var hud_frame_texture: Texture2D

## Tamaño de la doctora al estar quieta o caminar (1 = sin cambio). Menos de 1 la hace un poco más chica,
## para que no se vea más grande que cuando ataca. Súbelo o bájalo hasta que se vea parejo.
@export var player_idle_walk_scale: float = 0.88

## Imagen de cada tipo de coleccionable en el mapa. Vacío = se queda la original.
@export var collectible_memory_texture: Texture2D
@export var collectible_imagination_texture: Texture2D
@export var collectible_spirit_texture: Texture2D

## Imagen para cualquier tipo de coleccionable que no tenga una propia arriba.
@export var collectible_texture: Texture2D

## Escala extra para la imagen del coleccionable (1 = sin cambio).
@export var collectible_scale: float = 1.0

## Cuadro de diálogo propio. Déjalo vacío para usar el cuadro original.
@export_file("*.tscn") var balloon_scene: String = "res://scenes/quests/story_quests/estation _echo_9/player_components/ui/estation _echo_9_balloon.tscn"


## Se llama al empezar la misión desde el menú: los avisos de guardado vuelven a mostrarse.
static func reset_session() -> void:
	_toasted.clear()
	_briefed.clear()


## Elige el idioma de todo el juego: "es" (español) o "en" (inglés).
static func set_language(code: String) -> void:
	_language = code
	_apply_language()


static func get_language() -> String:
	return _language


static func _apply_language() -> void:
	_remove_translations()
	if _language.is_empty():
		return
	if not _locale_saved:
		_original_locale = TranslationServer.get_locale()
		_locale_saved = true
	for translation in I18N.build_translations():
		TranslationServer.add_translation(translation)
		_translations.append(translation)
	TranslationServer.set_locale(_language)


static func _remove_translations() -> void:
	for translation in _translations:
		TranslationServer.remove_translation(translation)
	_translations.clear()


static func _restore_language() -> void:
	_remove_translations()
	if _locale_saved:
		TranslationServer.set_locale(_original_locale)
		_locale_saved = false


func _enter_tree() -> void:
	add_to_group(SKIN_GROUP)
	if not _language.is_empty() and _translations.is_empty():
		_apply_language()
	if balloon_scene.is_empty() or not ResourceLoader.exists(balloon_scene):
		return
	if not _original_saved:
		_original_balloon_path = str(ProjectSettings.get_setting(BALLOON_SETTING, ""))
		_original_saved = true
	ProjectSettings.set_setting(BALLOON_SETTING, balloon_scene)


func _exit_tree() -> void:
	if _paused_by_talk:
		get_tree().paused = false
	if GameState.item_collected.is_connected(_on_item_collected):
		GameState.item_collected.disconnect(_on_item_collected)
	# Si otra escena de Echo 9 ya está activa, todo se queda como está.
	var tree := get_tree()
	if tree != null:
		for other in tree.get_nodes_in_group(SKIN_GROUP):
			if other != self and other.is_inside_tree():
				return
	if _original_saved:
		ProjectSettings.set_setting(BALLOON_SETTING, _original_balloon_path)
		_original_saved = false
	_restore_language()


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	var scene_root: Node = owner if owner != null else get_parent()
	if scene_root == null:
		return
	_show_briefing(scene_root)
	_show_button_hints(scene_root)
	# Se aplica de inmediato (antes de que la tejedora se active) y otra vez un cuadro después,
	# por si algo apareció tarde. Aplicar dos veces no cambia nada.
	_apply(scene_root)
	_apply_hud(scene_root)
	if not GameState.item_collected.is_connected(_on_item_collected):
		GameState.item_collected.connect(_on_item_collected)
	await get_tree().process_frame
	_apply(scene_root)
	_apply_hud(scene_root)


func _apply(node: Node) -> void:
	if node is Checkpoint:
		_watch_checkpoint(node)
		_set_checkpoint_talk(node)
	if node is Checkpoint and checkpoint_frames != null:
		if checkpoint_frames.has_animation(&"idle") and checkpoint_frames.has_animation(&"appear"):
			_swap_checkpoint_frames(node)
		else:
			push_warning("Echo9Skin: checkpoint_frames necesita las animaciones 'idle' y 'appear'.")
	if node is Checkpoint and checkpoints_need_interaction:
		_require_checkpoint_interaction(node)
	elif node is Player:
		_setup_player(node)
	elif _is_instruction_sign(node):
		_style_sign(node)
	elif node is Guard:
		_tune_guard_detection(node)
		_boost_guard_light(node)
		var frames: SpriteFrames = _frames_for_guard(node)
		if frames != null:
			node.sprite_frames = frames
			_setup_guard_facing(node, frames)
	elif node is ThrowingEnemy and thrower_frames != null:
		if _has_animations(thrower_frames, [&"idle", &"walk", &"attack", &"attack anticipation", &"defeated"]):
			node.sprite_frames = thrower_frames
			_setup_thrower_facing(node)
		else:
			push_warning("Echo9Skin: thrower_frames necesita idle, walk, attack, attack anticipation y defeated.")
	elif node is CollectibleItem:
		var texture: Texture2D = _texture_for_collectible(node)
		var sprite: Sprite2D = node.get_node_or_null("Sprite2D")
		if texture != null and sprite != null:
			sprite.texture = texture
			if collectible_scale != 1.0:
				sprite.scale = sprite.scale * collectible_scale
	for child in node.get_children():
		_apply(child)


## Decide qué monstruo corresponde según el nombre del guardia o de su ruta de patrulla.
func _frames_for_guard(guard: Guard) -> SpriteFrames:
	var key: String = String(guard.name)
	if guard.patrol_path != null:
		key += " " + String(guard.patrol_path.name)
	var wanted: SpriteFrames = guard_long_frames
	if key.contains("Circles") or key.contains("Running"):
		wanted = guard_circle_frames
	if wanted == null:
		return null
	for animation_name in [&"idle", &"walk", &"alerted"]:
		if not wanted.has_animation(animation_name):
			push_warning("Echo9Skin: a los cuadros del guardia les falta la animación '%s'." % animation_name)
			return null
	return wanted


## Elige la imagen del coleccionable según su tipo (memoria, imaginación o espíritu).
func _texture_for_collectible(collectible: CollectibleItem) -> Texture2D:
	if collectible.item != null:
		var specific: Texture2D = null
		match collectible.item.type:
			InventoryItem.ItemType.MEMORY:
				specific = collectible_memory_texture
			InventoryItem.ItemType.IMAGINATION:
				specific = collectible_imagination_texture
			InventoryItem.ItemType.SPIRIT:
				specific = collectible_spirit_texture
		if specific != null:
			return specific
	return collectible_texture


func _has_animations(frames: SpriteFrames, names: Array) -> bool:
	for animation_name in names:
		if not frames.has_animation(animation_name):
			return false
	return true


## Cambia los cuadros de la tejedora sin cortar su animación (si estaba apareciendo, sigue apareciendo).
func _swap_checkpoint_frames(checkpoint: Checkpoint) -> void:
	var sprite: AnimatedSprite2D = checkpoint.sprite
	if sprite.sprite_frames == checkpoint_frames:
		return
	var animation_name: StringName = sprite.animation
	var frame: int = sprite.frame
	var was_playing: bool = sprite.is_playing()
	checkpoint.sprite_frames = checkpoint_frames
	if was_playing and checkpoint_frames.has_animation(animation_name):
		sprite.play(animation_name)
		sprite.set_frame_and_progress(frame, 0.0)


## Pone a los guardias a voltear: de frente, de lado y de espalda.
func _setup_guard_facing(guard: Guard, front: SpriteFrames) -> void:
	if guard.get_node_or_null("Echo9GuardFacing") != null:
		return
	var is_circle: bool = front == guard_circle_frames
	var side: SpriteFrames = guard_circle_side_frames if is_circle else guard_long_side_frames
	var back: SpriteFrames = guard_circle_back_frames if is_circle else guard_long_back_frames
	if side == null and back == null:
		return
	for extra: SpriteFrames in [side, back]:
		if extra != null and not _has_animations(extra, [&"idle", &"walk", &"alerted"]):
			push_warning("Echo9Skin: a los cuadros de lado o de espalda les falta idle, walk o alerted.")
			return
	var facing: Node = FACING_SCRIPT.new()
	facing.name = "Echo9GuardFacing"
	facing.call("setup", guard, front, side, back)
	guard.add_child(facing)


## La doctora se ve un poco más chica al estar quieta o caminar, para igualar su tamaño al atacar.
func _setup_player(player: Player) -> void:
	var sprite := player.get_node_or_null("PlayerSprite") as AnimatedSprite2D
	if sprite == null or sprite.has_meta(&"echo9_scaled"):
		return
	sprite.set_meta(&"echo9_scaled", true)
	sprite.set_meta(&"echo9_base_scale", sprite.scale)
	sprite.animation_changed.connect(_update_player_scale.bind(sprite))
	_update_player_scale(sprite)


func _update_player_scale(sprite: AnimatedSprite2D) -> void:
	if not is_instance_valid(sprite) or not sprite.has_meta(&"echo9_base_scale"):
		return
	var base_scale: Vector2 = sprite.get_meta(&"echo9_base_scale")
	if sprite.animation == &"idle" or sprite.animation == &"walk":
		sprite.scale = base_scale * player_idle_walk_scale
	else:
		sprite.scale = base_scale


## Mientras pruebas desde Godot: RePág / AvPág agrandan o achican a la doctora al caminar y el valor sale en "Salida".
func _unhandled_key_input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode != KEY_PAGEUP and key.keycode != KEY_PAGEDOWN:
		return
	player_idle_walk_scale = clampf(player_idle_walk_scale + (0.02 if key.keycode == KEY_PAGEUP else -0.02), 0.4, 1.2)
	var scene_root: Node = owner if owner != null else get_parent()
	if scene_root != null:
		for player: Node in scene_root.find_children("*", "Player", true, false):
			var sprite := player.get_node_or_null("PlayerSprite") as AnimatedSprite2D
			if sprite != null:
				_update_player_scale(sprite)
	print("Echo9Skin: player_idle_walk_scale = %.2f   (cuando se vea bien, escríbelo en el nodo Echo9Skin de esta escena)" % player_idle_walk_scale)


func _hud_texture_for(type: int) -> Texture2D:
	match type:
		InventoryItem.ItemType.MEMORY:
			return hud_memory_texture
		InventoryItem.ItemType.IMAGINATION:
			return hud_imagination_texture
		InventoryItem.ItemType.SPIRIT:
			return hud_spirit_texture
	return null


## Cambia los íconos del HUD de arriba. Los espacios vacíos muestran, en orden, el ícono de cada nivel:
## 1) módulo de sonido, 2) chip, 3) tubo de ensayo.
func _apply_hud(scene_root: Node) -> void:
	for panel: Node in scene_root.find_children("StoryQuestProgress*", "PanelContainer", true, false):
		_style_hud_frame(panel as PanelContainer)
	var slot_order: Array = [InventoryItem.ItemType.SPIRIT, InventoryItem.ItemType.MEMORY, InventoryItem.ItemType.IMAGINATION]
	var slots: Array[Node] = scene_root.find_children("*", "ItemSlot", true, false)
	for i in slots.size():
		var slot: ItemSlot = slots[i]
		var texture: Texture2D = null
		if slot.filled_with_item != null:
			texture = _hud_texture_for(slot.filled_with_item.type)
		elif i < slot_order.size():
			texture = _hud_texture_for(slot_order[i])
		if texture != null and slot.texture != texture:
			slot.texture = texture


func _on_item_collected(_item: InventoryItem) -> void:
	var scene_root: Node = owner if owner != null else get_parent()
	if scene_root != null:
		_apply_hud(scene_root)


func _is_instruction_sign(node: Node) -> bool:
	var script: Script = node.get_script()
	return script != null and script.resource_path.ends_with("/props/sign/components/sign.gd")


## Cartel de instrucciones con aspecto de terminal y globo de texto del juego.
func _style_sign(sign_node: Node2D) -> void:
	if sign_node.has_meta(&"echo9_styled"):
		return
	sign_node.set_meta(&"echo9_styled", true)
	var appearance := sign_node.get_node_or_null("Appearance") as Sprite2D
	if appearance != null and sign_texture != null:
		appearance.texture = sign_texture
		appearance.offset = Vector2(0.0, -sign_texture.get_height() / 2.0 + 4.0)
		var container := sign_node.get_node_or_null("LabelContainer") as Control
		if container != null:
			# El globo de texto queda justo encima del cartel y crece hacia arriba.
			var bottom: float = -(float(sign_texture.get_height()) + 4.0)
			container.offset_left = -(sign_label_width / 2.0 + 28.0)
			container.offset_right = sign_label_width / 2.0 + 28.0
			container.offset_bottom = bottom
			container.offset_top = bottom - 360.0
	var panel := sign_node.get_node_or_null("LabelContainer/PanelContainer") as PanelContainer
	if panel != null:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.04, 0.10, 0.16, 0.94)
		box.border_color = Color(0.27, 0.80, 0.96)
		box.set_border_width_all(2)
		box.set_corner_radius_all(6)
		panel.add_theme_stylebox_override("panel", box)
	var label := sign_node.get_node_or_null("LabelContainer/PanelContainer/MarginContainer/Label") as Label
	if label != null:
		label.add_theme_color_override("font_color", Color(0.80, 0.96, 1.0))
		label.add_theme_font_size_override("font_size", sign_font_size)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(sign_label_width, 0.0)


## Marco propio para el HUD de arriba (en vez de la franja de hilos).
func _style_hud_frame(panel: PanelContainer) -> void:
	if panel == null or hud_frame_texture == null or panel.has_meta(&"echo9_styled"):
		return
	panel.set_meta(&"echo9_styled", true)
	var box := StyleBoxTexture.new()
	box.texture = hud_frame_texture
	box.texture_margin_left = 24
	box.texture_margin_top = 24
	box.texture_margin_right = 24
	box.texture_margin_bottom = 24
	box.content_margin_left = 22
	box.content_margin_right = 22
	box.content_margin_top = 14
	box.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", box)
	panel.offset_left = -190.0
	panel.offset_right = -10.0
	panel.offset_top = 10.0
	panel.offset_bottom = 74.0


## En los pasillos largos y horizontales el guardia detecta más rápido, para que no se pueda pasar corriendo.
func _tune_guard_detection(guard: Guard) -> void:
	if horizontal_guard_detect_time <= 0.0 or guard.has_meta(&"echo9_tuned"):
		return
	var path: Path2D = guard.patrol_path
	if path == null or path.curve == null:
		return
	var points: PackedVector2Array = path.curve.get_baked_points()
	if points.size() < 2:
		return
	var lowest := Vector2(INF, INF)
	var highest := Vector2(-INF, -INF)
	for point: Vector2 in points:
		var world: Vector2 = path.to_global(point)
		lowest = lowest.min(world)
		highest = highest.max(world)
	var span: Vector2 = highest - lowest
	if span.x > 400.0 and span.x > span.y * 3.0:
		guard.set_meta(&"echo9_tuned", true)
		guard.time_to_detect_player = horizontal_guard_detect_time
		if guard.player_awareness != null:
			guard.player_awareness.max_value = horizontal_guard_detect_time


## Opcional: el checkpoint solo guarda al interactuar con la tejedora.
func _require_checkpoint_interaction(checkpoint: Checkpoint) -> void:
	if checkpoint.has_meta(&"echo9_interact"):
		return
	checkpoint.set_meta(&"echo9_interact", true)
	checkpoint.set_deferred("monitoring", false)
	checkpoint.sprite.visible = true
	checkpoint.sprite.play(&"idle")
	checkpoint.interact_area.disabled = false
	checkpoint.interact_area.interaction_started.connect(
		func(_player: Player, _from_right: bool) -> void: checkpoint.activate()
	)


## Luz del guardia más visible (y de otro color que las luces del nivel).
func _boost_guard_light(guard: Guard) -> void:
	for light: Node in guard.find_children("*", "PointLight2D", true, false):
		var point_light := light as PointLight2D
		point_light.energy = guard_light_energy
		point_light.color = guard_light_color


## Avisa cuando un checkpoint guarda el progreso solo.
func _watch_checkpoint(checkpoint: Checkpoint) -> void:
	if not checkpoint_toast_enabled or checkpoint.has_meta(&"echo9_toast"):
		return
	checkpoint.set_meta(&"echo9_toast", true)
	checkpoint.body_entered.connect(_on_checkpoint_entered.bind(checkpoint))


func _on_checkpoint_entered(body: Node2D, checkpoint: Checkpoint) -> void:
	if not body is Player:
		return
	var key: String = String(get_tree().current_scene.scene_file_path) + ":" + String(checkpoint.name)
	if _toasted.has(key) or get_tree().paused:
		return
	_toasted[key] = true
	var talk: DialogueResource = load(CHECKPOINT_TALK)
	if not talk.titles.has(String(checkpoint.name)):
		_show_toast("Progreso guardado automáticamente. Si caes, volverás aquí.")
		return
	# Se abre el cuadro de diálogo solo, con el juego en pausa para que nadie te atrape mientras lees.
	await get_tree().process_frame
	_paused_by_talk = true
	get_tree().paused = true
	var balloon: Node = DialogueManager.show_dialogue_balloon(talk, String(checkpoint.name))
	balloon.process_mode = Node.PROCESS_MODE_ALWAYS
	await DialogueManager.dialogue_ended
	await get_tree().process_frame
	_paused_by_talk = false
	get_tree().paused = false


## Al hablar con la tejedora (Espacio) se repite la conversación de ese punto.
func _set_checkpoint_talk(checkpoint: Checkpoint) -> void:
	var talk: DialogueResource = load(CHECKPOINT_TALK)
	if not talk.titles.has(String(checkpoint.name)):
		return
	checkpoint.dialogue = talk
	for behavior: Node in checkpoint.find_children("*", "Node", true, false):
		if behavior is TalkBehavior:
			(behavior as TalkBehavior).dialogue = talk
			(behavior as TalkBehavior).title = String(checkpoint.name)
	checkpoint.interact_area.action = "Hablar"


func _show_toast(message: String, title: String = "") -> void:
	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	var holder := CenterContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	holder.offset_top = -330.0
	holder.offset_bottom = -170.0
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(holder)
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.04, 0.10, 0.16, 0.94)
	box.border_color = Color(0.27, 0.80, 0.96)
	box.set_border_width_all(2)
	box.set_corner_radius_all(8)
	box.content_margin_left = 22.0
	box.content_margin_right = 22.0
	box.content_margin_top = 12.0
	box.content_margin_bottom = 12.0
	panel.add_theme_stylebox_override("panel", box)
	var label := Label.new()
	label.text = message
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_color_override("font_color", Color(0.82, 0.96, 1.0))
	var column := VBoxContainer.new()
	if title != "":
		var heading := Label.new()
		heading.text = title
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		heading.add_theme_font_size_override("font_size", 22)
		heading.add_theme_color_override("font_color", Color(1.0, 0.82, 0.4))
		column.add_child(heading)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.custom_minimum_size = Vector2(760.0, 0.0)
	column.add_child(label)
	panel.add_child(column)
	holder.add_child(panel)
	panel.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(panel, "modulate:a", 1.0, 0.25)
	tween.tween_interval(6.0 if title != "" else 3.0)
	tween.tween_property(panel, "modulate:a", 0.0, 0.6)
	tween.tween_callback(layer.queue_free)


## Si el lanzador no trae su nodo Echo9ThrowerFacing en la escena, se crea aquí para que siempre mire al jugador.
func _setup_thrower_facing(enemy: ThrowingEnemy) -> void:
	if enemy.get_node_or_null("Echo9ThrowerFacing") != null:
		return
	if thrower_side_frames == null and thrower_back_frames == null:
		return
	var facing: Node = THROWER_FACING_SCRIPT.new()
	facing.name = "Echo9ThrowerFacing"
	facing.set("front_frames", thrower_frames)
	facing.set("side_frames", thrower_side_frames)
	facing.set("back_frames", thrower_back_frames)
	enemy.add_child(facing)


## Explicación del nivel, una sola vez por partida (no se repite al reaparecer).
func _show_briefing(scene_root: Node) -> void:
	if not level_briefings_enabled:
		return
	for folder: String in BRIEFING_LEVELS:
		if scene_root.scene_file_path.contains("/" + folder + "/") and not _briefed.has(folder):
			_briefed[folder] = true
			var briefing := BRIEFING.instantiate()
			briefing.set("level", BRIEFING_LEVELS[folder])
			add_child(briefing)


func _show_button_hints(scene_root: Node) -> void:
	if not button_hints_enabled:
		return
	for folder: String in BRIEFING_LEVELS:
		if scene_root.scene_file_path.contains("/" + folder + "/"):
			var hints := BUTTON_HINTS.instantiate()
			if folder == "4_combat":
				hints.set("action_text", "Defender")
			add_child(hints)
