class_name InteractionPrompt
extends PanelContainer
## Serif và nét trang trí bám điểm 3D; chỉ process khi có focus hoặc đang fade-out.
## Chơi cảm ứng và vật dùng được: gợi ý thành nút bấm được (đăng ký với TouchControls), song song với nút ở góc màn.
const Style = preload("res://resources/ui/hud_style.gd")
@export_group("Binding")
@export var interactor: InteractorComponent
@export var action: StringName = &"interact"
@export var style: Style = preload("res://resources/ui/hud_style.tres")
var _target: InteractableComponent
var _camera: Camera3D
var _alpha: float = 0.0
var _anchor: Vector2 = Vector2.ZERO
var _key_style: StyleBoxFlat = StyleBoxFlat.new()
var _empty: StyleBoxEmpty = StyleBoxEmpty.new()
## Ô tròn cho chế độ cảm ứng (giống nút trên màn); ô vuông _key_style cho bàn phím
var _touch_style: StyleBoxFlat = StyleBoxFlat.new()
var _touch_icon: TextureRect
## Khung nút nổi (cảm ứng)
var _touch_panel: StyleBoxFlat = StyleBoxFlat.new()
var _tappable: bool = false
@onready var _key_label: Label = %KeyLabel
@onready var _action_label: Label = %ActionLabel
@onready var _key_box: PanelContainer = $HBox/KeyBox
@onready var _row: HBoxContainer = $HBox
## Không gọi process mãi khi HUD vừa nạp mà chưa có vật tương tác.
func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	apply_style()
	hide()
	set_process(false)
	if interactor != null: interactor.focus_changed.connect(_on_focus_changed)
	Settings.bindings_changed.connect(_refresh_text)
	# Chạm màn / dùng lại bàn phím lúc khung đang hiện: đổi ngay giữa chữ phím và biểu tượng nút
	TouchControls.mode_changed.connect(_on_touch_mode_changed)
	TouchControls.target_held.connect(_on_target_held)

func _exit_tree() -> void:
	TouchControls.unregister_target(self)

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh_text.call_deferred()
## Dùng cùng Resource, không dùng font/menu state hoặc sửa widget menu.
func apply_style() -> void:
	theme = style.theme
	add_theme_stylebox_override(&"panel",_empty)
	_key_style.bg_color = style.ink
	_key_style.border_color = style.gold
	_key_style.set_border_width_all(maxi(roundi(style.stroke_width()),1))
	_key_style.set_corner_radius_all(2)
	_touch_style.bg_color = style.ink
	_touch_style.border_color = style.gold
	_touch_style.set_border_width_all(maxi(roundi(style.stroke_width()),1))
	_touch_style.set_corner_radius_all(512)
	_touch_style.anti_aliasing = true
	_touch_panel.bg_color = Color(style.ink,0.9)
	_touch_panel.border_color = style.gold
	_touch_panel.set_border_width_all(maxi(roundi(style.stroke_width()),2))
	_touch_panel.set_corner_radius_all(512)
	_touch_panel.anti_aliasing = true
	var padding: Vector2 = style.prompt_touch_padding.clamp(Vector2.ZERO,Vector2(200,200))
	_touch_panel.content_margin_left = padding.x
	_touch_panel.content_margin_right = padding.x
	_touch_panel.content_margin_top = padding.y
	_touch_panel.content_margin_bottom = padding.y
	if _touch_icon == null:
		_touch_icon = TextureRect.new()
		_touch_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_touch_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_touch_icon.mouse_filter = MOUSE_FILTER_IGNORE
		_key_box.add_child(_touch_icon)
	_row.add_theme_constant_override(&"separation",maxi(style.prompt_gap,0))
	_key_label.add_theme_font_size_override(&"font_size",clampi(style.prompt_key_font,1,64))
	_action_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_key_label.add_theme_color_override(&"font_color",style.gold)
	_action_label.add_theme_color_override(&"font_color",style.ivory)
	for label: Label in [_key_label,_action_label]:
		label.add_theme_color_override(&"font_outline_color",style.text_outline_color)
		label.add_theme_constant_override(&"outline_size",clampi(style.text_outline_size,0,8))
	_apply_key_mode()
	reset_size()
## Vị trí cần cập nhật theo camera; không tìm group/overlap hoặc dựng lại UI trong vòng này.
func _process(delta: float) -> void:
	if not is_instance_valid(_target) or not _target.enabled:
		_target = null
		if _tappable: _set_tappable(false)
	var has_target: bool = _target != null
	if has_target:
		if not is_instance_valid(_camera): _camera = get_viewport().get_camera_3d()
		if _camera == null: return
		var world: Vector3 = _target.get_prompt_position()
		if _camera.is_position_behind(world):
			hide()
			return
		_anchor = _camera.unproject_position(world)+style.prompt_offset-Vector2(size.x*0.5,0)
		# Nút cao hơn dòng chữ: nâng lên để mép dưới giữ chỗ cũ, không che vật
		if _tappable: _anchor.y -= maxf(size.y-style.prompt_key_size.y,0)
		_anchor = _anchor.clamp(Vector2.ZERO,(get_viewport_rect().size-size).max(Vector2.ZERO))
		_alpha = minf(_alpha+delta/maxf(style.prompt_appear_time,0.001),1.0)
	else:
		_alpha = maxf(_alpha-delta/maxf(style.prompt_fade_time,0.001),0.0)
	position = _anchor+Vector2(0,clampf(style.prompt_slide,-64,64)*(1.0-_alpha))
	modulate.a = _alpha
	visible = _alpha>0.0
	if not has_target and _alpha<=0.0: set_process(false)
## Đổi mục tiêu không nhấp nháy từ zero; binding được đọc lại khi focus mới.
func _on_focus_changed(target: InteractableComponent) -> void:
	_target = target
	if is_instance_valid(target):
		_camera = get_viewport().get_camera_3d()
		_refresh_text()
	else:
		_set_tappable(false)
	if not is_instance_valid(target) and get_tree().paused:
		# Game đang dừng (trình diễn nhận kỹ năng...) thì _process không chạy để mờ dần: ẩn ngay
		_alpha = 0.0
		hide()
	set_process(is_instance_valid(target) or _alpha>0.0)

func _refresh_text() -> void:
	if not is_instance_valid(_target):
		return
	var shows_hint := not _target.unavailable_prompt_text.is_empty() and interactor != null \
		and not _target.can_interact(interactor.owner as Node3D)
	_key_box.visible = not shows_hint
	_action_label.text = tr(_target.unavailable_prompt_text if shows_hint else _target.prompt_text).to_upper()
	_set_tappable(not shows_hint and TouchControls.is_touch_mode())
	_apply_key_mode()
	reset_size()

## Nhận chạm chỉ lúc vật dùng được; đang mờ dần thì không nhận nữa
func _set_tappable(value: bool) -> void:
	_tappable = value
	if value:
		TouchControls.register_target(self,action)
	else:
		TouchControls.unregister_target(self)

func _on_target_held(held_action: StringName, held: bool) -> void:
	if held_action != action: return
	pivot_offset = size*0.5
	scale = Vector2.ONE*(style.prompt_touch_held_scale if held and _tappable else 1.0)

func _on_touch_mode_changed(_touch: bool) -> void:
	if is_instance_valid(_target):
		_refresh_text()
		return
	_set_tappable(false)
	_apply_key_mode()
	reset_size()

## Cảm ứng: ô tròn có biểu tượng nút Tương tác; bố cục thiếu nút đó hoặc chơi bàn phím thì hiện chữ phím.
func _apply_key_mode() -> void:
	var icon: Texture2D = _get_touch_icon()
	_touch_icon.texture = icon
	_touch_icon.visible = icon != null
	_key_label.visible = icon == null
	_key_label.text = _get_key_text()
	var side: float = clampf(style.prompt_touch_icon,1,200) if _tappable else maxf(style.prompt_key_size.y,1)
	_key_box.custom_minimum_size = Vector2(side,side) if icon != null \
		else Vector2(maxf(style.prompt_key_size.x,1),side)
	_key_box.add_theme_stylebox_override(&"panel",_touch_style if icon != null else _key_style)
	add_theme_stylebox_override(&"panel",_touch_panel if _tappable else _empty)
	var screen: Vector2 = get_viewport_rect().size
	custom_minimum_size = style.prompt_touch_size.clamp(Vector2.ZERO,screen*0.5) if _tappable else Vector2.ZERO
	var font_size: int = clampi(style.prompt_touch_font if _tappable else style.prompt_font,1,64)
	_action_label.add_theme_font_size_override(&"font_size",font_size)
	var width: float = clampf(style.prompt_touch_text_width if _tappable else style.prompt_text_width,20,screen.x*0.5)
	if _tappable:
		# Khung ôm sát chữ ngắn, không chừa khoảng trống bên phải
		var font: Font = _action_label.get_theme_font(&"font")
		width = minf(width,ceilf(font.get_string_size(_action_label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x)+2.0)
	_action_label.custom_minimum_size.x = width
	_row.alignment = BoxContainer.ALIGNMENT_CENTER if _tappable else BoxContainer.ALIGNMENT_BEGIN
	queue_redraw()

func _get_touch_icon() -> Texture2D:
	if not TouchControls.is_touch_mode() or TouchControls.get_layout() == null:
		return null
	var button: TouchButtonData = TouchControls.get_layout().find_button(action)
	return button.icon if button != null else null

## Không gán cứng phím để người chơi đổi binding vẫn có prompt đúng.
func _get_key_text() -> String:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key: InputEventKey = event as InputEventKey
			return OS.get_keycode_string(key.physical_keycode if key.physical_keycode!=KEY_NONE else key.keycode)
		return event.as_text()
	return "?"
## Nét mờ về hai đầu và hạt thoi nhỏ, không đặt nền hộp lớn lên vật thể.
func _draw() -> void:
	# Nút nổi đã có viền, nét trang trí phía trên làm rối
	if _tappable: return
	var middle: Vector2 = Vector2(size.x*0.5,-style.prompt_rule_gap)
	var half: float = clampf(style.prompt_rule_width*0.5,0,512)
	var gap: float = maxf(style.prompt_diamond_size*2,0)
	for index: int in range(8):
		var a: float = float(index)/8.0
		var b: float = float(index+1)/8.0
		var tint: Color = Color(style.gold,(1.0-a)*0.8)
		for side_index: int in range(2):
			var side: float = float(side_index)*2.0-1.0
			draw_line(middle+Vector2(side*lerpf(gap,half,a),0),middle+Vector2(side*lerpf(gap,half,b),0),tint,style.stroke_width(),true)
	var d: float = maxf(style.prompt_diamond_size,0)
	draw_line(middle+Vector2(0,-d),middle+Vector2(d,0),style.gold,style.stroke_width(),true)
	draw_line(middle+Vector2(d,0),middle+Vector2(0,d),style.gold,style.stroke_width(),true)
	draw_line(middle+Vector2(0,d),middle+Vector2(-d,0),style.gold,style.stroke_width(),true)
	draw_line(middle+Vector2(-d,0),middle+Vector2(0,-d),style.gold,style.stroke_width(),true)
