# El enemigo lanzador (mil caras) se VOLTEA ENTERO hacia donde está el jugador:
#  - si el jugador está a un lado, el monstruo completo se voltea hacia ese lado y muestra su vista de lado;
#  - si está arriba o abajo, se pone de frente (con todas sus caras).
# Al cambiar de dirección hace un giro rápido (se angosta, cambia de vista y se abre), y el proyectil sale por donde mira.
# La imagen "sin ojos ni cara" ya no se usa como espalda: se INTERCALA para que el monstruo PARPADEE.
# Es un nodo hijo del lanzador: lo ves en el árbol de la escena y ajustas todo en el Inspector.
extends Node

## Cuadros cuando el jugador está ABAJO (de frente).
@export var front_frames: SpriteFrames
## Cuadros cuando el jugador está a un LADO (el arte mira a la izquierda; este nodo voltea al monstruo entero).
@export var side_frames: SpriteFrames
## Solo si activas "Use Up View": cuadros cuando el jugador está ARRIBA (se busca el archivo "..._up_frames.tres").
@export var up_frames: SpriteFrames
@export var use_up_view: bool = false
## Cuadros "sin ojos ni cara": se intercalan con los demás para el parpadeo.
@export var back_frames: SpriteFrames
## Si es verdadero, cuando el jugador está arriba se ve la espalda sin ojos (como antes).
@export var use_back_view: bool = false
## Dónde nace el proyectil según dónde está el jugador (posición local dentro del enemigo).
@export var front_marker: Vector2 = Vector2(0, -40)
@export var back_marker: Vector2 = Vector2(0, -68)
@export var side_marker: Vector2 = Vector2(-35, -31)
## Solo se pone de frente cuando dispara casi recto hacia arriba o abajo: el jugador debe estar así de veces más
## lejos en vertical que en horizontal (3 = unos 18 grados). Menor número = de frente más seguido.
@export var vertical_bias: float = 3.0
## Voltear toda la imagen del monstruo hacia donde va a disparar.
@export var flip_to_player: bool = true
## Giro rápido al cambiar de vista (segundos en total).
@export var turn_animation_enabled: bool = true
@export var turn_duration: float = 0.16
## Parpadeo: cada cuántos segundos (entre mínimo y máximo) y cuánto dura.
@export var blink_enabled: bool = true
@export var blink_interval_min: float = 0.45
@export var blink_interval_max: float = 1.2
@export var blink_duration: float = 0.12

var _enemy: ThrowingEnemy
var _current: SpriteFrames
var _base: SpriteFrames
var _last_base: SpriteFrames
var _blinking: bool = false
var _blink_time: float = 0.0
var _turn_tween: Tween
var _full_scale: float = 0.0
var _aim_right: bool = false


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_enemy = get_parent() as ThrowingEnemy
	if _enemy == null:
		set_physics_process(false)
		return
	if front_frames == null:
		front_frames = _enemy.animated_sprite_2d.sprite_frames
	if side_frames == null:
		side_frames = front_frames
	if back_frames == null:
		back_frames = front_frames
	if use_up_view and up_frames == null:
		up_frames = _find_up(front_frames)
	if up_frames == null:
		up_frames = front_frames
	_base = front_frames
	_last_base = front_frames
	_current = front_frames
	_blink_time = randf_range(blink_interval_min, blink_interval_max)


func _find_up(frames: SpriteFrames) -> SpriteFrames:
	var path: String = frames.resource_path if frames != null else ""
	if path.ends_with("_frames.tres"):
		var candidate := path.trim_suffix("_frames.tres") + "_up_frames.tres"
		if ResourceLoader.exists(candidate):
			return load(candidate) as SpriteFrames
	return null


func _physics_process(delta: float) -> void:
	if _enemy == null or _current == null:
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player != null:
		# La misma dirección que usa el juego al disparar (hacia el jugador, esté cerca o lejos).
		var aim: Vector2 = player.global_position - _enemy.global_position
		var marker: Vector2 = side_marker
		_base = side_frames
		if absf(aim.y) > absf(aim.x) * vertical_bias:
			if aim.y < 0.0:
				_base = back_frames if use_back_view else (up_frames if use_up_view else front_frames)
				marker = back_marker
			else:
				_base = front_frames
				marker = front_marker
		if absf(aim.x) > 8.0:
			_aim_right = aim.x > 0.0
		if _base == side_frames:
			marker = Vector2(absf(side_marker.x) * (1.0 if _aim_right else -1.0), side_marker.y)
		# El punto de salida se coloca en el mundo, del lado al que dispara, sin importar cómo esté volteado el cuerpo.
		# (Se hace aquí y no en _ready porque entonces el enemigo todavía no está listo.)
		_enemy.projectile_marker.top_level = true
		_enemy.projectile_marker.global_position = _enemy.global_position + marker
		_update_flip()
	if blink_enabled:
		_blink_time -= delta
		if _blink_time <= 0.0:
			_blinking = not _blinking
			_blink_time = blink_duration if _blinking else randf_range(blink_interval_min, blink_interval_max)
	else:
		_blinking = false
	var wanted: SpriteFrames = back_frames if _blinking else _base
	if wanted == null or wanted == _current:
		return
	if _base != _last_base and not _blinking and turn_animation_enabled:
		_last_base = _base
		_turn_to(wanted)
	else:
		_last_base = _base
		_apply(wanted)


func _process(_delta: float) -> void:
	_update_flip()


## Voltea TODA la imagen del monstruo hacia donde va a disparar (el arte mira a la izquierda).
## Se tiene en cuenta si el juego ya volteó el cuerpo, para que nunca quede mirando al revés.
func _update_flip() -> void:
	if not flip_to_player or _enemy == null:
		return
	var sprite: AnimatedSprite2D = _enemy.animated_sprite_2d
	var body_mirrored: bool = sprite.global_transform.x.x < 0.0
	sprite.flip_h = _aim_right != body_mirrored


func _turn_to(frames: SpriteFrames) -> void:
	var sprite: AnimatedSprite2D = _enemy.animated_sprite_2d
	if _turn_tween != null and _turn_tween.is_valid():
		_turn_tween.kill()
	# El ancho normal se guarda una sola vez: si se corta un giro a la mitad, no se toma el ancho angostado.
	if _full_scale <= 0.0:
		_full_scale = absf(sprite.scale.x)
	sprite.scale.x = _full_scale
	var full: float = _full_scale
	_turn_tween = create_tween()
	_turn_tween.tween_property(sprite, "scale:x", full * 0.12, turn_duration * 0.5)
	_turn_tween.tween_callback(_apply.bind(frames))
	_turn_tween.tween_property(sprite, "scale:x", full, turn_duration * 0.5)


func _apply(frames: SpriteFrames) -> void:
	_current = frames
	var sprite: AnimatedSprite2D = _enemy.animated_sprite_2d
	var animation_name: StringName = sprite.animation
	var frame: int = sprite.frame
	sprite.sprite_frames = frames
	if frames.has_animation(animation_name):
		sprite.animation = animation_name
		sprite.frame = frame
