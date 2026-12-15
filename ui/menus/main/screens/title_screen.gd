class_name TitleScreen
extends MenuScreen
## Màn mở đầu: chỉ có dòng "Nhấn phím bất kỳ" nhấp nháy dưới logo. Nhịp thở chậm, không chớp gắt.

@export_group("Giao diện")
@export var skin: UiSkin = preload("res://resources/ui/skins/ink.tres")

var _period: float = 2.2
var _breath: Tween

@onready var _prompt: Label = $Prompt


func setup(data: MainMenuData) -> void:
	_prompt.text = data.press_any_key_text
	_prompt.add_theme_font_size_override(&"font_size", skin.prompt_font_size)
	_prompt.add_theme_color_override(&"font_color", skin.light)
	_period = data.prompt_blink_period


func show_screen(data: MainMenuData, focus: Control = null) -> void:
	super.show_screen(data, focus)
	if _breath:
		_breath.kill()
	_prompt.modulate.a = 1.0
	_breath = create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_breath.tween_property(_prompt, ^"modulate:a", skin.prompt_minimum, _period * 0.5)
	_breath.tween_property(_prompt, ^"modulate:a", 1.0, _period * 0.5)


func hide_screen(data: MainMenuData) -> void:
	super.hide_screen(data)
	if _breath:
		_breath.kill()
