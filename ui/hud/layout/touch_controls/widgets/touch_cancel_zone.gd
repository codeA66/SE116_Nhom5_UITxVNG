class_name TouchCancelZone
extends Control
## Ô Huỷ: chỉ hiện lúc đang ngắm. Thả ngón ở đây thì không dùng kỹ năng.

var _layout: TouchLayoutData
var _hot: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_process(false)
	visible = false


func setup(layout_data: TouchLayoutData) -> void:
	_layout = layout_data
	name = "CancelZone"


func place(viewport_size: Vector2) -> void:
	size = Vector2.ONE * _layout.cancel_radius * 2.0
	position = viewport_size * _layout.cancel_anchor + _layout.cancel_offset - size * 0.5


func get_center() -> Vector2:
	return position + size * 0.5


func contains(point: Vector2) -> bool:
	return point.distance_squared_to(get_center()) <= _layout.cancel_radius * _layout.cancel_radius


func set_hot(value: bool) -> void:
	if _hot == value:
		return
	_hot = value
	queue_redraw()


func is_hot() -> bool:
	return _hot


func open() -> void:
	_hot = false
	visible = true
	queue_redraw()


func close() -> void:
	visible = false


func _draw() -> void:
	var center := size * 0.5
	var radius := _layout.cancel_radius
	if _layout.cancel_frame:
		# Ngón đang ở trên ô thì ô phóng to và sáng lên, báo thả tay là huỷ
		var grow := 1.0 / _layout.held_scale if _hot else 1.0
		var frame_size := Vector2.ONE * radius * 2.0 * _layout.frame_scale * grow
		draw_texture_rect(_layout.cancel_frame, Rect2(center - frame_size * 0.5, frame_size), false,
				_layout.held_tint if _hot else Color.WHITE)
		return
	var color := _layout.cancel_color
	var fill := _layout.fill_color
	if _hot:
		fill = Color(color, 0.55)
	draw_circle(center, radius, fill)
	draw_arc(center, radius - 1.5, 0.0, TAU, 40, color, 3.0, true)
	var arm := radius * 0.32
	draw_line(center - Vector2(arm, arm), center + Vector2(arm, arm), color, 4.0, true)
	draw_line(center + Vector2(-arm, arm), center + Vector2(arm, -arm), color, 4.0, true)
