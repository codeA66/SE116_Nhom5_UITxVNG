class_name InkStroke
extends Control
## Một vệt bút lông kéo giãn đủ khung, lộ ra theo chiều ngang: head = mép đầu bút (0..1), tail = mép đuôi (0..1).
## Quét vào: head 0 -> 1. Quét đi: tail 0 -> 1 (vệt rút về phía đầu bút như bút nhấc lên). Dùng làm nền banner,
## nền gợi ý phím, nét kẻ. Chỉ vẽ lại khi head / tail / màu đổi; không có _process.

@export var texture: Texture2D:
	set(value):
		texture = value
		queue_redraw()
@export var tint: Color = Color.WHITE:
	set(value):
		tint = value
		queue_redraw()
## Mép đang mọc / đang rút mềm dần trong bấy nhiêu phần bề ngang (0 = cắt thẳng như kéo)
@export_range(0.0, 0.5, 0.01) var feather: float = 0.15:
	set(value):
		feather = value
		queue_redraw()
## Mọc từ giữa ra hai bên (nét kẻ dưới tiêu đề): head = phần đã lộ, tail không dùng
@export var from_center: bool = false:
	set(value):
		from_center = value
		queue_redraw()
## Quét từ phải sang trái (lật vệt)
@export var mirrored: bool = false:
	set(value):
		mirrored = value
		queue_redraw()
@export_range(0.0, 1.0) var head: float = 1.0:
	set(value):
		head = clampf(value, 0.0, 1.0)
		queue_redraw()
@export_range(0.0, 1.0) var tail: float = 0.0:
	set(value):
		tail = clampf(value, 0.0, 1.0)
		queue_redraw()

# Mảng dùng lại cho dải mép mềm: _draw chạy mỗi khung lúc tween nên không cấp phát mới
var _quad_points: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _quad_uvs: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _quad_colors: PackedColorArray = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var low: float = 0.5 - head * 0.5 if from_center else tail
	var high: float = 0.5 + head * 0.5 if from_center else head
	if texture == null or high <= low or size.x <= 0.0 or size.y <= 0.0:
		return
	if mirrored:
		# Lật quanh tâm khung: vệt mọc từ phải sang trái
		draw_set_transform(Vector2(size.x, 0.0), 0.0, Vector2(-1.0, 1.0))
	# Mép nào còn đang chạy (chưa chạm biên) thì mềm dần; vệt đã đủ thì vẽ một lần như ảnh gốc
	var soft_low: float = minf(feather, high - low) if low > 0.0 else 0.0
	var soft_high: float = minf(feather, high - low - soft_low) if high < 1.0 else 0.0
	_slice(low + soft_low, high - soft_high)
	# Mép mềm: một dải với alpha nội suy theo đỉnh (mượt, không bậc thang)
	if soft_high > 0.0:
		_fade(high - soft_high, high, 1.0, 0.0)
	if soft_low > 0.0:
		_fade(low, low + soft_low, 0.0, 1.0)
	if mirrored:
		draw_set_transform(Vector2.ZERO)


## Vẽ phần vệt từ from đến to (0..1 theo bề ngang), đậm đủ
func _slice(from: float, to: float) -> void:
	if to <= from:
		return
	var source_width: float = texture.get_width()
	var src: Rect2 = Rect2(source_width * from, 0.0, source_width * (to - from), texture.get_height())
	var dest: Rect2 = Rect2(size.x * from, 0.0, size.x * (to - from), size.y)
	draw_texture_rect_region(texture, dest, src, tint)


## Vẽ phần vệt from..to với độ đậm chuyển dần từ alpha_from sang alpha_to
func _fade(from: float, to: float, alpha_from: float, alpha_to: float) -> void:
	var left: float = size.x * from
	var right: float = size.x * to
	_quad_points[0] = Vector2(left, 0.0)
	_quad_points[1] = Vector2(right, 0.0)
	_quad_points[2] = Vector2(right, size.y)
	_quad_points[3] = Vector2(left, size.y)
	_quad_uvs[0] = Vector2(from, 0.0)
	_quad_uvs[1] = Vector2(to, 0.0)
	_quad_uvs[2] = Vector2(to, 1.0)
	_quad_uvs[3] = Vector2(from, 1.0)
	var start: Color = Color(tint, tint.a * alpha_from)
	var end: Color = Color(tint, tint.a * alpha_to)
	_quad_colors[0] = start
	_quad_colors[1] = end
	_quad_colors[2] = end
	_quad_colors[3] = start
	draw_polygon(_quad_points, _quad_colors, _quad_uvs, texture)
