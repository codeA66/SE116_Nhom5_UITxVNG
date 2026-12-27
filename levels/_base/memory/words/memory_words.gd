class_name MemoryWords
extends CanvasLayer
## Một câu nói lớn giữa màn trước khi vào ký ức: chữ loang ra như mực, đứng lại đủ đọc, rồi mờ dần đè lên màn mực.
## Cùng kiểu chữ với tên khu (AreaTitle) nhưng không dính lịch sử khu đã tới. Ẩn hẳn khi không dùng.

const REVEAL: StringName = &"reveal"
## Quá nửa bề ngang màn: mép mực đi hết qua chữ cuối
const REVEAL_END: float = 0.62

@export_range(8, 200, 1) var font_size: int = 88

@export_group("Nhịp")
@export_range(0.05, 5.0, 0.05, "suffix:s") var reveal_time: float = 0.8
## Giữ câu cho người chơi đọc xong mới loang mực
@export_range(0.0, 10.0, 0.05, "suffix:s") var hold_time: float = 1.2
## Mờ dần trong lúc mực đang loang
@export_range(0.05, 5.0, 0.05, "suffix:s") var fade_time: float = 0.9

var _material: ShaderMaterial

@onready var _root: Control = $Root
@onready var _label: Label = $Root/Label


func _ready() -> void:
	_material = _label.material as ShaderMaterial
	_label.add_theme_font_size_override(&"font_size", font_size)
	hide()


## Hiện câu nói; trả về khi đã đọc xong (chữ còn tự mờ tiếp)
func speak(text: String) -> void:
	_label.text = text
	_material.set_shader_parameter(REVEAL, 0.0)
	_root.modulate.a = 0.0
	show()
	var tween: Tween = create_tween()
	tween.tween_property(_root, ^"modulate:a", 1.0, reveal_time * 0.4)
	tween.parallel().tween_method(_set_reveal, 0.0, REVEAL_END, reveal_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_interval(hold_time)
	await tween.finished
	var fade: Tween = create_tween()
	fade.tween_property(_root, ^"modulate:a", 0.0, fade_time)
	fade.tween_callback(hide)


func _set_reveal(value: float) -> void:
	_material.set_shader_parameter(REVEAL, value)
