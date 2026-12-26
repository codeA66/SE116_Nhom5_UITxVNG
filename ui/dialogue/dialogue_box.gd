class_name DialogueBox
extends Control
## Hộp thoại NPC ở đáy màn, giấy mực tối: giấy trải ngang khi mở, tên người nói là vệt son đóng xuống như con dấu,
## chữ hiện như mực thấm (InkRevealEffect), nét "đọc tiếp" nhấp nhô.
## Hai chế độ: đọc một chuỗi câu (play_lines) hoặc hỏi kèm lựa chọn (ask) cho cửa hàng, gác cổng thu tiền...
## Kết quả trả qua signal finished: chuỗi câu = RESULT_DONE, lựa chọn = chỉ số đã chọn, thoát (Esc) = RESULT_CANCELLED.
## Chỉ process khi chữ đang hiện dần; chỉ nhận phím khi đang mở. Hiện xong câu thì bỏ thẻ hiệu ứng để chữ đứng yên không tốn gì.

signal finished(result: int)
## Bắt đầu hiện một câu mới (NPC nảy nhẹ / đổi hoạt ảnh theo câu)
signal line_started(index: int)

enum Mode { IDLE, LINES, CHOICES }

const RESULT_DONE := 0
const RESULT_CANCELLED := -1
## Ký tự được dừng thêm một nhịp sau khi hiện
const PUNCTUATION := ".,!?…:;"
## Khoảng hở tối thiểu giữa đáy nhãn tên và dòng chữ đầu (px)
const NAME_CLEARANCE := 6.0

# Style được nhả cùng hộp thoại, không bị hằng khởi tạo trong script giữ lại.
@export var style: DialogueStyle = load("res://resources/ui/dialogue_style.tres")
## Các phím sang câu / hiện hết câu / xác nhận lựa chọn. Chuột trái chỉ xác nhận khi bấm trúng nút.
@export var advance_actions: Array[StringName] = [&"interact", &"ui_accept"]
## Bảng chọn chỉ nhận bấm trực tiếp vào nút. Esc vẫn đóng được.
@export var pointer_only_choices: bool = false
@export var cancel_action: StringName = &"ui_cancel"

var _mode: Mode = Mode.IDLE
var _open: bool = false
var _lines: Array[DialogueLine] = []
var _line_index: int = 0
var _default_speaker: String = ""
var _options: PackedStringArray = PackedStringArray()
var _char_timer: float = 0.0
var _revealed_count: int = 0
var _speaker_source: String = ""
var _line_source: String = ""
## Câu đã dịch, chưa thoát BBCode (đọc dấu câu khi chữ chạy)
var _plain: String = ""
var _tween: Tween
var _arrow_tween: Tween
var _stamp_tween: Tween
var _choices_tween: Tween
## Một hiệu ứng riêng mỗi hộp: thời điểm hiện của từng chữ là của câu đang đọc
var _ink_fx: InkRevealEffect = InkRevealEffect.new()
var _plate_style: StyleBoxTexture = StyleBoxTexture.new()
## Nút lựa chọn dựng sẵn, dùng lại giữa các lần hỏi (không tạo node mới mỗi lần)
var _choice_buttons: Array[Button] = []

@onready var _box: VBoxContainer = $Box
@onready var _name: Label = $Box/Name
@onready var _panel: PanelContainer = $Box/Panel
@onready var _paper: InkPanel = $Box/Panel/Paper
@onready var _margin: MarginContainer = $Box/Panel/Margin
@onready var _text: RichTextLabel = $Box/Panel/Margin/Content/Text
@onready var _choices: VBoxContainer = $Box/Panel/Margin/Content/Choices
@onready var _arrow: Control = $Box/Panel/Margin/Content/Arrow
@onready var _stroke: TextureRect = $Box/Panel/Margin/Content/Arrow/Stroke
@onready var _sound: AudioStreamPlayer = $Sound
@onready var _blip: AudioStreamPlayer = $Blip


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_text.install_effect(_ink_fx)
	_apply_style()
	set_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)
	# Phóng / đóng dấu quanh tâm: tâm đổi theo cỡ chữ và bề ngang hộp
	_name.resized.connect(_center_pivot.bind(_name))
	_panel.resized.connect(_center_pivot.bind(_panel))
	get_viewport().size_changed.connect(_fit_width)
	_fit_width()


func _process(delta: float) -> void:
	_ink_fx.advance(delta)
	var total := _text.get_total_character_count()
	if _revealed_count < total:
		_char_timer -= delta
		while _char_timer <= 0.0 and _revealed_count < total:
			_ink_fx.mark(_revealed_count)
			_revealed_count += 1
			var character := _plain[_revealed_count - 1] if _revealed_count <= _plain.length() else ""
			_char_timer += 1.0 / style.chars_per_second + (style.punctuation_pause if PUNCTUATION.contains(character) else 0.0)
			if _revealed_count % style.blip_interval == 0:
				_play(_blip, style.sound_blip)
		# Đủ chữ thì bỏ giới hạn ngay; vài chữ cuối vẫn đang thấm nốt nhờ hiệu ứng
		_text.visible_characters = _revealed_count if _revealed_count < total else -1
	elif _ink_fx.is_settled():
		_on_line_revealed()


# Chặn trước khi Button nhận ui_accept và trước khi phím tương tác tới _unhandled_input.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		return
	if event.is_action(&"ui_accept") or _is_advance(event):
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(cancel_action):
		get_viewport().set_input_as_handled()
		_finish(RESULT_CANCELLED, true)
		return
	if not _is_advance(event):
		return
	get_viewport().set_input_as_handled()
	if _is_typing():
		_reveal_all()
		return
	match _mode:
		Mode.LINES:
			_play(_sound, style.sound_advance)
			_show_line(_line_index + 1)
		Mode.CHOICES:
			# Nút tự nhận cú bấm qua pressed. Chuột lọt tới đây đã bấm ngoài nút.
			if event is InputEventMouseButton or event is InputEventScreenTouch:
				return
			var focused := get_viewport().gui_get_focus_owner() as Button
			var index := _choice_buttons.find(focused)
			if index >= 0 and index < _options.size():
				_choose(index)


func _notification(what: int) -> void:
	if what != NOTIFICATION_TRANSLATION_CHANGED or not is_node_ready() or not _open:
		return
	_name.text = tr(_speaker_source).to_upper()
	_set_line_text(_is_typing())
	if _is_typing():
		_revealed_count = mini(_revealed_count, _text.get_total_character_count())
		_text.visible_characters = _revealed_count
	if _choices.visible:
		_refresh_choice_marks()


## Đọc lần lượt các câu. Người nói để trống trong câu = default_speaker. Hết câu -> finished(RESULT_DONE), hộp vẫn mở
## (người gọi tự close() hoặc nói tiếp).
func play_lines(lines: Array[DialogueLine], default_speaker: String) -> void:
	_lines = lines.filter(func(line: DialogueLine) -> bool: return line != null)
	_default_speaker = default_speaker
	_mode = Mode.LINES
	if _lines.is_empty():
		# Phát trễ một nhịp: người gọi kịp await signal sau khi gọi hàm này
		_mode = Mode.IDLE
		finished.emit.call_deferred(RESULT_DONE)
		return
	_open_box()
	_show_line(0)


## Hỏi một câu rồi hiện lựa chọn. Chọn -> finished(chỉ số), Esc -> finished(RESULT_CANCELLED) và đóng hộp.
func ask(question: String, speaker: String, options: PackedStringArray) -> void:
	if options.is_empty():
		push_warning("DialogueBox.ask: không có lựa chọn nào, coi như thoát")
		finished.emit.call_deferred(RESULT_CANCELLED)
		return
	_options = options
	_mode = Mode.CHOICES
	set_process_input(pointer_only_choices)
	_lines.clear()
	_open_box()
	_set_speaker(speaker)
	_hide_choices()
	_start_typing(question)


func close() -> void:
	if not _open:
		return
	_open = false
	_mode = Mode.IDLE
	set_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)
	_hide_choices()
	_stop_arrow()
	_play(_sound, style.sound_close)
	_animate(false)


func is_open() -> bool:
	return _open


func _open_box() -> void:
	set_process_unhandled_input(true)
	if _open:
		return
	_open = true
	# Mở hộp mới: tên người nói luôn được đóng dấu lại
	_speaker_source = ""
	_play(_sound, style.sound_open)
	_animate(true)


func _show_line(index: int) -> void:
	if index >= _lines.size():
		_finish(RESULT_DONE, false)
		return
	_line_index = index
	var line := _lines[index]
	_set_speaker(line.speaker if not line.speaker.is_empty() else _default_speaker)
	_start_typing(line.text)
	line_started.emit(index)


func _set_speaker(speaker: String) -> void:
	var changed := speaker != _speaker_source
	_speaker_source = speaker
	_name.text = tr(speaker).to_upper()
	if speaker.is_empty():
		_kill(_stamp_tween)
		_name.modulate.a = 0.0
	elif changed:
		# Hộp đang trải thì chờ giấy mở gần xong mới đóng dấu
		var opening := _tween != null and _tween.is_running() and _open
		_stamp_name(style.open_time * style.content_delay if opening else 0.0)


func _start_typing(text: String) -> void:
	_stop_arrow()
	_line_source = text
	_set_line_text(true)
	_revealed_count = 0
	_char_timer = 0.0
	if style.chars_per_second <= 0.0 or text.is_empty():
		_reveal_all()
		return
	_text.visible_characters = 0
	_ink_fx.begin(maxi(_text.get_total_character_count(), _plain.length()))
	set_process(true)


## animated: bọc thẻ mực thấm (đang chạy chữ); không thì chữ thường, RichTextLabel thôi xử lý mỗi khung
func _set_line_text(animated: bool) -> void:
	_plain = tr(_line_source)
	var escaped := InkRevealEffect.escape(_plain)
	_text.text = InkRevealEffect.wrap(escaped) if animated else escaped


func _is_typing() -> bool:
	return is_processing()


func _reveal_all() -> void:
	_revealed_count = _text.get_total_character_count()
	_on_line_revealed()


func _on_line_revealed() -> void:
	set_process(false)
	_set_line_text(false)
	_text.visible_characters = -1
	if _mode == Mode.CHOICES:
		_show_choices()
	elif _mode == Mode.LINES:
		_start_arrow()


func _show_choices() -> void:
	while _choice_buttons.size() < _options.size():
		_choice_buttons.append(_make_choice_button(_choice_buttons.size()))
	_kill(_choices_tween)
	_choices_tween = create_tween().set_parallel(true)
	for index in _choice_buttons.size():
		var button := _choice_buttons[index]
		button.visible = index < _options.size()
		if button.visible:
			button.text = _options[index]
			# Lựa chọn hiện lần lượt từ trên xuống như được viết ra
			button.modulate.a = 0.0
			_choices_tween.tween_property(button, ^"modulate:a", 1.0, style.choice_fade_time).set_delay(index * style.choice_stagger)
	_choices.visible = true
	_choice_buttons[0].grab_focus()
	_refresh_choice_marks()


func _hide_choices() -> void:
	_choices.visible = false
	for button: Button in _choice_buttons:
		if button.has_focus():
			button.release_focus()


func _make_choice_button(index: int) -> Button:
	var button := InkButton.new()
	button.skin = style.skin
	button.modal = true
	button.custom_minimum_size = Vector2(style.choice_min_width, style.skin.option_min.y)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override(&"font_size", style.choice_font)
	button.pressed.connect(_choose.bind(index))
	# Rê chuột lên lựa chọn = chọn nó, giống phím lên / xuống
	button.mouse_entered.connect(button.grab_focus)
	button.focus_entered.connect(_on_choice_focused)
	_choices.add_child(button)
	return button


func _on_choice_focused() -> void:
	if _choices.visible:
		_play(_sound, style.sound_choice_move)
	_refresh_choice_marks()


## Thêm dấu trước lựa chọn đang chọn (màu thôi khó thấy khi chỉ có 2 lựa chọn)
func _refresh_choice_marks() -> void:
	for index in _options.size():
		var button := _choice_buttons[index]
		var marker := "%s  " % style.choice_marker if button.has_focus() and not style.choice_marker.is_empty() else ""
		button.text = marker + tr(_options[index])


func _choose(index: int) -> void:
	if _mode != Mode.CHOICES or _is_typing():
		return
	_play(_sound, style.sound_choice_confirm)
	_finish(index, false)


## close_box: Esc đóng hộp ngay; xong bình thường thì để người gọi quyết định (nói tiếp, mở cửa hàng...)
func _finish(result: int, close_box: bool) -> void:
	_mode = Mode.IDLE
	set_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)
	_stop_arrow()
	_hide_choices()
	if close_box:
		close()
	finished.emit(result)


func _is_advance(event: InputEvent) -> bool:
	var mouse := event as InputEventMouseButton
	if mouse and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
		return true
	for action: StringName in advance_actions:
		if InputMap.has_action(action) and event.is_action_pressed(action):
			return true
	return false


func _start_arrow() -> void:
	_stop_arrow()
	if not is_inside_tree():
		return
	var beat := maxf(style.arrow_pulse_time, 0.05)
	_arrow.modulate.a = 1.0
	_arrow_tween = create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_arrow_tween.tween_property(_stroke, ^"position:y", style.arrow_bob, beat)
	_arrow_tween.parallel().tween_property(_arrow, ^"modulate:a", 0.45, beat)
	_arrow_tween.tween_property(_stroke, ^"position:y", 0.0, beat)
	_arrow_tween.parallel().tween_property(_arrow, ^"modulate:a", 1.0, beat)


func _stop_arrow() -> void:
	_kill(_arrow_tween)
	_arrow.modulate.a = 0.0
	_stroke.position.y = 0.0


## Vệt son mang tên đập xuống giấy: to và mờ -> lún nhẹ dưới cỡ thật -> bật về
func _stamp_name(delay: float) -> void:
	_kill(_stamp_tween)
	_name.modulate.a = 0.0
	_name.scale = Vector2.ONE * style.stamp_scale
	if not is_inside_tree():
		_name.modulate.a = 1.0
		_name.scale = Vector2.ONE
		return
	var hit := maxf(style.stamp_time, 0.01)
	_stamp_tween = create_tween()
	_stamp_tween.tween_interval(delay)
	_stamp_tween.tween_property(_name, ^"modulate:a", 1.0, hit * 0.6)
	_stamp_tween.parallel().tween_property(_name, ^"scale", Vector2(1.02, 0.94), hit) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_stamp_tween.tween_property(_name, ^"scale", Vector2.ONE, hit * 0.8) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _animate(showing: bool) -> void:
	_kill(_tween)
	if not is_inside_tree():
		# Đang bị xóa cùng NPC: không tạo tween được, ẩn / hiện ngay
		visible = showing
		return
	_tween = create_tween().set_parallel(true)
	var open := maxf(style.open_time, 0.01)
	if showing:
		visible = true
		modulate.a = 0.0
		_margin.modulate.a = 0.0
		_panel.scale = Vector2(style.unroll_from, 1.0)
		# Neo đáy + mọc lên trên: kéo offset_bottom là cả hộp trượt, nội dung dài thì hộp tự cao lên phía trên
		_box.offset_bottom = -style.bottom_margin + style.slide
		_tween.tween_property(self, ^"modulate:a", 1.0, open * 0.5).set_trans(Tween.TRANS_SINE)
		_tween.tween_property(_box, ^"offset_bottom", -style.bottom_margin, open).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		# Giấy trải ngang từ giữa, vượt nhẹ rồi nằm yên như cuộn giấy bung ra
		_tween.tween_property(_panel, ^"scale:x", 1.025, open * 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tween.tween_property(_panel, ^"scale:x", 1.0, open * 0.25).set_trans(Tween.TRANS_SINE).set_delay(open * 0.75)
		# Chữ chỉ hiện khi giấy đã trải phần lớn: không thấy chữ bị bóp méo
		_tween.tween_property(_margin, ^"modulate:a", 1.0, maxf(open * (1.0 - style.content_delay), 0.01)) \
			.set_delay(open * style.content_delay)
	else:
		var shut := maxf(style.close_time, 0.01)
		_tween.tween_property(self, ^"modulate:a", 0.0, shut).set_trans(Tween.TRANS_SINE)
		_tween.tween_property(_panel, ^"scale:x", style.roll_to, shut).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_tween.chain().tween_callback(hide)


func _apply_style() -> void:
	var skin := style.skin
	# Font Signika và màu nút theo giấy tối của skin
	theme = skin.panel_theme(true)
	_paper.skin = skin
	_paper.queue_redraw()
	_panel.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	_box.add_theme_constant_override(&"separation", -roundi(style.name_overlap))
	_plate_style.texture = skin.swipe
	_plate_style.modulate_color = style.name_plate_tint
	_plate_style.content_margin_left = style.name_padding.x
	_plate_style.content_margin_right = style.name_padding.x
	_plate_style.content_margin_top = style.name_padding.y
	_plate_style.content_margin_bottom = style.name_padding.y
	_name.add_theme_stylebox_override(&"normal", _plate_style)
	_name.theme_type_variation = UiSkin.HEADING
	_name.add_theme_font_size_override(&"font_size", style.name_font)
	_name.add_theme_color_override(&"font_color", style.name_color)
	_name.rotation = style.name_tilt
	_text.add_theme_font_size_override(&"normal_font_size", style.text_font)
	_text.add_theme_color_override(&"default_color", style.text_color)
	_text.custom_minimum_size.y = style.text_min_height
	_ink_fx.fade_time = style.ink_fade_time
	_ink_fx.drop = style.ink_drop
	_stroke.texture = skin.underline
	_stroke.self_modulate = style.text_color
	_stroke.size = style.arrow_size
	_arrow.custom_minimum_size = Vector2(style.arrow_size.x, style.arrow_size.y + maxf(style.arrow_bob, 0.0))
	_arrow.modulate.a = 0.0
	_margin.add_theme_constant_override(&"margin_left", roundi(style.padding.x))
	_margin.add_theme_constant_override(&"margin_right", roundi(style.padding.x))
	# Nhãn tên đè lên mép giấy: lề trên không nhỏ hơn phần đè, chữ không bao giờ nằm dưới nhãn
	_margin.add_theme_constant_override(&"margin_top", roundi(maxf(style.padding.y, style.name_overlap + NAME_CLEARANCE)))
	_margin.add_theme_constant_override(&"margin_bottom", roundi(style.padding.y))


## Hộp rộng box_width nhưng không vượt màn hẹp; luôn nằm giữa, cách đáy bottom_margin
func _fit_width() -> void:
	var screen := get_viewport_rect().size
	var width := maxf(minf(style.box_width, screen.x - style.padding.x * 2.0), 1.0)
	_box.offset_left = -width * 0.5
	_box.offset_right = width * 0.5
	if not (_tween and _tween.is_running()):
		_box.offset_bottom = -style.bottom_margin
	_box.offset_top = _box.offset_bottom


func _center_pivot(control: Control) -> void:
	control.pivot_offset = control.size * 0.5


func _kill(tween: Tween) -> void:
	if tween and tween.is_valid():
		tween.kill()


func _play(player: AudioStreamPlayer, stream: AudioStream) -> void:
	if stream == null:
		return
	player.stream = stream
	if player == _blip:
		player.pitch_scale = randf_range(0.90, 1.10)
	else:
		player.pitch_scale = 1.0
	player.play()
