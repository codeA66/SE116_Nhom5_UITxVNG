class_name TouchJoystick
extends Control
## Cần điều khiển nổi: đặt ngón ở đâu trong vùng trái màn hình thì gốc cần nằm đó, kéo ra là đi. Thả tay thì cần về
## chỗ nghỉ. Chỉ vẽ lại khi ngón tay di chuyển; không _process.

const JADE := Color("#50f4be")
const LIGHT := Color("#deffdc")
const RIM_RADIUS: float = 0.81
const RIM_STEPS: int = 28
const RIM_HALF_ANGLE: float = PI * 0.235

var _layout: TouchLayoutData
var _rest: Vector2 = Vector2.ZERO
var _center: Vector2 = Vector2.ZERO
var _knob: Vector2 = Vector2.ZERO
var _active: bool = false
var _crescent: PackedVector2Array = PackedVector2Array()
var _trail: PackedVector2Array = PackedVector2Array([
	Vector2(-0.18, 0.0), Vector2(0.03, -0.07), Vector2(0.24, -0.11),
	Vector2(0.46, -0.10), Vector2(0.68, -0.17), Vector2(1.0, -0.30),
	Vector2(0.95, 0.20), Vector2(0.74, 0.16), Vector2(0.52, 0.09),
	Vector2(0.30, 0.02), Vector2(0.08, -0.01)
])


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_process(false)


func setup(layout_data: TouchLayoutData) -> void:
	_layout = layout_data
	name = "Joystick"
	# Dựng một lần trong hệ trục hướng phải, khi kéo chỉ xoay và co giãn.
	_crescent.resize(RIM_STEPS * 2)
	for i: int in range(RIM_STEPS + 1):
		var step: float = 2.0 * i / RIM_STEPS - 1.0
		var axis: Vector2 = Vector2.from_angle(step * RIM_HALF_ANGLE)
		var width: float = (1.0 - step * step) * 0.046
		_crescent[i] = axis * (1.0 + width)
		if i > 0 and i < RIM_STEPS:
			_crescent[RIM_STEPS * 2 - i] = axis * (1.0 - width)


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
	var idle := Color(1, 1, 1, _layout.joystick_idle_alpha)
	var base_frame := _layout.joystick_base_frame
	if base_frame:
		var base_size := Vector2.ONE * _layout.joystick_radius * 2.0 * _layout.frame_scale
		draw_texture_rect(base_frame, Rect2(_center - base_size * 0.5, base_size), false,
				Color.WHITE if _active else idle)
	else:
		var base := _layout.fill_color
		var ring := _layout.ring_color
		if not _active:
			base.a *= _layout.joystick_idle_alpha
			ring.a *= _layout.joystick_idle_alpha
		draw_circle(_center, _layout.joystick_radius, base)
		draw_arc(_center, _layout.joystick_radius, 0.0, TAU, 56, ring, 2.5, true)
	if _active and not _knob.is_equal_approx(_center):
		_draw_direction(_knob - _center)
	var knob_frame := _layout.joystick_knob_frame
	if knob_frame:
		var knob_size := Vector2.ONE * _layout.knob_radius * 2.0 * _layout.frame_scale
		draw_texture_rect(knob_frame, Rect2(_knob - knob_size * 0.5, knob_size), false,
				_layout.held_tint if _active else idle)
	else:
		var ring_idle := _layout.ring_color
		ring_idle.a *= _layout.joystick_idle_alpha
		draw_circle(_knob, _layout.knob_radius, _layout.accent_color if _active else ring_idle)


func _draw_direction(offset: Vector2) -> void:
	var reach: float = offset.length()
	var angle: float = offset.angle()
	var strength: float = smoothstep(0.0, 0.68, reach / _layout.joystick_radius)
	var rim: float = _layout.joystick_radius
	if _layout.joystick_base_frame:
		rim *= _layout.frame_scale * RIM_RADIUS
	# Đặt hào quang sau viên ngọc, vệt sáng vẫn trỏ đúng hướng khi chạm mép.
	draw_set_transform(_center, angle, Vector2.ONE * rim)
	draw_arc(Vector2.ZERO, 1.0, -RIM_HALF_ANGLE, RIM_HALF_ANGLE, RIM_STEPS, Color(JADE, 0.16 * strength), 0.19, true)
	draw_colored_polygon(_crescent, Color(JADE, strength))
	draw_set_transform(_center, angle, Vector2(rim * 0.99, rim * 0.93))
	draw_colored_polygon(_crescent, Color(LIGHT, 0.78 * strength))
	draw_set_transform(_center, angle, Vector2(reach, reach * 1.65))
	draw_colored_polygon(_trail, Color(JADE, 0.23 * strength))
	draw_set_transform(_center, angle, Vector2.ONE * reach)
	draw_colored_polygon(_trail, Color(JADE, 0.88 * strength))
	draw_set_transform(_center, angle, Vector2(reach, reach * 0.5))
	draw_colored_polygon(_trail, Color(LIGHT, 0.9 * strength))
	draw_set_transform(Vector2.ZERO)
