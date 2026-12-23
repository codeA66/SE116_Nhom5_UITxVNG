class_name ProfileSlot
extends HBoxContainer
## Một ô hồ sơ (kiểu Hollow Knight): số ô, nơi đang đứng, tiền, hạt 4 nguyên tố, số kỹ năng.
## Tranh khu đang đứng mờ dần từ phải sang. Ô trống ghi "Ô trống", chữ mờ. Nút Xóa nằm riêng bên phải, hiện khi ô có dữ liệu hoặc bị hỏng.

signal chosen(slot: int)
signal delete_requested(slot: int)

@export_group("Tranh khu")
@export_range(0.0, 1.0, 0.01) var art_opacity: float = 0.6
## Phần chiều cao tranh được lấy: 0 = mép trên, 1 = mép dưới
@export_range(0.0, 1.0, 0.01) var art_focus: float = 0.45
@export_range(0.0, 1.0, 0.01) var empty_opacity: float = 0.62

var slot: int = 1
var _progress: PlayerProgress
var _corrupt: bool = false
var _data: MainMenuData
var _registry: ZoneRegistry
var _art_texture: Texture2D

@onready var _main: InkButton = $Main
@onready var _art: Control = $Main/Art
@onready var _number: Label = $Main/Row/Number
@onready var _name: Label = $Main/Row/Info/Name
@onready var _detail: Label = $Main/Row/Info/Detail
@onready var _pips: ElementPips = $Main/Row/Pips
@onready var _delete: InkButton = $Delete


func _ready() -> void:
	# Hai nét cọ sẽ đè lên khung giấy và nút Xóa
	_main.skin = _main.skin.without_marks()
	_delete.skin = _main.skin
	_art.draw.connect(_draw_art)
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
	_detail.visible = not corrupt
	($Main/Row as Control).modulate.a = 1.0 if has_data or corrupt else empty_opacity
	_art_texture = _load_art(registry.find_zone(progress.checkpoint_zone)) if has_data else null
	_art.queue_redraw()
	_refresh_text()
	if not has_data:
		return
	var colors: Array[Color] = []
	var lit: Array[bool] = []
	for zone in registry.element_zones:
		colors.append(_main.skin.accent_color(true))
		lit.append(zone.is_cleared_in(progress))
	_pips.setup(colors, lit)


func _apply_ink(color: Color) -> void:
	var skin: UiSkin = _main.skin
	var resting: bool = color == skin.ink
	if resting:
		color = skin.pen_color(skin.use_dark_modal)
	_number.add_theme_color_override(&"font_color", skin.accent_color(skin.use_dark_modal) if resting else color)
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
		_detail.text = _data.new_journey_text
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


## Chỉ nạp tranh khi menu cần, không giữ trong ZoneData (khu nào cũng tham chiếu ZoneData)
func _load_art(zone: ZoneData) -> Texture2D:
	if zone == null or zone.menu_art_path.is_empty() or not ResourceLoader.exists(zone.menu_art_path, "Texture2D"):
		return null
	return load(zone.menu_art_path) as Texture2D


## Cắt tranh vừa khung, trong suốt ở mép trái để không che chữ
func _draw_art() -> void:
	if _art_texture == null or _art.size.x <= 0.0 or _art.size.y <= 0.0:
		return
	var image: Vector2 = _art_texture.get_size()
	var crop: Vector2 = _art.size / maxf(_art.size.x / image.x, _art.size.y / image.y) / image
	var from: Vector2 = (Vector2.ONE - crop) * Vector2(0.5, art_focus)
	var to: Vector2 = from + crop
	var clear := Color(1.0, 1.0, 1.0, 0.0)
	var solid := Color(1.0, 1.0, 1.0, art_opacity)
	_art.draw_polygon(
		PackedVector2Array([Vector2.ZERO, Vector2(_art.size.x, 0.0), _art.size, Vector2(0.0, _art.size.y)]),
		PackedColorArray([clear, solid, solid, clear]),
		PackedVector2Array([from, Vector2(to.x, from.y), to, Vector2(from.x, to.y)]), _art_texture)


func get_main_button() -> MenuItem:
	return _main


func get_delete_button() -> MenuItem:
	return _delete
