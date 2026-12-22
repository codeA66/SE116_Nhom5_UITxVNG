class_name ProfileSlot
extends HBoxContainer
## Một ô hồ sơ (kiểu Hollow Knight): số ô, nơi đang đứng, tiền, hạt 4 nguyên tố, số kỹ năng.
## Ô trống ghi "Hành trình mới". Nút Xóa nằm riêng bên phải, hiện khi ô có dữ liệu hoặc bị hỏng.

signal chosen(slot: int)
signal delete_requested(slot: int)

var slot: int = 1
var _progress: PlayerProgress
var _corrupt: bool = false
var _data: MainMenuData
var _registry: ZoneRegistry

@onready var _main: InkButton = $Main
@onready var _number: Label = $Main/Row/Number
@onready var _name: Label = $Main/Row/Info/Name
@onready var _detail: Label = $Main/Row/Info/Detail
@onready var _pips: ElementPips = $Main/Row/Pips
@onready var _delete: MenuItem = $Delete


func _ready() -> void:
	_main.ink_changed.connect(_apply_ink)
	_apply_ink(_main.skin.ink)
	_main.pressed.connect(func() -> void: chosen.emit(slot))
	_delete.pressed.connect(func() -> void: delete_requested.emit(slot))


## progress = null: ô trống, hoặc ô hỏng nếu corrupt
func setup(slot_number: int, progress: PlayerProgress, data: MainMenuData, registry: ZoneRegistry, corrupt: bool = false) -> void:
	_progress = progress
	_corrupt = corrupt
	_data = data
	_registry = registry
	slot = slot_number
	_number.text = str(slot_number)
	_delete.text = data.delete_text
	var has_data := progress != null
	# Giữ chỗ nút Xóa cả khi ô trống: 4 ô luôn thẳng hàng
	var can_delete := has_data or corrupt
	_delete.disabled = not can_delete
	_delete.focus_mode = Control.FOCUS_ALL if can_delete else Control.FOCUS_NONE
	_delete.modulate.a = 1.0 if can_delete else 0.0
	_pips.visible = has_data
	_detail.visible = has_data
	_refresh_text()
	if not has_data:
		return
	var colors: Array[Color] = []
	var lit: Array[bool] = []
	for zone in registry.element_zones:
		colors.append(_main.skin.vermilion)
		lit.append(zone.is_cleared_in(progress))
	_pips.setup(colors, lit)


func _apply_ink(color: Color) -> void:
	_number.add_theme_color_override(&"font_color", _main.skin.vermilion if color == _main.skin.ink else color)
	_name.add_theme_color_override(&"font_color", color)
	_detail.add_theme_color_override(&"font_color", color)
	_pips.empty_color = Color(color, _main.skin.frame_opacity)
	_pips.queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready() and _data != null:
		_refresh_text()


func _refresh_text() -> void:
	if _progress == null:
		_name.text = _data.corrupt_slot_text if _corrupt else _data.empty_slot_text
		return
	_name.text = _registry.get_location_name(_progress.checkpoint_zone)
	var parts: PackedStringArray = []
	var difficulty: DifficultyData = GameState.find_difficulty(_progress.difficulty_id)
	if difficulty:
		parts.append(tr(difficulty.display_name))
	if _data.shown_currency:
		parts.append("%d %s" % [_progress.currencies.get(_data.shown_currency.id, 0), tr(_data.shown_currency.display_name)])
	var count: int = _progress.abilities.size()
	parts.append(tr_n("%d kỹ năng", "%d kỹ năng", count) % count)
	_detail.text = "   ·   ".join(parts)


func get_main_button() -> MenuItem:
	return _main


func get_delete_button() -> MenuItem:
	return _delete
