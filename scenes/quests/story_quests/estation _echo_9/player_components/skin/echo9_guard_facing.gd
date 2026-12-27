# Orientación del guardia: de frente al bajar o subir y de lado al ir a los costados (el juego lo voltea solo a la izquierda).
# La imagen "sin ojos ni cara" ya no es una espalda: se INTERCALA con la normal para que el guardia PARPADEE.
# Es un nodo hijo del guardia: lo ves en el árbol de la escena y cambias todo en el Inspector.
extends Node

## Cuadros cuando el guardia camina hacia ABAJO (de frente). Si se deja vacío usa los del propio guardia.
@export var front_frames: SpriteFrames
## Cuadros cuando camina hacia los LADOS (el arte mira a la derecha; el juego lo voltea solo a la izquierda).
@export var side_frames: SpriteFrames
## Solo si activas "Use Up View": cuadros cuando camina hacia ARRIBA (se busca el archivo "..._up_frames.tres").
@export var up_frames: SpriteFrames
@export var use_up_view: bool = false
## Cuadros "sin ojos ni cara". Se intercalan con los demás para el parpadeo.
@export var back_frames: SpriteFrames
## Si es verdadero, al subir se ve la espalda sin ojos (como antes).
@export var use_back_view: bool = false
## Giro rápido al cambiar de vista (segundos en total).
@export var turn_animation_enabled: bool = false
@export var turn_duration: float = 0.16
## Parpadeo: cada cuántos segundos (entre mínimo y máximo) y cuánto dura.
@export var blink_enabled: bool = true
@export var blink_interval_min: float = 0.45
@export var blink_interval_max: float = 1.3
@export var blink_duration: float = 0.12

var _guard: Guard
var _current: SpriteFrames
var _base: SpriteFrames
var _last_base: SpriteFrames
var _blinking: bool = false
var _blink_time: float = 0.0
var _turn_tween: Tween
var _full_scale: float = 0.0


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if _guard == null:
		_guard = get_parent() as Guard
	if _guard == null:
		set_physics_process(false)
		return
	if front_frames == null:
		front_frames = _guard.animated_sprite_2d.sprite_frames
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


## La usa el script de apariencia cuando crea este nodo por código.
func setup(guard: Guard, front: SpriteFrames, side: SpriteFrames, back: SpriteFrames) -> void:
	_guard = guard
	front_frames = front
	side_frames = side
	back_frames = back


func _find_up(frames: SpriteFrames) -> SpriteFrames:
	var path: String = frames.resource_path if frames != null else ""
	if path.ends_with("_frames.tres"):
		var candidate := path.trim_suffix("_frames.tres") + "_up_frames.tres"
		if ResourceLoader.exists(candidate):
			return load(candidate) as SpriteFrames
	return null


func _physics_process(delta: float) -> void:
	if _guard == null or _current == null:
		return
	var motion: Vector2 = _guard.velocity
	if motion.length() >= 8.0:   # quieto: se queda mirando hacia donde estaba
		var wanted_base: SpriteFrames = side_frames
		if absf(motion.y) > absf(motion.x) * 1.1:
			if motion.y < 0.0:
				wanted_base = back_frames if use_back_view else (up_frames if use_up_view else front_frames)
			else:
				wanted_base = front_frames
		_base = wanted_base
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


func _turn_to(frames: SpriteFrames) -> void:
	var sprite: AnimatedSprite2D = _guard.animated_sprite_2d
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
	var sprite: AnimatedSprite2D = _guard.animated_sprite_2d
	var animation_name: StringName = sprite.animation
	var frame: int = sprite.frame
	sprite.sprite_frames = frames
	if frames.has_animation(animation_name):
		sprite.animation = animation_name
		sprite.frame = frame
