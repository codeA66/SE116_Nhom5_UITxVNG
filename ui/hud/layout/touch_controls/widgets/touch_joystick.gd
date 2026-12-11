class_name TouchJoystick
extends Control
## Cần điều khiển nổi: đặt ngón ở đâu trong vùng trái màn hình thì gốc cần nằm đó, kéo ra là đi. Thả tay thì cần về
## chỗ nghỉ. Chỉ vẽ lại khi ngón tay di chuyển; không _process.

var _layout: TouchLayoutData
var _rest: Vector2 = Vector2.ZERO
var _center: Vector2 = Vector2.ZERO
var _knob: Vector2 = Vector2.ZERO
var _active: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func setup(layout_data: TouchLayoutData) -> void:
	_layout = layout_data
	name = "Joystick"


func place(viewport_size: Vector2) -> void:
	position = Vector2.ZERO
	size = viewport_size
	_rest = viewport_size * _layout.joystick_anchor + _layout.joystick_offset
	if not _active:
		_center = _rest
		_knob = _rest
	queue_redraw()


func get_rest_center() -> Vector2:
	return _rest


func is_active() -> bool:
	return _active


## Điểm chạm có nằm trong vùng nhận cần điều khiển (phần trái, bỏ dải trên cùng)
func accepts(point: Vector2) -> bool:
	return point.x <= size.x * _layout.joystick_area_width and point.y >= size.y * _layout.joystick_area_top


func begin(point: Vector2) -> void:
	_active = true
	_center = point
	_knob = point
	queue_redraw()


## Trả về lực theo trục màn hình, dài tối đa 1 (x phải, y xuống)
func drag(point: Vector2) -> Vector2:
	var value := ((point - _center) / _layout.joystick_radius).limit_length(1.0)
	_knob = _center + value * _layout.joystick_radius
	queue_redraw()
	return value


func end() -> void:
	_active = false
	_center = _rest
	_knob = _rest
	queue_redraw()


func _draw() -> void:
	var base := _layout.fill_color
	var ring := _layout.ring_color
	if not _active:
		base.a *= 0.6
		ring.a *= 0.6
	draw_circle(_center, _layout.joystick_radius, base)
	draw_arc(_center, _layout.joystick_radius, 0.0, TAU, 56, ring, 2.5, true)
	draw_circle(_knob, _layout.knob_radius, _layout.accent_color if _active else ring)
