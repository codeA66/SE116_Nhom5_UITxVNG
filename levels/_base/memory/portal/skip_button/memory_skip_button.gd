class_name MemorySkipButton
extends CanvasLayer
## Nút "Giữ để bỏ qua" ở góc phải trên, hiện suốt lúc ở trong ký ức. Cùng kiểu với nút của tranh mở đầu (StoryIntro):
## giữ đủ hold_time thì vòng tròn đầy và phát held; nhả sớm thì về 0, nên lỡ bấm trúng không mất ký ức.
## Không nhận focus: phím cách, Enter là phím chơi, không được kích hoạt nút.
## Hiệu năng: không có _process, chỉ vẽ lại vòng trong lúc giữ.

signal held
## Ngón tay / chuột đang đè lên nút: nơi dùng chặn đòn đánh vì chuột trái cũng là nút đánh
signal press_changed(pressed: bool)

const RING_STEPS: int = 40

@export_range(0.1, 5.0, 0.05, "suffix:s") var hold_time: float = 1.0
@export_range(0.05, 3.0, 0.05, "suffix:s") var fade_time: float = 0.4
@export_group("Vòng tròn")
@export_range(0.5, 10.0, 0.5, "suffix:px") var ring_width: float = 2.5
@export var ring_track: Color = Color("#595962")
@export var ring_fill: Color = Color("#f3cb8a")
@export_group("Cảm ứng")
## Hạ nút xuống bấy nhiêu để không đè lên nút Túi đồ và Tạm dừng ở cùng góc
@export_range(0.0, 300.0, 1.0, "suffix:px") var touch_drop: float = 80.0

var _progress: float = 0.0
var _pressed: bool = false
var _hold: Tween
var _fade: Tween

@onready var _root: Control = $Root
@onready var _button: Button = %Button
@onready var _ring: Control = %Ring
@onready var _top: float = _button.offset_top


func _ready() -> void:
	hide()
	_button.disabled = true
	_button.button_down.connect(_begin_hold)
	_button.button_up.connect(_cancel_hold)
	_ring.draw.connect(_draw_ring)
	TouchControls.mode_changed.connect(_place.unbind(1))


func _notification(what: int) -> void:
	# Mở menu hay rời cửa sổ giữa chừng thì không nhận được lúc nhả nút
	if (what == NOTIFICATION_PAUSED or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT) and is_node_ready():
		_cancel_hold()


func offer(text: String) -> void:
	_button.text = text
	_button.disabled = false
	_place()
	_set_progress(0.0)
	_root.modulate.a = 0.0
	show()
	_fade_to(1.0)


## Rời ký ức: cất ngay cùng lúc mực loang
func withdraw() -> void:
	if not visible:
		return
	_button.disabled = true
	_stop_hold()
	_fade_to(0.0)
	_fade.tween_callback(hide)


func _begin_hold() -> void:
	_stop_hold()
	_set_pressed(true)
	_hold = create_tween()
	_hold.tween_method(_set_progress, 0.0, 1.0, hold_time)
	_hold.tween_callback(_complete)


func _complete() -> void:
	_stop_hold()
	held.emit()
	# Chưa bỏ qua được (cáo vừa gục): nút vẫn còn đó, vòng về 0 để giữ lại lần nữa
	if not _button.disabled:
		_set_progress(0.0)


func _cancel_hold() -> void:
	if _button.disabled:
		return
	_stop_hold()
	_set_progress(0.0)


func _stop_hold() -> void:
	if _hold != null:
		_hold.kill()
		_hold = null
	_set_pressed(false)


func _set_pressed(value: bool) -> void:
	if _pressed == value:
		return
	_pressed = value
	press_changed.emit(value)


func _set_progress(value: float) -> void:
	_progress = value
	_ring.queue_redraw()


func _fade_to(alpha: float) -> void:
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(_root, ^"modulate:a", alpha, fade_time)


func _place() -> void:
	var height: float = _button.offset_bottom - _button.offset_top
	_button.offset_top = _top + (touch_drop if TouchControls.is_touch_mode() else 0.0)
	_button.offset_bottom = _button.offset_top + height


func _draw_ring() -> void:
	var center: Vector2 = _ring.size * 0.5
	var radius: float = minf(center.x, center.y) - ring_width
	_ring.draw_arc(center, radius, 0.0, TAU, RING_STEPS, ring_track, ring_width, true)
	if _progress > 0.0:
		var start: float = -PI * 0.5
		_ring.draw_arc(center, radius, start, start + TAU * _progress, RING_STEPS, ring_fill, ring_width, true)
