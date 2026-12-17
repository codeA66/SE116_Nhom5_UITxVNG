class_name TutorialPopup
extends CanvasLayer
## Gợi ý phím trong lúc chơi, dùng dữ liệu chung với Sổ Hướng Dẫn.
## Nền là một vệt mực quét từ trái sang rồi chữ / phím hiện; lúc ẩn vệt mực rút về phía đầu bút. Chữ dùng font Lora
## nhúng trong skin (không dùng font hệ thống: bản web không có font máy, chữ sẽ đổi kiểu).

signal popup_opened(tutorial: TutorialData)
signal popup_closed(tutorial: TutorialData)
## Phát khi nhắc lại bài đang chờ thao tác (người chơi đứng yên quá lâu)
signal nudged

const INK: Color = Color("#262c31")
const IVORY: Color = Color("#f7e9cd")
const GOLD: Color = Color("#efba71")

class MouseGlyph extends Control:
	var right_button: bool

	func _draw() -> void:
		var body: StyleBoxFlat = StyleBoxFlat.new()
		body.bg_color = TutorialPopup.INK
		body.border_color = TutorialPopup.IVORY
		body.set_border_width_all(2)
		body.set_corner_radius_all(10)
		body.shadow_color = Color(0.06, 0.08, 0.09, 0.65)
		body.shadow_size = 3
		draw_style_box(body, Rect2(2, 2, 26, 36))
		var button: Rect2 = Rect2(16 if right_button else 5, 6, 9, 12)
		draw_rect(button, TutorialPopup.GOLD)
		draw_line(Vector2(5, 20), Vector2(25, 20), TutorialPopup.IVORY, 1.0, true)


## Chơi cảm ứng: vẽ nút tròn giống nút trên màn (biểu tượng lấy từ bố cục cảm ứng) thay cho ô phím
class TouchGlyph extends Control:
	## Action của nút (test và người đọc biết đây là nút nào)
	var action: StringName
	var icon: Texture2D
	var caption: String = ""

	func _draw() -> void:
		var center: Vector2 = size * 0.5
		var radius: float = minf(size.x, size.y) * 0.5 - 2.0
		draw_circle(center + Vector2(0, 2), radius, Color(0.06, 0.08, 0.09, 0.65))
		draw_circle(center, radius, Color(TutorialPopup.INK, 0.92))
		draw_arc(center, radius, 0.0, TAU, 40, Color(TutorialPopup.IVORY, 0.85), 2.0, true)
		if icon:
			var icon_size: Vector2 = Vector2.ONE * radius * 1.3
			draw_texture_rect(icon, Rect2(center - icon_size * 0.5, icon_size), false)
		elif not caption.is_empty():
			var font: Font = ThemeDB.fallback_font
			var text: String = tr(caption)
			var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			draw_string(font, center + Vector2(-width * 0.5, 4), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, TutorialPopup.IVORY)


## Chơi cảm ứng: cần gạt (vòng ngoài + núm) thay cho 4 phím di chuyển
class JoystickGlyph extends Control:
	var action: StringName = &"move"

	func _draw() -> void:
		var center: Vector2 = size * 0.5
		var radius: float = minf(size.x, size.y) * 0.5 - 2.0
		draw_circle(center, radius, Color(TutorialPopup.INK, 0.6))
		draw_arc(center, radius, 0.0, TAU, 40, Color(TutorialPopup.IVORY, 0.85), 2.0, true)
		for angle: float in [0.0, PI * 0.5, PI, PI * 1.5]:
			var dir: Vector2 = Vector2.RIGHT.rotated(angle)
			var tip: Vector2 = center + dir * (radius - 5.0)
			draw_colored_polygon(PackedVector2Array([tip, tip - dir * 6.0 + dir.orthogonal() * 4.0,
				tip - dir * 6.0 - dir.orthogonal() * 4.0]), Color(TutorialPopup.IVORY, 0.85))
		draw_circle(center, radius * 0.42, TutorialPopup.GOLD)


@export_group("Hiển thị")
@export var fade_duration: float = 0.2
@export var display_duration: float = 6.0
@export var entrance_offset: float = 6.0

@export_group("Giấy mực")
@export var skin: UiSkin = preload("res://resources/ui/skins/ink_night.tres")
## Màu vệt mực nền (nhân với màu ảnh vệt bút)
@export var stroke_tint: Color = Color(0.3, 0.29, 0.28, 0.92)
## Vệt mực quét vào lâu gấp bấy nhiêu lần fade_duration; chữ hiện khi vệt quét được text_delay phần
@export var stroke_time_ratio: float = 1.6
@export_range(0.0, 1.0, 0.05) var text_delay: float = 0.4

@export_group("Hướng dẫn Linh lực")
@export_range(0.0, 1.0) var focus_opacity: float = 0.24
@export var focus_preview_time: float = 2.8
@export var focus_spend_time: float = 0.95
## Phần HUD được làm nổi theo TutorialData.hud_focus. Thêm phần mới: thêm khoá ở đây, không sửa code
@export var focus_targets: Dictionary[StringName, NodePath] = {&"health": ^"../GameHud/HealthPanel", &"energy": ^"../EnergyBar"}
## Độ nảy khi nhắc lại bài đang chờ thao tác
@export var nudge_scale: float = 1.12

@export_group("Cảm ứng")
## Cỡ nút tròn / cần gạt vẽ thay cho phím khi chơi cảm ứng
@export var touch_glyph_size: float = 44.0
@export var joystick_glyph_size: float = 56.0

var _queue: Array[TutorialData] = []
var _current: TutorialData
var _closing: bool = false
var _tween: Tween
var _first_key_glyph: Control
var _energy_bar: EnergyBar
var _focus_tween: Tween
var _spend_shown: bool = false
var _focus_target: Control

@onready var _root: Control = $Root
@onready var _prompt: HBoxContainer = %Prompt
@onready var _stroke: InkStroke = %Stroke
@onready var _timeout: Timer = $Timeout
@onready var _focus: ColorRect = $EnergyFocus
@onready var _focus_material: ShaderMaterial = _focus.material as ShaderMaterial


func _ready() -> void:
	hide()
	_root.theme = skin.panel_theme(true)
	_stroke.texture = skin.hover_swipe
	_stroke.tint = stroke_tint
	_timeout.timeout.connect(dismiss)
	GameState.tutorial_unlocked.connect(show_tutorial)
	GameState.charms_changed.connect(_on_charms_changed)
	# Chạm màn / tay cầm / bàn phím lúc gợi ý đang hiện: vẽ lại ô phím theo chế độ mới
	TouchControls.mode_changed.connect(_on_touch_mode_changed)
	GamepadControls.mode_changed.connect(_on_touch_mode_changed)
	Settings.bindings_changed.connect(_on_bindings_changed)
	_bind_player.call_deferred()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready() and _current != null:
		_setup_prompt(_current)


func show_tutorial(tutorial: TutorialData) -> void:
	# Bài dừng game do TutorialModal hiện
	if tutorial == null or tutorial.pause_game or tutorial == _current or _queue.has(tutorial):
		return
	_queue.append(tutorial)
	if _current == null:
		_show_next()


## Bài đang hiện (null khi không có)
func get_current() -> TutorialData:
	return _current


## Tâm vùng đang làm nổi, toạ độ canvas (để test kiểm vùng làm nổi nằm đúng phần HUD)
func get_focus_center() -> Vector2:
	var center: Vector2 = (_focus_material.get_shader_parameter(&"focus_center") as Vector2) * _focus.size
	return _focus.get_global_transform_with_canvas() * center


## Nhắc lại bài đang chờ thao tác: nảy nhẹ khung gợi ý
func nudge() -> void:
	if _current == null or _closing:
		return
	_root.pivot_offset = _root.size * 0.5
	var tween: Tween = create_tween()
	tween.tween_property(_root, "scale", Vector2.ONE * nudge_scale, fade_duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_root, "scale", Vector2.ONE, fade_duration * 1.5)
	nudged.emit()


func dismiss() -> void:
	if _current == null or _closing:
		return
	_closing = true
	_timeout.stop()
	_hide_focus()
	_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_root, "modulate:a", 0.0, fade_duration)
	_tween.parallel().tween_property(_stroke, "tail", 1.0, fade_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_finish_current)


func _on_touch_mode_changed(_touch: bool) -> void:
	if _current != null:
		_setup_prompt(_current)


func _on_bindings_changed() -> void:
	if _current != null:
		_setup_prompt(_current)


func _bind_player() -> void:
	var ancestor: Node = get_parent()
	while ancestor != null and not ancestor is Player:
		ancestor = ancestor.get_parent()
	var player: Player = ancestor as Player
	if player == null:
		return
	_energy_bar = get_node_or_null(^"../EnergyBar") as EnergyBar
	player.state_machine.state_changed.connect(_on_state_changed)
	player.bow_cooldown_started.connect(_on_bow_shot)
	player.skill_cooldown_started.connect(_on_skill_used)


func _on_state_changed(_previous: StringName, current: StringName) -> void:
	if _current != null and _current.completion_state == current:
		dismiss()


func _on_bow_shot(_duration: float) -> void:
	if _current != null and _current.complete_on_bow_shot:
		_show_energy_spend()


func _on_skill_used(skill_id: StringName, _duration: float) -> void:
	if _current != null and _current.completion_skill == skill_id:
		if skill_id == &"wind_blast":
			_show_energy_spend()
		else:
			dismiss()


## Bài bắt đeo bùa: chỉ xong khi bùa đó thật sự được đeo (đổi bùa chỉ làm được ở checkpoint)
func _on_charms_changed() -> void:
	if _current != null and not _current.completion_charm.is_empty() \
			and GameState.is_charm_equipped(_current.completion_charm):
		dismiss()


func _show_next() -> void:
	if _queue.is_empty():
		hide()
		return
	_current = _queue.pop_front()
	_spend_shown = false
	_setup_prompt(_current)
	_root.modulate.a = 0.0
	_stroke.head = 0.0
	_stroke.tail = 0.0
	_prompt.modulate.a = 0.0
	offset = Vector2(0.0, entrance_offset)
	show()
	var sweep: float = fade_duration * stroke_time_ratio
	_tween = create_tween()
	_tween.tween_property(_root, "modulate:a", 1.0, fade_duration)
	_tween.parallel().tween_property(self, "offset", Vector2.ZERO, fade_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_stroke, "head", 1.0, sweep).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_prompt, "modulate:a", 1.0, fade_duration).set_delay(sweep * text_delay)
	if not _current.wait_for_action:
		_timeout.start(display_duration)
	if _current.completion_skill == &"wind_blast":
		_show_focus(_energy_bar, focus_preview_time, _hide_focus)
	elif not _current.hud_focus.is_empty() and focus_targets.has(_current.hud_focus):
		_show_focus(get_node_or_null(focus_targets[_current.hud_focus]) as Control, display_duration, _hide_focus)
	popup_opened.emit(_current)


func _finish_current() -> void:
	var finished: TutorialData = _current
	_current = null
	_closing = false
	popup_closed.emit(finished)
	if _current == null:
		_show_next()


func _show_energy_spend() -> void:
	if _spend_shown or _closing:
		return
	_spend_shown = true
	if not is_instance_valid(_energy_bar):
		dismiss()
		return
	_show_focus(_energy_bar, focus_spend_time, dismiss)


## Làm tối màn hình, chừa vùng quanh target; giữ hold_time rồi gọi on_finished
func _show_focus(target: Control, hold_time: float, on_finished: Callable) -> void:
	if not is_instance_valid(target) or _focus.size.x <= 0.0 or _focus.size.y <= 0.0:
		return
	if _focus_tween != null:
		_focus_tween.kill()
	if is_instance_valid(_focus_target) and _focus_target != target and _focus_target.has_method(&"set_tutorial_attention"):
		_focus_target.call(&"set_tutorial_attention", false)
	_focus_target = target
	var target_to_focus: Transform2D = _focus.get_global_transform_with_canvas().affine_inverse() * target.get_global_transform_with_canvas()
	var rect: Rect2 = target_to_focus * Rect2(Vector2.ZERO, target.size)
	var radius: Vector2 = rect.size * 0.82
	_focus_material.set_shader_parameter(&"focus_center", rect.get_center() / _focus.size)
	_focus_material.set_shader_parameter(&"focus_radius", radius / _focus.size)
	_focus.show()
	if target.has_method(&"set_tutorial_attention"):
		target.call(&"set_tutorial_attention", true)
	_focus_tween = create_tween()
	_focus_tween.tween_property(_focus, ^"color:a", focus_opacity, fade_duration)
	_focus_tween.tween_interval(hold_time)
	_focus_tween.tween_callback(on_finished)


func _hide_focus() -> void:
	if not _focus.visible:
		return
	if _focus_tween != null:
		_focus_tween.kill()
	if is_instance_valid(_focus_target) and _focus_target.has_method(&"set_tutorial_attention"):
		_focus_target.call(&"set_tutorial_attention", false)
	_focus_target = null
	_focus_tween = create_tween()
	_focus_tween.tween_property(_focus, ^"color:a", 0.0, fade_duration)
	_focus_tween.tween_callback(_focus.hide)


static func _get_regex() -> RegEx:
	var _token_regex: RegEx = SharedResources.get_value(&"tutorial.token_regex") as RegEx
	if _token_regex == null:
		_token_regex = RegEx.new()
		_token_regex.compile(r"\{key(?<num>\d+)?\}|\{action:(?<act>[a-zA-Z0-9_]+)\}")
		SharedResources.store_value(&"tutorial.token_regex", _token_regex)
	return _token_regex


func _setup_prompt(data: TutorialData) -> void:
	_first_key_glyph = null
	for child in _prompt.get_children():
		_prompt.remove_child(child)
		child.queue_free()

	var template: String = data.prompt_template if not data.prompt_template.is_empty() else data.title
	var regex: RegEx = _get_regex()
	template = tr(template)
	var matches: Array[RegExMatch] = regex.search_all(template)
	if matches.is_empty():
		var lbl: Label = _create_prompt_label(template)
		_prompt.add_child(lbl)
		_prompt.show()
		return

	var last_pos: int = 0
	var touch: bool = TouchControls.is_touch_mode()
	var use_stick: bool = touch or GamepadControls.is_gamepad_mode()
	# Giữ hướng của từng phím theo bố cục bàn phím, kể cả khi đổi phím. Cảm ứng / tay cầm: một cần gạt
	if data.completion_state == PlayerState.RUN and matches.size() == 4:
		if use_stick:
			_first_key_glyph = _create_joystick_glyph()
			_prompt.add_child(_first_key_glyph)
		else:
			_prompt.add_child(_create_direction_keys(data))
		last_pos = matches[3].get_end()
		matches.clear()

	for m: RegExMatch in matches:
		var start: int = m.get_start()
		if start > last_pos:
			var chunk: String = template.substr(last_pos, start - last_pos)
			if not chunk.strip_edges().is_empty():
				_prompt.add_child(_create_prompt_label(chunk.strip_edges()))

		var action: StringName = _token_action(m, data)
		var glyph: Control = _create_touch_glyph(action) if touch else null
		if glyph == null:
			glyph = _create_prompt_glyph(TutorialData.get_action_key_name(action) if not action.is_empty() else "")
		_prompt.add_child(glyph)
		if _first_key_glyph == null:
			_first_key_glyph = glyph
		last_pos = m.get_end()

	if last_pos < template.length():
		var chunk: String = template.substr(last_pos).strip_edges()
		if not chunk.is_empty():
			_prompt.add_child(_create_prompt_label(chunk))

	_prompt.show()


## Dùng chung cho kiểm thử phím hiển thị lấy từ Input Map.
func get_first_key_glyph() -> Control:
	return _first_key_glyph


## Action của một token {key}, {keyN}, {action:x}; bài kỹ năng chưa khai action thì lấy phím của kỹ năng
func _token_action(m: RegExMatch, data: TutorialData) -> StringName:
	var act: String = m.get_string("act")
	if not act.is_empty():
		return StringName(act)
	var num_str: String = m.get_string("num")
	var index: int = (int(num_str) - 1) if not num_str.is_empty() else 0
	var actions: Array[StringName] = data.get_all_actions()
	if index >= 0 and index < actions.size():
		return actions[index]
	if index == 0 and data.art_ability is SkillData:
		return (data.art_ability as SkillData).input_action
	return &""


## Nút cảm ứng của action; null khi bố cục không có nút đó (dùng lại ô phím)
func _create_touch_glyph(action: StringName) -> Control:
	var button: TouchButtonData = TouchControls.get_layout().find_button(action) if not action.is_empty() else null
	if button == null:
		return null
	var glyph: TouchGlyph = TouchGlyph.new()
	glyph.action = action
	glyph.icon = button.icon
	glyph.caption = button.caption
	glyph.custom_minimum_size = Vector2.ONE * touch_glyph_size
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return glyph


func _create_joystick_glyph() -> Control:
	var glyph: JoystickGlyph = JoystickGlyph.new()
	glyph.custom_minimum_size = Vector2.ONE * joystick_glyph_size
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return glyph


func _create_direction_keys(data: TutorialData) -> Control:
	var keys: VBoxContainer = VBoxContainer.new()
	keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	keys.add_theme_constant_override(&"separation", 3)
	for row_index: int in range(2):
		var row: HBoxContainer = HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override(&"separation", 3)
		keys.add_child(row)
		for key_index: int in range(0, 1) if row_index == 0 else range(1, 4):
			var glyph: Control = _create_prompt_glyph(data.get_key_at(key_index))
			row.add_child(glyph)
			if key_index == 0:
				_first_key_glyph = glyph
	return keys


func _create_prompt_label(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.add_theme_font_size_override(&"font_size", 24)
	label.add_theme_color_override(&"font_color", IVORY)
	label.add_theme_color_override(&"font_outline_color", INK)
	label.add_theme_constant_override(&"outline_size", 6)
	return label


func _create_prompt_glyph(key_text: String) -> Control:
	if key_text == "LMB" or key_text == "RMB":
		var mouse: MouseGlyph = MouseGlyph.new()
		mouse.right_button = key_text == "RMB"
		mouse.custom_minimum_size = Vector2(30.0, 42.0)
		mouse.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mouse.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return mouse

	var glyph: Label = Label.new()
	glyph.text = key_text
	glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph.custom_minimum_size = Vector2(34.0, 32.0)
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	glyph.add_theme_font_size_override(&"font_size", 18)
	# Phím tối viền ngà, cùng kiểu gợi ý phím ở đáy túi đồ (KeyGlyph) để mọi gợi ý phím trong game giống nhau
	glyph.add_theme_color_override(&"font_color", IVORY)
	var cap: StyleBoxFlat = StyleBoxFlat.new()
	cap.bg_color = Color(INK, 0.92)
	cap.border_color = Color(IVORY, 0.85)
	cap.set_border_width_all(2)
	cap.border_width_bottom = 3
	# Góc gần vuông như ô in mộc bản, hợp giấy mực hơn phím bo tròn
	cap.set_corner_radius_all(2)
	cap.content_margin_left = 8.0
	cap.content_margin_right = 8.0
	cap.content_margin_bottom = 3.0
	cap.shadow_color = Color(0.06, 0.08, 0.09, 0.65)
	cap.shadow_size = 3
	cap.shadow_offset = Vector2(0, 2)
	glyph.add_theme_stylebox_override(&"normal", cap)
	return glyph
