class_name MemorySkipHint
extends CanvasLayer
## Dòng nhắc nhỏ "[Esc] Bỏ qua ký ức": MemoryPortal chỉ gọi sau khi người chơi vừa gục trong ký ức, nên ai đang chơi trôi chảy
## không bao giờ thấy. Chỉ nhắc, không tự bỏ qua: nút thật nằm trong menu tạm dừng để không bấm nhầm.
## Hiệu năng: không có _process, ẩn hẳn khi không dùng.

@export var action: StringName = &"pause"

@export_group("Nhịp")
## Đợi cáo đứng dậy xong mới hiện
@export_range(0.0, 10.0, 0.1, "suffix:s") var delay: float = 1.5
@export_range(0.05, 3.0, 0.05, "suffix:s") var fade_time: float = 0.4
@export_range(0.5, 60.0, 0.5, "suffix:s") var hold_time: float = 10.0

var _tween: Tween

@onready var _root: Control = $Root
@onready var _key: KeyGlyph = %Key
@onready var _label: Label = %Label


func _ready() -> void:
	hide()


func offer(text: String) -> void:
	_label.text = text
	_refresh_key()
	_restart_tween()
	_root.modulate.a = 0.0
	show()
	_tween.tween_interval(maxf(delay, 0.01))
	_tween.tween_property(_root, ^"modulate:a", 1.0, fade_time)
	_tween.tween_interval(hold_time)
	_tween.tween_property(_root, ^"modulate:a", 0.0, fade_time)
	_tween.tween_callback(hide)


## Rời ký ức: cất ngay cùng lúc mực loang
func withdraw() -> void:
	if not visible:
		return
	_restart_tween()
	_tween.tween_property(_root, ^"modulate:a", 0.0, fade_time)
	_tween.tween_callback(hide)


func _restart_tween() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()


## Đọc lúc hiện: người chơi có thể đã đổi phím, hoặc đang chơi cảm ứng
func _refresh_key() -> void:
	_key.text = TutorialData.get_action_key_name(action)
	_key.icon = null
	if TouchControls.is_touch_mode() and TouchControls.get_layout() != null:
		var button: TouchButtonData = TouchControls.get_layout().find_button(action)
		if button != null:
			_key.icon = button.icon
