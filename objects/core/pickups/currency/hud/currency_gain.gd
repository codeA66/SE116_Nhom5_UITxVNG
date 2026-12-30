class_name CurrencyGain
extends Label
## "+40" cạnh tổng tiền: cộng dần theo từng viên của mưa tiền boss, viên cuối bật to rồi tan. Quái thường không hiện (giữ kiểu
## Death's Door không có số). Chỉ nghe signal của PickupCollector và tween, không có _process.
## Nằm trong một ô rỗng của hàng tiền: chữ to bao nhiêu cũng không đẩy hàng kỹ năng bên dưới.

const Style = preload("res://resources/ui/hud_style.gd")

@export var style: Style = preload("res://resources/ui/hud_style.tres")

var _total: int = 0
var _tween: Tween

@onready var _slot: Control = get_parent() as Control
@onready var _counter: CurrencyCounter = _slot.get_parent() as CurrencyCounter


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()
	add_theme_font_size_override(&"font_size", clampi(style.currency_gain_font_size, 1, 64))
	add_theme_color_override(&"font_outline_color", style.text_outline_color)
	add_theme_constant_override(&"outline_size", clampi(style.text_outline_size, 0, 8))
	# HUD và PickupCollector cùng nằm trong người chơi, chưa chắc ai _ready trước
	_connect_collector.call_deferred()


func _connect_collector() -> void:
	var collector := get_tree().get_first_node_in_group(PickupCollector.GROUP) as PickupCollector
	if collector == null:
		return
	collector.shower_started.connect(_on_started)
	collector.shower_paid.connect(_on_paid)
	collector.shower_finished.connect(_on_finished)


func _on_started(currency: CurrencyData) -> void:
	if currency != _counter.currency:
		return
	_stop()
	_total = 0
	hide()


func _on_paid(currency: CurrencyData, amount: int, left: int) -> void:
	if currency != _counter.currency:
		return
	_total += amount
	_stop()
	add_theme_color_override(&"font_color", currency.color.lerp(Color.WHITE, 0.35))
	text = "+%d" % _total
	modulate = Color.WHITE
	show()
	reset_size()
	position = Vector2(style.currency_gain_gap, (_slot.size.y - size.y) * 0.5)
	if left > 0:
		_punch(1.18, 0.12)
	else:
		_punch(style.currency_gain_punch, style.currency_gain_punch_time)


func _on_finished(currency: CurrencyData) -> void:
	if currency != _counter.currency or not visible:
		return
	_stop()
	_tween = create_tween()
	_tween.tween_interval(maxf(style.currency_gain_hold_time, 0.01))
	_tween.tween_property(self, ^"modulate:a", 0.0, maxf(style.currency_gain_fade_time, 0.01))
	_tween.tween_callback(hide)


func _punch(size_ratio: float, time: float) -> void:
	pivot_offset = Vector2(0.0, size.y * 0.5)
	scale = Vector2.ONE * size_ratio
	_tween = create_tween()
	_tween.tween_property(self, ^"scale", Vector2.ONE, time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _stop() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	scale = Vector2.ONE
