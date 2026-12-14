class_name SettingsScreen
extends MenuScreen
## Màn Cài đặt của menu chính: khung Cài đặt dùng chung (SettingsPanel) + nút Quay lại.

signal back_pressed

@onready var panel: SettingsPanel = $Panel
@onready var _back: MenuItem = $Back
@onready var _rest_top: float = panel.offset_top


func _ready() -> void:
	super._ready()
	_back.pressed.connect(back_pressed.emit)
	default_focus = _back


func show_screen(data: MainMenuData, focus: Control = null) -> void:
	panel.set_tab_motion(data.tab_change_time, data.screen_slide)
	super(data, focus if focus else panel.get_active_tab())


func _present_content(amount: float, travel: float) -> void:
	var reveal: float = smoothstep(0.22, 0.92, amount)
	panel.modulate.a = reveal
	panel.position.y = _rest_top + travel * (1.0 - reveal)
