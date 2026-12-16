class_name UpgradeRow
extends Button
## Bàn phím và chuột dùng chung lựa chọn. Rê chuột chỉ báo trước, không huỷ lần giữ phím.

signal selected(data: UpgradeData)

const Style = preload("res://ui/menus/upgrade/upgrade_style.gd")
const CIRCLE_POINTS: int = 24

var data: UpgradeData
var _style: Style
var _current_level: int
var _max_level: int
var _setting_progress: float = 1.0
var _setting_tween: Tween
var _stroke_tween: Tween
var _down: bool = false
var _active: bool = false
var _stroke: float = 0.0
## Nhịp viền chỉ dẫn 0..1; âm = không vẽ
var _guide: float = -1.0

@onready var _icon: TextureRect = %Icon
@onready var _title: Label = %UpgradeName
@onready var _cost: Label = %Cost
@onready var _pips: Control = %Pips


func _ready() -> void:
	pressed.connect(_select)
	focus_entered.connect(_select)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	button_down.connect(_press.bind(true))
	button_up.connect(_press.bind(false))
	_pips.draw.connect(_draw_pips)


func _draw() -> void:
	if not _style:
		return
	var skin: UiSkin = _style.skin
	var height: float = minf(size.y, size.x * skin.swipe_max_ratio.y * skin.swipe.get_height() / skin.swipe.get_width())
	var stroke: Rect2 = Rect2(0.0, (size.y - height) * 0.5, size.x, height)
	if not _active and is_hovered():
		draw_texture_rect(skin.swipe, stroke, false, Color(Color.WHITE, _style.hover))
	if _stroke > 0.0:
		var extent: Vector2 = Vector2(_stroke, 1.0)
		var tint: Color = Color.WHITE
		if _down:
			tint *= 1.0 + skin.press_brighten
		draw_texture_rect_region(skin.swipe, Rect2(stroke.position, stroke.size * extent),
			Rect2(Vector2.ZERO, skin.swipe.get_size() * extent), tint)
	if _guide >= 0.0:
		_style.draw_guide(self, Rect2(Vector2.ZERO, size).grow(-_style.guide_width), _guide)
	if get_index() > 0:
		var line: Vector2 = Vector2(size.x, skin.edge_height)
		draw_texture_rect(skin.edge, Rect2(Vector2.UP * line.y * 0.5, line), false,
			Color(skin.light, _style.track_alpha))


func setup(upgrade: UpgradeData, style: Style) -> void:
	_style = style
	data = upgrade
	_icon.texture = data.icon
	_title.text = data.display_name
	refresh(false)


func refresh(active: bool) -> void:
	_max_level = data.get_max_level()
	_current_level = GameState.get_upgrade_level(data)
	var cost: int = GameState.get_next_cost(data)
	_cost.text = "Tối đa" if cost < 0 else str(cost)
	var affordable: bool = cost >= 0 and GameState.can_afford(GameState.UPGRADE_CURRENCY, cost)
	var ink: Color = _style.jade if affordable else _style.secondary
	if cost >= 0 and not affordable:
		ink = _style.warning
	_cost.add_theme_color_override(&"font_color", ink)
	_title.add_theme_color_override(&"font_color", _style.skin.selected if active else _style.secondary)
	_icon.modulate.a = 1.0 if active else _style.idle_icon
	_pips.queue_redraw()
	set_pressed_no_signal(active)
	if _active == active:
		return
	_active = active
	if _stroke_tween:
		_stroke_tween.kill()
	var duration: float = _style.skin.swipe_time if active else _style.skin.leave_time
	_stroke_tween = create_tween()
	_stroke_tween.tween_method(_set_stroke, _stroke, 1.0 if active else 0.0, duration) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Nhịp viền chỉ dẫn (0..1), âm để tắt
func set_guide(pulse: float) -> void:
	_guide = pulse
	queue_redraw()


## Món tạm chưa luyện được: mờ đi nhưng vẫn chọn xem được
func set_locked(locked: bool) -> void:
	modulate.a = _style.locked_opacity if locked else 1.0


func play_purchase_feedback(duration: float) -> void:
	clear_purchase_feedback()
	_set_jade_progress(0.0)
	_setting_tween = create_tween()
	_setting_tween.tween_method(_set_jade_progress, 0.0, 1.0, duration)


func clear_purchase_feedback() -> void:
	if _setting_tween:
		_setting_tween.kill()
	_set_jade_progress(1.0)


func _press(down: bool) -> void:
	_down = down
	queue_redraw()


func _set_stroke(amount: float) -> void:
	_stroke = amount
	queue_redraw()


func _set_jade_progress(amount: float) -> void:
	_setting_progress = amount
	_pips.queue_redraw()


func _draw_pips() -> void:
	if _max_level <= 0:
		return
	var step: float = minf(_style.step, _pips.size.x / float(_max_level))
	var radius: float = minf(_style.bead, step * 0.4)
	for index: int in _max_level:
		var center: Vector2 = Vector2(step * (index + 0.5), _pips.size.y * 0.5)
		_pips.draw_arc(center, radius, 0.0, TAU, CIRCLE_POINTS, _style.secondary, 1.0, true)
		if index >= _current_level:
			continue
		var progress: float = _setting_progress if index + 1 == _current_level else 1.0
		var fill: float = smoothstep(0.0, 0.6, progress)
		_pips.draw_circle(center, radius * fill, _style.jade, true, -1.0, true)
		if progress < 1.0:
			_pips.draw_arc(center, radius + step * progress, 0.0, TAU, CIRCLE_POINTS,
				Color(_style.jade, 1.0 - progress), _style.ring_width, true)


func _select() -> void:
	if data:
		set_pressed_no_signal(true)
		selected.emit(data)
