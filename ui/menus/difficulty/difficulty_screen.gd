class_name DifficultyScreen
extends MenuScreen
## Hộp chọn độ khó, phủ lên màn hồ sơ khi bấm ô trống. Nút dựng từ DifficultyRegistry (bỏ chế độ khoá), nên thêm
## độ khó mới chỉ cần thêm .tres. Chọn sẵn độ khó mặc định; dòng mô tả đổi theo nút đang chọn.

signal chosen(difficulty_id: StringName)
signal back_pressed

var _ids: Array[StringName] = []
var _buttons: Dictionary[StringName, MenuItem] = {}
var _descriptions: Dictionary[StringName, String] = {}

@onready var _options: VBoxContainer = $Box/Options
@onready var _description: Label = $Box/Description
@onready var _back: MenuItem = $Box/Back
@onready var _paper: InkPanel = $InkPanel
@onready var _rule: InkPanel = $Box/Divider
@onready var _title: Label = $Box/Title


func _ready() -> void:
	super._ready()
	var skin: UiSkin = _paper.skin
	var pen: Color = skin.light if skin.use_dark_modal else skin.ink
	_title.add_theme_color_override(&"font_color", pen)
	_description.add_theme_color_override(&"font_color", pen)
	_dim.color = Color(skin.night, skin.overlay_dim)
	_back.pressed.connect(back_pressed.emit)


func _present_content(amount: float, _travel: float) -> void:
	_paper.modulate.a = smoothstep(0.0, 0.43, amount)
	_rule.reveal = smoothstep(0.12, 0.81, amount)


## Dựng nút một lần (danh sách độ khó cố định trong một lần chạy game), lần sau chỉ chọn lại nút mặc định
func setup(registry: DifficultyRegistry) -> void:
	if _ids.is_empty():
		_build(registry.get_selectable())
	default_focus = _back
	if _buttons.has(registry.default_id):
		default_focus = _buttons[registry.default_id]
	elif not _ids.is_empty():
		default_focus = _buttons[_ids[0]]


func get_option_ids() -> Array[StringName]:
	return _ids


func get_option_button(difficulty_id: StringName) -> MenuItem:
	return _buttons.get(difficulty_id)


func _build(difficulties: Array[DifficultyData]) -> void:
	var previous: Control = null
	for difficulty: DifficultyData in difficulties:
		var button: InkButton = InkButton.new()
		button.skin = _paper.skin
		button.modal = true
		button.text = difficulty.display_name
		button.custom_minimum_size = button.skin.option_size.clamp(button.skin.option_min, button.skin.option_max)
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		button.add_theme_font_size_override(&"font_size", _paper.skin.option_font_size)
		button.pressed.connect(chosen.emit.bind(difficulty.id))
		button.focus_entered.connect(_show_description.bind(difficulty.id))
		_options.add_child(button)
		_ids.append(difficulty.id)
		_buttons[difficulty.id] = button
		_descriptions[difficulty.id] = difficulty.description
		_link_vertical(previous, button)
		previous = button
	_link_vertical(previous, _back)
	# Khoá vòng chọn trong hộp: mũi tên không chạy ra các ô hồ sơ phía sau
	var all: Array[Control] = []
	for id: StringName in _ids:
		all.append(_buttons[id])
	all.append(_back)
	all[0].focus_neighbor_top = all[0].get_path()
	_back.focus_neighbor_bottom = _back.get_path()
	for button: Control in all:
		button.focus_neighbor_left = button.get_path()
		button.focus_neighbor_right = button.get_path()


func _link_vertical(upper: Control, lower: Control) -> void:
	if upper == null:
		return
	upper.focus_neighbor_bottom = upper.get_path_to(lower)
	lower.focus_neighbor_top = lower.get_path_to(upper)


func _show_description(difficulty_id: StringName) -> void:
	_description.text = _descriptions.get(difficulty_id, "")
