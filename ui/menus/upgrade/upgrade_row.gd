class_name UpgradeRow
extends Button
## Cả hàng là một lựa chọn để bàn phím và chuột cùng điều khiển một trạng thái.
## Hàng hiện tên, chuỗi hạt ngọc theo cấp và giá cấp kế (mờ khi thiếu Ngọc Hồn, "Tối đa" khi đầy cấp).

signal selected(data: UpgradeData)

const PIP_STEP: float = 16.0
const SOCKET_RIM: Color = Color("#635d4e")
const SOCKET_DEPTH: Color = Color("#10171b")
const JADE_FACE: Color = Color("#628b7d")
const JADE_FACET: Color = Color("#a1bbaa")
const JADE_EDGE: Color = Color("#e1ddbc")
const GEM_TOP: Vector2 = Vector2(0.0, -5.0)
const GEM_LEFT: Vector2 = Vector2(-4.0, 0.0)
const GEM_BOTTOM: Vector2 = Vector2(0.0, 5.0)
const GEM_RIGHT: Vector2 = Vector2(4.0, 0.0)
const COST_READY: Color = Color("#9fd1b2")
const COST_SHORT: Color = Color("#8a8a80")
const MAXED_TEXT: String = "Tối đa"
## Hàng không chọn lùi xuống để hàng đang chọn nổi lên
const NAME_ACTIVE: Color = Color(0.94, 0.91, 0.85)
const NAME_IDLE: Color = Color(0.73, 0.72, 0.67)
const ICON_IDLE_ALPHA: float = 0.72

var data: UpgradeData
var _current_level: int
var _max_level: int
var _setting_level: int
var _setting_progress: float = 1.0
var _setting_tween: Tween
var _socket_shape: PackedVector2Array = PackedVector2Array([
	Vector2(-5.5, 0.0), Vector2(0.0, -6.5), Vector2(5.5, 0.0), Vector2(0.0, 6.5),
])
var _gem_shape: PackedVector2Array = PackedVector2Array([GEM_LEFT, GEM_TOP, GEM_RIGHT, GEM_BOTTOM])
var _facet_shape: PackedVector2Array = PackedVector2Array([GEM_LEFT, GEM_TOP, GEM_BOTTOM])

@onready var _icon: TextureRect = %Icon
@onready var _title: Label = %UpgradeName
@onready var _cost: Label = %Cost
@onready var _pips: Control = %Pips


func _ready() -> void:
	pressed.connect(_select)
	focus_entered.connect(_select)
	_pips.draw.connect(_draw_pips)


func setup(upgrade: UpgradeData) -> void:
	data = upgrade
	_icon.texture = data.icon
	_title.text = data.display_name
	refresh(false)


func refresh(active: bool) -> void:
	_max_level = data.get_max_level()
	_current_level = GameState.get_upgrade_level(data)
	var cost: int = GameState.get_next_cost(data)
	_cost.text = MAXED_TEXT if cost < 0 else str(cost)
	var affordable: bool = cost >= 0 and GameState.can_afford(GameState.UPGRADE_CURRENCY, cost)
	_cost.add_theme_color_override(&"font_color", COST_READY if affordable else COST_SHORT)
	_title.add_theme_color_override(&"font_color", NAME_ACTIVE if active else NAME_IDLE)
	_icon.modulate.a = 1.0 if active else ICON_IDLE_ALPHA
	_pips.queue_redraw()
	set_pressed_no_signal(active)


func play_purchase_feedback(duration: float) -> void:
	if _setting_tween and _setting_tween.is_valid():
		_setting_tween.kill()
	_setting_level = _current_level
	_set_jade_progress(0.0)
	_setting_tween = create_tween()
	_setting_tween.tween_method(_set_jade_progress, 0.0, 1.0, duration)


func clear_purchase_feedback() -> void:
	if _setting_tween and _setting_tween.is_valid():
		_setting_tween.kill()
	_set_jade_progress(1.0)


func _set_jade_progress(amount: float) -> void:
	_setting_progress = amount
	_pips.queue_redraw()


func _draw_pips() -> void:
	if _max_level <= 0:
		return
	var step: float = minf(PIP_STEP, _pips.size.x / float(_max_level))
	var fit: float = step / PIP_STEP
	for index: int in _max_level:
		var center: Vector2 = Vector2(step * (index + 0.5), _pips.size.y * 0.5)
		_pips.draw_set_transform(center, 0.0, Vector2.ONE * fit)
		_pips.draw_colored_polygon(_socket_shape, SOCKET_RIM)
		_pips.draw_colored_polygon(_gem_shape, SOCKET_DEPTH)
		if index < _current_level:
			var progress: float = _setting_progress if index + 1 == _setting_level else 1.0
			_draw_jade(center, fit, progress)
	_pips.draw_set_transform(Vector2.ZERO)


func _draw_jade(center: Vector2, fit: float, progress: float) -> void:
	var fill: float = smoothstep(0.0, 0.58, progress)
	_pips.draw_colored_polygon(_gem_shape, SOCKET_DEPTH.lerp(JADE_FACE, fill))
	_pips.draw_colored_polygon(_facet_shape, SOCKET_DEPTH.lerp(JADE_FACET, fill))
	# Ánh chỉ bắt trên cạnh viên mới, đi theo mặt cắt của ngọc.
	if progress > 0.28 and progress < 1.0:
		var travel: float = smoothstep(0.28, 1.0, progress)
		var head: Vector2 = GEM_TOP.lerp(GEM_LEFT, travel)
		var tail: Vector2 = GEM_TOP.lerp(GEM_LEFT, maxf(0.0, travel - 0.55))
		_pips.draw_set_transform(Vector2.ZERO)
		_pips.draw_line(center + tail * fit, center + head * fit,
			Color(JADE_EDGE, sin(PI * travel)), 1.3, true)


func _select() -> void:
	if data:
		set_pressed_no_signal(true)
		selected.emit(data)
