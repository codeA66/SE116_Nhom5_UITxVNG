class_name HomeScreen
extends MenuScreen
## Danh sách mục chính: Tiếp tục (chỉ khi có hồ sơ) / Bắt đầu / Đấu Boss / Chơi cùng bạn / Cài đặt / Thoát.

signal continue_pressed
signal start_pressed
signal boss_rush_pressed
signal two_foxes_pressed
signal settings_pressed
signal quit_pressed

@export_group("Giao diện")
@export var skin: UiSkin = preload("res://resources/ui/skins/ink.tres")

var confirm_time: float:
	get:
		return skin.confirm_time

var _confirming: bool = false
var _confirmation: Tween
var _return_to: MenuItem

@onready var _continue: MenuItem = $Items/Continue
@onready var _continue_info: Label = $Items/ContinueInfo
@onready var _version: Label = $Version
@onready var _start: MenuItem = $Items/Start
@onready var _boss_rush: MenuItem = $Items/BossRush
@onready var _two_foxes: MenuItem = $Items/TwoFoxes
@onready var _settings: MenuItem = $Items/Settings
@onready var _quit: MenuItem = $Items/Quit
@onready var _items: Array[MenuItem] = [_continue, _start, _boss_rush, _two_foxes, _settings, _quit]
@onready var _list: VBoxContainer = $Items
@onready var _rest_top: float = _list.offset_top


func _ready() -> void:
	super._ready()
	_bind_item(_continue, continue_pressed)
	_bind_item(_start, start_pressed)
	_bind_item(_boss_rush, boss_rush_pressed)
	_bind_item(_two_foxes, two_foxes_pressed)
	_bind_item(_settings, settings_pressed)
	_bind_item(_quit, quit_pressed)


func show_screen(data: MainMenuData, focus: Control = null) -> void:
	if _confirmation:
		_confirmation.kill()
	_confirming = false
	for item: MenuItem in _items:
		item.reset_feedback()
	var target: Control = focus if focus else _return_to
	_return_to = null
	super.show_screen(data, target)


func hide_screen(data: MainMenuData) -> void:
	# Esc có thể về tiêu đề ngay giữa nhịp xác nhận.
	if _confirmation:
		_confirmation.kill()
	super.hide_screen(data)


func get_settings_button() -> Control:
	return _settings


## Hiện / ẩn "Tiếp tục" theo việc có hồ sơ hay không; con trỏ mặc định vào mục đầu tiên đang hiện
func set_can_continue(can_continue: bool) -> void:
	_continue.visible = can_continue
	_continue_info.visible = can_continue
	default_focus = _continue if can_continue else _start


## Dòng nhỏ dưới "Tiếp tục": hồ sơ gần nhất đang ở đâu (chữ đã dịch sẵn)
func set_continue_info(text: String) -> void:
	_continue_info.text = text


func set_team(text: String) -> void:
	_version.text = "%s  ·  v%s" % [tr(text), ProjectSettings.get_setting("application/config/version", "")]


func _bind_item(item: MenuItem, action: Signal) -> void:
	item.pressed.connect(_confirm.bind(item, action))


func _confirm(selected: MenuItem, action: Signal) -> void:
	if _confirming or not visible:
		return
	_confirming = true
	selected.modulate.a = 1.0
	for item: MenuItem in _items:
		if item.visible:
			item.play_feedback(item.get_index() - selected.get_index(), confirm_time)
	_confirmation = create_tween()
	_confirmation.tween_property(_continue_info, ^"modulate:a", 0.0, confirm_time)
	_confirmation.tween_callback(_commit_selection.bind(selected, action))


func _commit_selection(selected: MenuItem, action: Signal) -> void:
	_return_to = selected
	action.emit()


func _present_content(amount: float, travel: float) -> void:
	# Khi xác nhận, chính các nút đã có nhịp lùi riêng.
	if _confirming:
		return
	var lift: float = travel * (1.0 - smoothstep(0.12, 0.92, amount))
	_list.position.y = size.y * _list.anchor_top + _rest_top + lift
	var order: int = 0
	for item: MenuItem in _items:
		if item.visible:
			var start: float = 0.16 + order * 0.095
			item.modulate.a = smoothstep(start, start + 0.55, amount)
			order += 1
	_continue_info.modulate.a = smoothstep(0.3, 0.85, amount)
