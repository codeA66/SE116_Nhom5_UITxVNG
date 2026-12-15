class_name LevelGem
extends Control
## Chấm cấp dùng chung cho thẻ và bảng chi tiết, không tạo hình đa giác mỗi lần vẽ.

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
	var radius: float = maxf(half_height * 0.72, 0.5)
	if gem_state == GemState.LOCKED:
		canvas.draw_arc(center, radius, 0.0, TAU, 24, Color(faint, 0.72), 1.0, true)
		return
	canvas.draw_circle(center, radius, gem_color, true, -1.0, true)
	if gem_state == GemState.CURRENT:
		canvas.draw_arc(center, half_height, -PI * 0.92, PI * 0.84, 24, gem_color, 1.0, true)
