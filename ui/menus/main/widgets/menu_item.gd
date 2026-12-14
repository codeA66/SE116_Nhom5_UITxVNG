class_name MenuItem
extends Button
## Mục menu kiểu Death's Door: chưa chọn thì chữ mờ; chọn thì chữ sáng, hai hạt kim cương trượt vào hai bên
## và nét gạch mảnh mở rộng dưới chữ. Chuột lướt qua = chọn, nên chuột / phím / tay cầm dùng chung một trạng thái focus.

const TEXT_COLORS: Array[StringName] = [&"font_color", &"font_focus_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color"]
## Mốc 1.0 bắt đầu chuyển màn, phần dư dành cho vệt sáng tan.
const IMPACT_PHASE: float = 0.42
const END_PHASE: float = 1.7
const SIDES: Array[int] = [-1, 1]
const SPARK_COUNT: int = 12
const LIGHT: Color = Color(1.0, 0.87, 0.62)

@export var accent_color: Color = Color(0.86, 0.82, 0.7)
@export_range(1.0, 20.0, 0.5) var ornament_size: float = 5.0
## Khoảng cách hạt trang trí tới mép chữ (px)
@export_range(0.0, 120.0, 1.0) var ornament_gap: float = 18.0
## Hạt trượt vào từ xa bấy nhiêu px khi được chọn
@export_range(0.0, 80.0, 1.0) var ornament_travel: float = 14.0
@export_range(0.01, 1.0, 0.01) var glow_time: float = 0.18
@export var show_underline: bool = true
## Bật: hạt trang trí đặt theo bề ngang cả nút (ô hồ sơ) thay vì theo bề ngang chữ
@export var span_full_width: bool = false
## Ô đang chọn (span_full_width): độ đậm dải sáng nền + hai nét mảnh trên dưới
@export_range(0.0, 1.0, 0.01) var band_alpha: float = 0.1

static var _halo: GradientTexture2D

var _glow: float = 0.0
var _tween: Tween
var _motion: Tween
var _press: float = 0.0
var _phase: float = 0.0
var _locked: bool = false
var _distance: int = 0
var _drawing_label: bool = false
var _ink: Color


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_entered.connect(_on_mouse_entered)
	focus_entered.connect(_animate_glow.bind(1.0))
	focus_exited.connect(_animate_glow.bind(0.0))


func _draw() -> void:
	if _glow <= 0.001 and not _drawing_label:
		return
	var font: Font = get_theme_font(&"font")
	var font_size: int = get_theme_font_size(&"font_size")
	# Đo chữ đang hiện (đã dịch), không đo chữ gốc: tiếng Anh dài hơn thì hạt trang trí đè lên chữ
	var caption: String = tr(text)
	var text_width: float = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var center: Vector2 = size * 0.5
	if _drawing_label:
		_draw_feedback(font, font_size, caption, text_width * 0.5, center)
		return
	var color := accent_color
	color.a *= _glow
	var half := (size.x * 0.5 - ornament_size) if span_full_width else text_width * 0.5 + ornament_gap
	half += (1.0 - _glow) * ornament_travel
	_draw_diamond(Vector2(center.x - half, center.y), color)
	_draw_diamond(Vector2(center.x + half, center.y), color)
	if span_full_width:
		_draw_band(color)
	if show_underline and not span_full_width:
		var line_half := text_width * 0.5 * _glow
		var y := center.y + font_size * 0.62
		draw_line(Vector2(center.x - line_half, y), Vector2(center.x + line_half, y), color, 1.0, true)


## Chỉ màn chính bật phản hồi này. Ô hồ sơ và hộp thoại vẫn dùng Button gốc.
func enable_feedback() -> void:
	if not _halo:
		_halo = GradientTexture2D.new()
		_halo.width = 64
		_halo.height = 64
		_halo.fill = GradientTexture2D.FILL_RADIAL
		_halo.fill_from = Vector2(0.5, 0.5)
		_halo.fill_to = Vector2(1.0, 0.5)
		_halo.gradient = Gradient.new()
		_halo.gradient.colors = PackedColorArray([Color.WHITE, Color(Color.WHITE, 0.0)])
		_halo.gradient.add_point(0.35, Color(Color.WHITE, 0.37))
	button_down.connect(_animate_press.bind(1.0))
	button_up.connect(_animate_press.bind(0.0))
	mouse_entered.connect(_resume_press)
	mouse_exited.connect(_animate_press.bind(0.0))
	focus_exited.connect(_animate_press.bind(0.0))


func reset_feedback() -> void:
	if _motion:
		_motion.kill()
	if _tween:
		_tween.kill()
	_locked = false
	_distance = 0
	_phase = 0.0
	_press = 0.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	_set_custom_label(false)
	_set_glow(0.0)


func play_feedback(distance: int, duration: float) -> void:
	_locked = true
	_distance = distance
	if _motion:
		_motion.kill()
	if _tween:
		_tween.kill()
	_set_custom_label(true)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	_motion = create_tween()
	_motion.tween_method(_set_phase, 0.0, END_PHASE, duration * END_PHASE)


func _set_phase(value: float) -> void:
	_phase = value
	queue_redraw()


func _resume_press() -> void:
	if is_pressed():
		_animate_press(1.0)


func _animate_press(target: float) -> void:
	if _locked or (target == 0.0 and not _drawing_label):
		return
	if _motion:
		_motion.kill()
	_set_custom_label(true)
	_motion = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_motion.tween_method(_set_press, _press, target, glow_time * 0.75)
	if target == 0.0:
		_motion.tween_callback(_set_custom_label.bind(false))


func _set_press(value: float) -> void:
	_press = value
	queue_redraw()


## Co chữ trong lệnh vẽ để vùng nhận chuột giữ nguyên cả khi nhấn sát mép.
func _set_custom_label(enabled: bool) -> void:
	if _drawing_label == enabled:
		return
	_drawing_label = enabled
	if enabled:
		_ink = get_theme_color(&"font_focus_color" if _distance == 0 else &"font_color")
	for key: StringName in TEXT_COLORS:
		if enabled:
			add_theme_color_override(key, Color.TRANSPARENT)
		else:
			remove_theme_color_override(key)
	queue_redraw()


func _draw_feedback(font: Font, pixels: int, caption: String, half: float, center: Vector2) -> void:
	var baseline: float = roundf(font.get_ascent(pixels) - font.get_height(pixels) * 0.5)
	var tint: Color = _ink
	var zoom: Vector2 = Vector2.ONE
	if _distance != 0:
		var lag: float = (absi(_distance) - 1) * 0.12
		var retreat: float = smoothstep(lag, lag + 0.74, _phase)
		zoom *= 1.0 - 0.09 * retreat
		center.y += signi(_distance) * ornament_travel * 0.45 * retreat
		tint.a *= 1.0 - 0.85 * retreat
	else:
		var gather: float = smoothstep(0.0, IMPACT_PHASE, _phase)
		var age: float = maxf(0.0, _phase - IMPACT_PHASE)
		var squeeze: float = lerpf(_press, 1.0, gather) * (1.0 - smoothstep(0.0, 0.29, age))
		var rebound: float = sin(PI * clampf(age / 0.79, 0.0, 1.0))
		zoom += Vector2(0.06, 0.09) * rebound - Vector2(0.085, 0.14) * squeeze
		var flash: float = gather * (1.0 - smoothstep(0.1, 0.91, age))
		tint = tint.lerp(Color.WHITE, maxf(flash, squeeze * 0.58))
		_draw_charge(center, half, pixels, gather, squeeze)
		if _phase >= IMPACT_PHASE:
			_draw_release(center, half, pixels, age / (END_PHASE - IMPACT_PHASE))
	tint.a *= _label_alpha()
	draw_set_transform(center, 0.0, zoom)
	draw_string(font, Vector2(-half, baseline), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, tint)
	draw_set_transform(Vector2.ZERO)


func _label_alpha() -> float:
	return 1.0 - smoothstep(0.87, 1.19, _phase)


func _draw_charge(center: Vector2, half: float, pixels: int, gather: float, squeeze: float) -> void:
	var reach: float = (half + ornament_gap - squeeze * ornament_gap * 0.67) * (1.0 - gather * gather)
	if show_underline:
		var line: Vector2 = center + Vector2.DOWN * pixels * 0.62
		var edge: Vector2 = Vector2.RIGHT * half * (1.0 - squeeze * 0.085)
		draw_line(line - edge, line + edge, Color(accent_color, _label_alpha()), 1.0, true)
	if gather >= 1.0:
		return
	var tint: Color = accent_color.lerp(Color.WHITE, squeeze)
	for side: int in SIDES:
		var point: Vector2 = center + Vector2.RIGHT * side * reach
		_light(point, Vector2(19, 14), squeeze * 0.57)
		_light(point + Vector2.RIGHT * side * 12.0, Vector2(27, 2), gather * 0.77)
		_draw_diamond(point, tint)


func _draw_release(center: Vector2, half: float, pixels: int, t: float) -> void:
	var fade: float = (1.0 - t) * (1.0 - t)
	var spread: float = 1.0 - pow(1.0 - t, 3.0)
	var reach: float = minf(size.x * 0.52, half + pixels * 3.0) * spread
	_light(center, Vector2(half * 1.35, pixels * 1.28), fade * 0.5)
	_light(center, Vector2(reach, 3.0), fade * 0.5)
	# Vòng mực đứt nét, hai đầu lệch nhau khi tan.
	var radius: float = pixels * (0.18 + 2.45 * (1.0 - fade))
	var angle: float = -0.8 + t * 0.55
	draw_arc(center, radius, angle, angle + 5.87, 48, Color(LIGHT, fade * 0.68), 1.4, true)
	draw_arc(center, radius * 0.946, angle + 1.8, angle + 4.3, 24, Color(LIGHT, fade * 0.58), 2.3, true)
	for side: int in SIDES:
		var tip: Vector2 = center + Vector2.RIGHT * side * reach
		_light(center.lerp(tip, 0.77), Vector2(reach * 0.4, 2), fade)
		_glint(tip, fade)
	if show_underline:
		var sweep: float = smoothstep(0.04, 0.74, t)
		var glint: Vector2 = center + Vector2(lerpf(-half, half, sweep), pixels * 0.62)
		_glint(glint, sin(PI * sweep))
	for index: int in SPARK_COUNT:
		var ray: Vector2 = Vector2.from_angle(index * 2.4 + 0.6)
		var point: Vector2 = center + ray * Vector2(1.6, 0.85) * (48 + index * 17 % 61) * spread
		# Giữ khoảng trống quanh dấu tiếng Việt.
		var clarity: float = smoothstep(0.6, 1.0, absf(point.y - center.y) / pixels)
		var alpha: float = fade * clarity
		if alpha > 0.01:
			_light(point, Vector2(6, 6), alpha * 0.54)
			draw_circle(point, 0.78 + (index % 3) * 0.46, Color(LIGHT, alpha), true, -1.0, true)


func _glint(at: Vector2, strength: float) -> void:
	_light(at, Vector2(19, 13), strength * 0.76)
	_light(at, Vector2(32, 2), strength)
	_light(at, Vector2(2, 15), strength)
	draw_circle(at, 2.2, Color(Color.WHITE, strength), true, -1.0, true)


func _light(at: Vector2, radius: Vector2, alpha: float) -> void:
	if alpha > 0.001 and radius.x > 0.0:
		draw_texture_rect(_halo, Rect2(at - radius, radius * 2.0), false, Color(LIGHT, alpha))


func _draw_diamond(at: Vector2, color: Color) -> void:
	var edge: float = ornament_size * sqrt(2.0)
	draw_set_transform(at, PI * 0.25)
	draw_rect(Rect2(Vector2.ONE * (-edge * 0.5), Vector2.ONE * edge), color)
	draw_set_transform(Vector2.ZERO)


func _animate_glow(target: float) -> void:
	if _locked:
		return
	if _tween:
		_tween.kill()
	_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_tween.tween_method(_set_glow, _glow, target, glow_time)


func _set_glow(value: float) -> void:
	_glow = value
	queue_redraw()


func _on_mouse_entered() -> void:
	if not disabled and focus_mode != Control.FOCUS_NONE:
		grab_focus()


## Dải sáng mờ dần về hai đầu + hai nét kẻ trên dưới (kiểu ô hồ sơ Hollow Knight): ô đang chọn nổi rõ trên nền 3D
func _draw_band(color: Color) -> void:
	var band := color
	band.a = band_alpha * _glow
	var clear := band
	clear.a = 0.0
	var mid := size.x * 0.5
	var points := PackedVector2Array([Vector2(0, 0), Vector2(mid, 0), Vector2(size.x, 0), Vector2(size.x, size.y), Vector2(mid, size.y), Vector2(0, size.y)])
	draw_polygon(points, PackedColorArray([clear, band, clear, clear, band, clear]))
	var line_color := color
	line_color.a *= 0.6
	var line_clear := line_color
	line_clear.a = 0.0
	for y in [0.5, size.y - 0.5]:
		draw_polyline_colors(PackedVector2Array([Vector2(0, y), Vector2(mid, y), Vector2(size.x, y)]), PackedColorArray([line_clear, line_color, line_clear]), 1.0, true)
