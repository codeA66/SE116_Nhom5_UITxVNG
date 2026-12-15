class_name InkButton
extends MenuItem
## Tách rê chuột khỏi focus để người dùng bàn phím không mất mục chọn.

signal ink_changed(color: Color)

@export_group("Trình bày")
@export var skin: UiSkin = preload("res://resources/ui/skins/ink.tres")
@export var home_action: bool = false
@export var modal: bool = false

var _brush: float = 0.0
var _brush_tween: Tween
var _touch_tween: Tween
var _exit_tween: Tween
var _confirmed: bool = false
var _push: float = 0.0
var _caption: String
var _font: Font
var _text_size: int
var _baseline: float
var _swipe_box: Rect2
var _lantern_box: Rect2
var _swing: float = 1.0


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	theme = skin.base_theme if home_action else skin.panel_theme(modal and skin.use_dark_modal)
	if home_action:
		# Vẽ chữ sau nét mực, giữ nguyên văn bản cho dịch và trợ năng.
		for key: StringName in TEXT_COLORS:
			add_theme_color_override(key, Color.TRANSPARENT)
		add_theme_color_override(&"font_disabled_color", Color.TRANSPARENT)
		resized.connect(_measure)
		_measure()
	focus_entered.connect(_select.bind(true))
	focus_exited.connect(_select.bind(false))
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	button_down.connect(_squash.bind(true))
	button_up.connect(_squash.bind(false))
	visibility_changed.connect(_on_visibility)
	_select(has_focus())


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready() and home_action:
		_measure()


func _draw() -> void:
	if not home_action:
		if modal and _brush > 0.0 and not disabled:
			_draw_selection()
		return
	if not _font:
		return
	var hot: bool = is_hovered() and not disabled and not _confirmed
	if hot and _brush < 1.0:
		draw_texture_rect(skin.hover_swipe, _swipe_box, false, Color(Color.WHITE, 1.0 - _brush))
	if _brush > 0.0:
		var full: Vector2 = skin.swipe.get_size()
		var src: Rect2 = Rect2(Vector2.ZERO, Vector2(full.x * _brush, full.y))
		var dest: Rect2 = Rect2(_swipe_box.position, Vector2(_swipe_box.size.x * _brush, _swipe_box.size.y))
		draw_texture_rect_region(skin.swipe, dest, src, Color.WHITE * (1.0 + skin.press_brighten * _push))
		var angle: float = skin.lantern_swing * (1.0 - _swing) * cos(_swing * TAU)
		draw_set_transform(_lantern_box.position, angle)
		draw_texture_rect(skin.lantern, Rect2(_lantern_box.size * Vector2(-0.5, 0.0), _lantern_box.size),
				false, Color(Color.WHITE, _brush))
		draw_set_transform(Vector2.ZERO)
	var color: Color = skin.light if hot else skin.muted
	if disabled:
		color.a = skin.frame_opacity
	color = color.lerp(skin.selected, _brush)
	var squeeze: Vector2 = Vector2.ONE.lerp(skin.press_scale, _push)
	draw_set_transform(size * (Vector2.ONE - squeeze) * 0.5, 0.0, squeeze)
	draw_string(_font, Vector2(0.0, _baseline), _caption, HORIZONTAL_ALIGNMENT_CENTER, size.x, _text_size, color)
	draw_set_transform(Vector2.ZERO)


func reset_feedback() -> void:
	_confirmed = false
	if _exit_tween:
		_exit_tween.kill()
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	scale = Vector2.ONE
	_clear_motion()


func play_feedback(distance: int, duration: float) -> void:
	_confirmed = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	if _brush_tween:
		_brush_tween.kill()
	_set_brush(1.0 if distance == 0 else 0.0)
	_exit_tween = create_tween()
	if distance == 0:
		if _touch_tween:
			_touch_tween.kill()
		_exit_tween.tween_method(_set_push, _push, 1.0, skin.press_time * clampf(1.0 - _push, 0.0, 1.0))
		_exit_tween.tween_method(_set_push, 1.0, 0.0, skin.return_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		return
	var delay: float = minf(absf(distance) * skin.stagger, duration * 0.5)
	var end: float = position.x - skin.exit_distance
	_exit_tween.set_parallel().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	_exit_tween.tween_property(self, ^"modulate:a", 0.0, duration - delay).set_delay(delay)
	_exit_tween.tween_property(self, ^"position:x", end, duration - delay).set_delay(delay)


func _draw_selection() -> void:
	var extent: Vector2 = Vector2(skin.panel_mark.x * _brush, skin.panel_mark.y)
	var gap: float = skin.panel_mark_gap
	var y: float = (size.y - extent.y) * 0.5
	var tint: Color = skin.light if skin.use_dark_modal else skin.vermilion
	tint.a = _brush
	draw_texture_rect(skin.underline, Rect2(size.x + gap, y, extent.x, extent.y), false, tint)
	draw_set_transform(Vector2(-gap, size.y * 0.5), PI)
	draw_texture_rect(skin.underline, Rect2(Vector2(0.0, -extent.y * 0.5), extent), false, tint)
	draw_set_transform(Vector2.ZERO)


func _measure() -> void:
	_font = get_theme_font(&"font")
	_text_size = skin.action_font_size
	_caption = tr(text)
	_baseline = roundf((size.y + _font.get_ascent(_text_size) - _font.get_descent(_text_size)) * 0.5)
	var extent: Vector2 = skin.action_backing.clamp(size * skin.swipe_min_ratio, size * skin.swipe_max_ratio)
	var lantern: Vector2 = skin.lantern_size.clamp(skin.lantern_min, skin.lantern_max)
	_swipe_box = Rect2((size - extent) * 0.5 + skin.swipe_offset, extent)
	_lantern_box = Rect2(Vector2(_swipe_box.position.x - skin.lantern_gap,
			(size.y - lantern.y) * 0.5), lantern)
	queue_redraw()


func _select(active: bool) -> void:
	if _confirmed:
		return
	if not home_action:
		if active:
			var style: StyleBox = theme.get_stylebox(&"selection", &"Button")
			add_theme_stylebox_override(&"normal", style)
			add_theme_stylebox_override(&"hover", style)
			add_theme_color_override(&"font_hover_color", skin.paper)
		else:
			remove_theme_stylebox_override(&"normal")
			remove_theme_stylebox_override(&"hover")
			remove_theme_color_override(&"font_hover_color")
		ink_changed.emit(skin.paper if active else skin.ink)
		if not modal:
			return
	if _brush_tween:
		_brush_tween.kill()
	_brush_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_brush_tween.tween_method(_set_brush, _brush, 1.0 if active else 0.0, skin.swipe_time if active else skin.leave_time)
	if active and home_action:
		_brush_tween.parallel().tween_method(_set_swing, 0.0, 1.0, skin.swing_time).set_trans(Tween.TRANS_LINEAR)


func _squash(down: bool) -> void:
	if _confirmed:
		return
	if _touch_tween:
		_touch_tween.kill()
	_touch_tween = create_tween().set_trans(Tween.TRANS_QUAD if down else Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_touch_tween.tween_method(_set_push, _push, 1.0 if down else 0.0, skin.press_time if down else skin.return_time)


func _set_brush(value: float) -> void:
	_brush = value
	queue_redraw()


func _set_swing(value: float) -> void:
	_swing = value
	queue_redraw()


func _set_push(value: float) -> void:
	_push = value
	if not home_action:
		pivot_offset = size * 0.5
		scale = Vector2.ONE.lerp(skin.press_scale, value)
	queue_redraw()


func _on_visibility() -> void:
	if not is_visible_in_tree():
		_clear_motion()


func _clear_motion() -> void:
	if _touch_tween:
		_touch_tween.kill()
	if _brush_tween:
		_brush_tween.kill()
	_set_push(0.0)
	_set_brush(0.0)
	if home_action:
		position.x = 0.0
