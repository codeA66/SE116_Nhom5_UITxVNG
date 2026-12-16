class_name BossTitleData
extends Resource
## Dữ liệu tên & biệt danh boss theo cấu trúc `Name - The ...` kèm hiệu ứng nguyên tố khi camera zoom lúc mở màn.

enum Element { WIND = 0, FIRE = 1, ICE = 2 }

@export var boss_name: String = ""
@export var epithet: String = ""
@export var separator: String = " - "
@export var element: Element = Element.WIND

@export_group("Palette Override")
## Giữ alpha = 0 để dùng bảng màu chuẩn theo từng nguyên tố.
@export var text_color: Color = Color(0, 0, 0, 0)
@export var accent_color: Color = Color(0, 0, 0, 0)
@export var core_color: Color = Color(0, 0, 0, 0)
@export var ash_color: Color = Color(0, 0, 0, 0)

@export_group("Timing")
@export_range(0.0, 2.0, 0.05) var start_delay: float = 0.08
@export_range(0.2, 2.5, 0.05) var reveal_duration: float = 0.85
@export_range(0.4, 5.0, 0.05) var hold_duration: float = 1.65
@export_range(0.3, 2.5, 0.05) var dissolve_duration: float = 1.05

@export_group("Audio")
@export var reveal_sound: AudioStream = preload("res://assets/audio/sfx/system/ui_overlay/ui_boss_title_reveal.ogg")


func get_full_title() -> String:
	if epithet.is_empty():
		return boss_name
	return "%s%s%s" % [boss_name, separator, epithet]


func get_palette() -> Dictionary:
	var t_col: Color
	var a_col: Color
	var c_col: Color
	var ash_c: Color
	match element:
		Element.FIRE:
			t_col = Color(0.99, 0.93, 0.84, 1.0)
			a_col = Color(1.0, 0.42, 0.06, 1.0)
			c_col = Color(1.0, 0.86, 0.36, 1.0)
			ash_c = Color(0.18, 0.14, 0.14, 1.0)
		Element.ICE:
			t_col = Color(0.93, 0.98, 1.0, 1.0)
			a_col = Color(0.28, 0.82, 1.0, 1.0)
			c_col = Color(0.86, 0.99, 1.0, 1.0)
			ash_c = Color(0.46, 0.68, 0.86, 1.0)
		_:
			t_col = Color(0.94, 0.99, 0.97, 1.0)
			a_col = Color(0.26, 0.92, 0.80, 1.0)
			c_col = Color(0.88, 1.0, 0.95, 1.0)
			ash_c = Color(0.65, 0.92, 0.88, 1.0)
	if text_color.a > 0.01:
		t_col = text_color
	if accent_color.a > 0.01:
		a_col = accent_color
	if core_color.a > 0.01:
		c_col = core_color
	if ash_color.a > 0.01:
		ash_c = ash_color
	return {
		&"text": t_col,
		&"accent": a_col,
		&"core": c_col,
		&"ash": ash_c,
	}
