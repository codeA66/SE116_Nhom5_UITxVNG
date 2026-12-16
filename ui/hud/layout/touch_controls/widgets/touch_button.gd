class_name TouchButton
extends Control
## Một nút cảm ứng tròn. Chỉ lo hình (vẽ bằng _draw, vẽ lại khi đổi trạng thái) và vùng chạm; việc bấm action do
## TouchControls làm theo TouchButtonData.kind. Chỉ xử lý khi hồi chiêu hoặc đang lóe sáng.

## Vùng chạm rộng hơn hình một chút cho dễ trúng ngón tay
const HIT_SLOP: float = 1.15
const ICON_RATIO: float = 0.55
const KNOB_RATIO: float = 0.32
const STRIKE_ACTION: StringName = &"attack"
const FLASH_TIME: float = 0.36
const GLINT_PEAK: float = 0.32
const BLADE_TIP := Vector2(0.77, -0.81)
const BLADE_GUARD := Vector2(-0.24, 0.19)
const AMBER := Color("#ff932d")
const IVORY := Color("#fff9d5")
const SWEEP_STEPS: int = 32

var data: TouchButtonData

var _layout: TouchLayoutData
var _held: bool = false
var _knob: Vector2 = Vector2.ZERO
var _cooldown_left: float = 0.0
var _cooldown_total: float = 0.0
var _flash_left: float = 0.0
var _sweep: PackedVector2Array
var _star: PackedVector2Array
var _halo: GradientTexture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Dự án mặc định lọc nearest; khung/biểu tượng bị co nhiều cỡ nên cần lọc mượt có mipmap
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_process(false)


func _process(delta: float) -> void:
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	_flash_left = maxf(_flash_left - delta, 0.0)
	queue_redraw()
	if _cooldown_left <= 0.0 and _flash_left <= 0.0:
		set_process(false)


func setup(button_data: TouchButtonData, layout_data: TouchLayoutData) -> void:
	data = button_data
	_layout = layout_data
	name = "Button_%s" % data.action
	if data.action == STRIKE_ACTION:
		_build_strike_shapes()


## Đặt nút theo điểm neo (tỉ lệ màn hình) + lệch
func place(viewport_size: Vector2) -> void:
	size = Vector2.ONE * data.radius * 2.0
	position = viewport_size * data.anchor + data.offset - size * 0.5


func get_center() -> Vector2:
	return position + size * 0.5


func contains(point: Vector2) -> bool:
	var reach := data.radius * HIT_SLOP
	return point.distance_squared_to(get_center()) <= reach * reach


func set_held(value: bool) -> void:
	if value and not _held and data.action == STRIKE_ACTION:
		# Chạm nhanh vẫn chạy trọn vệt chém. Giữ ngón không kích hoạt lại.
		_flash_left = FLASH_TIME
		set_process(true)
	_held = value
	if not value:
		_knob = Vector2.ZERO
	queue_redraw()


## Độ lệch kéo (-1..1) để vẽ chấm ngắm trong nút
func set_knob(offset: Vector2) -> void:
	_knob = offset
	queue_redraw()


func start_cooldown(duration: float) -> void:
	if duration <= 0.0:
		return
	_cooldown_total = duration
	_cooldown_left = duration
	set_process(true)
	queue_redraw()


func is_cooling_down() -> bool:
	return _cooldown_left > 0.0


func _draw() -> void:
	var center := size * 0.5
	var radius := data.radius
	var press := _layout.held_scale if _held else 1.0
	var frame := data.frame if data.frame else _layout.button_frame
	if frame:
		var frame_size := Vector2.ONE * radius * 2.0 * _layout.frame_scale * press
		draw_texture_rect(frame, Rect2(center - frame_size * 0.5, frame_size), false,
				_layout.held_tint if _held else Color.WHITE)
	else:
		var fill := _layout.fill_color.lightened(0.25) if _held else _layout.fill_color
		draw_circle(center, radius, fill)
		draw_arc(center, radius - 1.5, 0.0, TAU, 48, _layout.accent_color if _held else _layout.ring_color, 3.0, true)
	var tint := Color(1, 1, 1, 0.45) if is_cooling_down() else Color.WHITE
	if data.icon:
		var icon_ratio: float = ICON_RATIO
		if data.action == STRIKE_ACTION:
			icon_ratio *= _layout.frame_scale
		var icon_size := Vector2.ONE * radius * 2.0 * icon_ratio * press
		draw_texture_rect(data.icon, Rect2(center - icon_size * 0.5, icon_size), false, tint)
		if _flash_left > 0.0:
			_draw_strike(center, icon_size.x * 0.5, radius * _layout.frame_scale * press)
	else:
		_draw_glyph(center, radius * ICON_RATIO * press, tint)
	if is_cooling_down():
		var ratio := _cooldown_left / maxf(_cooldown_total, 0.0001)
		draw_arc(center, radius * 0.5, -PI * 0.5, -PI * 0.5 + TAU * ratio, 40, Color(0, 0, 0, 0.55), radius, false)
	if _held and data.kind != TouchButtonData.Kind.TAP:
		draw_circle(center + _knob * radius * (1.0 - KNOB_RATIO), radius * KNOB_RATIO, _layout.accent_color)
	if not data.caption.is_empty():
		var font := get_theme_default_font()
		var font_size := int(radius * 0.36)
		var text := tr(data.caption)
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(font, Vector2(center.x - width * 0.5, size.y + font_size + 2.0), text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, _layout.ring_color)


func _build_strike_shapes() -> void:
	_halo = GradientTexture2D.new()
	_halo.width = 64
	_halo.height = 64
	_halo.fill = GradientTexture2D.FILL_RADIAL
	_halo.fill_from = Vector2(0.5, 0.5)
	_halo.fill_to = Vector2(1.0, 0.5)
	_halo.gradient = Gradient.new()
	_halo.gradient.colors = PackedColorArray([IVORY, Color(AMBER, 0.0)])
	_halo.gradient.add_point(0.22, Color(AMBER, 0.62))
	_halo.gradient.add_point(0.56, Color(AMBER, 0.18))
	_star = PackedVector2Array([
		Vector2.UP, Vector2(0.1, -0.12), Vector2.RIGHT, Vector2(0.1, 0.12),
		Vector2.DOWN, Vector2(-0.1, 0.12), Vector2.LEFT, Vector2(-0.1, -0.12)
	])
	# Hai đầu mảnh dần theo cung đuôi cáo. Dùng lại cùng hình cho mọi lần bấm.
	_sweep.resize(SWEEP_STEPS * 2)
	for i: int in range(SWEEP_STEPS + 1):
		var t: float = float(i) / SWEEP_STEPS
		var ray: Vector2 = Vector2.from_angle(lerpf(0.18, 2.18, t))
		var width: float = sin(t * PI) * 0.033
		_sweep[i] = ray * (1.0 + width)
		if i > 0 and i < SWEEP_STEPS:
			_sweep[SWEEP_STEPS * 2 - i] = ray * (1.0 - width)


func _draw_strike(center: Vector2, blade: float, extent: float) -> void:
	var t: float = 1.0 - _flash_left / FLASH_TIME
	var travel: float = 1.0 - pow(1.0 - minf(t / GLINT_PEAK, 1.0), 2.0)
	var fade: float = 1.0 - smoothstep(GLINT_PEAK, 1.0, t)
	var flare: float = (0.32 + 0.68 * travel) * fade
	var point: Vector2 = center + BLADE_GUARD.lerp(BLADE_TIP, travel) * blade
	# Vệt mực cam ôm mép dưới, tách dần khỏi đuôi khi tan.
	var angle: float = lerpf(1.62, 0.27, 1.0 - pow(1.0 - t, 3.0))
	var span: float = extent * lerpf(0.85, 1.08, t)
	draw_set_transform(center, angle, Vector2.ONE * span)
	draw_colored_polygon(_sweep, Color(AMBER, fade))
	draw_set_transform(center, angle + 0.09, Vector2.ONE * span * 0.98)
	draw_colored_polygon(_sweep, Color(IVORY, flare))
	draw_set_transform(Vector2.ZERO)
	var shine: float = blade * 0.62 * flare
	var glow: Vector2 = Vector2.ONE * shine * 1.35
	draw_texture_rect(_halo, Rect2(point - glow, glow * 2.0), false, Color(Color.WHITE, fade))
	# Hai đốm tách khỏi vệt quét, không dựng hệ hạt riêng cho một nút.
	for i: int in 2:
		var ray: Vector2 = Vector2.from_angle(2.52 - i * 0.24 - t * 0.38)
		var spark: Vector2 = center + ray * extent * (0.92 + t * (0.34 - i * 0.11))
		var halo: Vector2 = Vector2.ONE * shine * (0.36 - i * 0.1)
		draw_texture_rect(_halo, Rect2(spark - halo, halo * 2.0), false, Color(Color.WHITE, fade))
		draw_circle(spark, halo.x * 0.22, Color(IVORY, flare), true, -1.0, true)
	draw_set_transform(point, -0.28 + t * 0.48, Vector2(1.24, 0.95) * shine)
	draw_colored_polygon(_star, Color(IVORY, fade))
	draw_set_transform(point, PI * 0.25, Vector2.ONE * shine * 0.63)
	draw_colored_polygon(_star, Color(Color.WHITE, fade))
	draw_set_transform(Vector2.ZERO)


## Hình vẽ tay cho nút chưa có biểu tượng
func _draw_glyph(center: Vector2, extent: float, tint: Color) -> void:
	var color := _layout.ring_color * tint
	var width := maxf(extent * 0.16, 2.0)
	match data.glyph:
		TouchButtonData.Glyph.DASH:
			for step in 2:
				var x := center.x - extent * 0.45 + step * extent * 0.5
				draw_polyline(PackedVector2Array([Vector2(x, center.y - extent * 0.5), Vector2(x + extent * 0.4, center.y),
						Vector2(x, center.y + extent * 0.5)]), color, width, true)
		TouchButtonData.Glyph.INTERACT:
			draw_arc(center, extent * 0.55, 0.0, TAU, 32, color, width, true)
			draw_circle(center, extent * 0.18, color)
		TouchButtonData.Glyph.PAUSE:
			for side: float in [-1.0, 1.0]:
				draw_line(center + Vector2(side * extent * 0.25, -extent * 0.45), center + Vector2(side * extent * 0.25, extent * 0.45), color, width)
		TouchButtonData.Glyph.BAG:
			draw_rect(Rect2(center - Vector2(extent * 0.5, extent * 0.3), Vector2(extent, extent * 0.8)), color, false, width)
			draw_arc(center - Vector2(0, extent * 0.3), extent * 0.25, PI, TAU, 16, color, width, true)
		TouchButtonData.Glyph.STAR:
			var points := PackedVector2Array()
			for i in 10:
				var angle := -PI * 0.5 + i * PI / 5.0
				points.append(center + Vector2.from_angle(angle) * extent * (0.6 if i % 2 == 0 else 0.26))
			draw_colored_polygon(points, color)
