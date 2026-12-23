class_name SettingsScreen
extends MenuScreen
## Cùng một nhịp mở giấy với màn hồ sơ, không đẩy lớp tối theo bảng.

signal back_pressed

@onready var panel: SettingsPanel = $Panel
@onready var _back: InkButton = $Back
@onready var _paper: InkPanel = $Paper
@onready var _rule: InkPanel = $Divider
@onready var _rest_top: float = panel.offset_top


func _ready() -> void:
	super._ready()
	_paper.skin = _paper.skin.quiet()
	theme = _paper.skin.panel_theme(_paper.skin.use_dark_modal)
	_back.pressed.connect(back_pressed.emit)
	default_focus = _back


func show_screen(data: MainMenuData, focus: Control = null) -> void:
	super(data, focus if focus else panel.get_active_tab())


func _present_content(amount: float, travel: float) -> void:
	var reveal: float = smoothstep(0.22, 0.92, amount)
	_paper.modulate.a = smoothstep(0.0, 0.46, amount)
	_paper.pivot_offset = _paper.size * 0.5
	_paper.scale.y = lerpf(_paper.skin.press_scale.y, 1.0, smoothstep(0.0, 0.68, amount))
	_rule.reveal = smoothstep(0.12, 0.81, amount)
	panel.modulate.a = reveal
	panel.offset_top = _rest_top + travel * (1.0 - reveal)
