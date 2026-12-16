class_name LevelGem
extends Control
## Ngọc cấp dùng chung cho thẻ và bảng chi tiết.

## Không đặt tên "State": trùng class State của state machine
enum GemState { LOCKED, OWNED, CURRENT }

const HALO_SCALE: float = 2.1

var state: GemState = GemState.LOCKED
var color: Color = Color.WHITE
var locked_color: Color = Color(1, 1, 1, 0.4)
var gem_size: float = 9.0
## Vẽ nét nối lên viên phía trên (lộ trình dọc); độ dài tính từ mép trên Control
var link_above: float = 0.0
var link_color: Color = Color(1, 1, 1, 0.3)


func setup(gem_state: GemState, gem_color: Color, faint: Color, half_height: float) -> void:
	state = gem_state
	color = gem_color
	locked_color = faint
	gem_size = half_height
	custom_minimum_size = Vector2(half_height * HALO_SCALE * 2.0, half_height * 2.6)
	queue_redraw()


func _draw() -> void:
	var center := Vector2(size.x * 0.5, minf(size.y * 0.5, gem_size * 1.6))
	if link_above > 0.0:
		draw_line(Vector2(center.x, -link_above), Vector2(center.x, center.y - gem_size * 1.2), link_color, 1.5, true)
	draw_gem(self, center, gem_size, state, color, locked_color)


## Vẽ một viên ngọc lên canvas bất kỳ (thẻ nguyên tố dùng trực tiếp, không cần tạo node)

static func draw_gem(canvas: CanvasItem, center: Vector2, half_height: float, gem_state: GemState, gem_color: Color, faint: Color) -> void:
	var up: Vector2 = Vector2.UP * half_height
	var right: Vector2 = Vector2.RIGHT * half_height * 0.9
	if gem_state == GemState.LOCKED:
		canvas.draw_polyline(PackedVector2Array([center + up, center + right, center - up, center - right, center + up]), faint, 1.2, true)
		return
	canvas.draw_colored_polygon(PackedVector2Array([center + up, center + right, center - up, center - right]), gem_color.darkened(0.24))
	canvas.draw_colored_polygon(PackedVector2Array([center + up, center + right, center, center - right]), gem_color)
	var gleam: float = 0.82 if gem_state == GemState.CURRENT else 0.5
	canvas.draw_colored_polygon(PackedVector2Array([center + up, center, center - right]), gem_color.lightened(gleam))
