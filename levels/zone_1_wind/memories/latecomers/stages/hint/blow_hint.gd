class_name BlowHint
extends CanvasLayer
## Dòng nhắc "[E] Thổi cùng mọi người" lúc mọi người vừa tới giúp: hiện tới khi người chơi thổi một lần thì thôi.
## Hiệu năng: không có _process, ẩn hẳn khi không dùng.

@export var action: StringName = &"skill"
@export_range(0.05, 3.0, 0.05, "suffix:s") var fade_time: float = 0.3

var _tween: Tween
var _offered: bool = false

@onready var _root: Control = $Root
@onready var _key: KeyGlyph = %Key


func _ready() -> void:
	hide()
	Settings.bindings_changed.connect(_refresh_key)
	TouchControls.mode_changed.connect(_refresh_key.unbind(1))


func is_offered() -> bool:
	return _offered


func offer() -> void:
	if _offered:
		return
	_offered = true
	_refresh_key()
	_root.modulate.a = 0.0
	show()
	_fade_to(1.0)


func withdraw() -> void:
	if not _offered:
		return
	_offered = false
	_fade_to(0.0)
	_tween.tween_callback(hide)


func _fade_to(alpha: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_root, ^"modulate:a", alpha, fade_time)


## Người chơi có thể đã đổi phím, hoặc đang chơi cảm ứng
func _refresh_key() -> void:
	_key.text = TutorialData.get_action_key_name(action)
	_key.icon = null
	if TouchControls.is_touch_mode() and TouchControls.get_layout() != null:
		var button: TouchButtonData = TouchControls.get_layout().find_button(action)
		if button != null:
			_key.icon = button.icon
