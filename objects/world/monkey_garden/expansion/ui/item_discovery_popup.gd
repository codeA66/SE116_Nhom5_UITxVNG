class_name ItemDiscoveryPopup
extends CanvasLayer
## Bảng giới thiệu vật mới trên giấy mực tối (cùng giấy với màn Tab); hướng dẫn vẫn dừng thế giới.
## Mở: giấy bung theo chiều dọc từ giữa, nét bút dưới tiêu đề kẻ dần từ giữa ra. Chỉ chạy tween lúc mở.
signal dismissed
@export var allow_cancel: bool = false
const BLUR: Shader = preload("res://assets/shaders/screen/item_discovery/discovery_blur.gdshader")
const SKIN: UiSkin = preload("res://resources/ui/skins/ink_night.tres")
const STYLE: InventoryStyle = preload("res://resources/ui/inventory_style.tres")
const BOOTS_ICON: Texture2D = preload("res://ui/hud/icons/banana_items/banana_boots.svg")
## Lề trong giấy: ngang, dọc
const PADDING := Vector2(48.0, 36.0)
## Bề ngang giấy tối đa và lề tối thiểu tới mép màn
const MAX_WIDTH := 660.0
const SCREEN_MARGIN := 32.0
## Nét bút dưới tiêu đề: bề ngang, bề dày
const RULE_SIZE := Vector2(360.0, 16.0)
var _panel: PanelContainer
var _title: Label
var _rule: InkStroke
var _illustration: TextureRect
var _custom_holder: CenterContainer
var _body: Label
var _hint: Label
var _player: Player
var _opened_at: int
var _was_paused: bool
var _was_enabled: bool
var _open_tween: Tween

func _ready() -> void:
	layer = 60; process_mode = Node.PROCESS_MODE_ALWAYS
	var root: Control = Control.new(); root.theme = SKIN.panel_theme(true); add_child(root); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop: ColorRect = ColorRect.new(); root.add_child(backdrop); backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var blur: ShaderMaterial = ShaderMaterial.new(); blur.shader = BLUR; backdrop.material = blur
	_panel = PanelContainer.new(); root.add_child(_panel)
	_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	# Giấy tối + góc mây cuộn vẽ bằng InkPanel (CornerFrame cũ đã đổi API, không còn dùng được ở đây)
	var paper: InkPanel = InkPanel.new(); paper.skin = SKIN; paper.modal = true; _panel.add_child(paper)
	var margin: MarginContainer = MarginContainer.new(); _panel.add_child(margin)
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, roundi(PADDING.x))
	for side: String in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, roundi(PADDING.y))
	var column: VBoxContainer = VBoxContainer.new(); margin.add_child(column); column.add_theme_constant_override("separation",16)
	_title = Label.new(); _title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.theme_type_variation = UiSkin.HEADING
	_title.add_theme_font_size_override("font_size",STYLE.detail_title_font); _title.add_theme_color_override("font_color", SKIN.light); column.add_child(_title)
	_rule = InkStroke.new(); _rule.texture = SKIN.divider; _rule.tint = Color(SKIN.light, SKIN.frame_opacity); _rule.from_center = true
	_rule.custom_minimum_size = RULE_SIZE; _rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; column.add_child(_rule)
	_illustration = TextureRect.new(); _illustration.custom_minimum_size = Vector2(0,64); _illustration.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_illustration.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; column.add_child(_illustration)
	_custom_holder = CenterContainer.new(); _custom_holder.hide(); column.add_child(_custom_holder)
	_body = Label.new(); _body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_theme_font_size_override("font_size",STYLE.body_font+2); _body.add_theme_constant_override("line_spacing",6)
	_body.add_theme_color_override("font_color", SKIN.light); column.add_child(_body)
	_hint = Label.new(); _hint.text = tr("F  ·  Tiếp tục"); _hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size",STYLE.key_font); _hint.add_theme_color_override("font_color",SKIN.muted); column.add_child(_hint)
	_panel.resized.connect(_center_panel); get_viewport().size_changed.connect(_layout)
	hide(); set_process_input(false)

func present(player: Player, kind: StringName) -> void:
	if kind == &"boots": present_text(player,"GIÀY CHUỐI","Không bị trượt khi giẫm vỏ chuối. Giẫm vỏ chuối còn giúp tăng tốc chạy trong 3 giây!",BOOTS_ICON)

func present_text(player: Player, heading: String, message: String, illustration: Texture2D = null, custom_visual: Control = null) -> void:
	if visible: return
	_player = player; _was_paused = get_tree().paused; _was_enabled = player.controls_enabled
	_title.text = tr(heading); _body.text = tr(message); _hint.text = tr("F  ·  Tiếp tục")
	_illustration.texture = illustration; _illustration.visible = illustration != null
	_detach_custom_visual()
	if is_instance_valid(custom_visual):
		_custom_holder.add_child(custom_visual)
		_custom_holder.show()
	else:
		_custom_holder.hide()
	_opened_at = Time.get_ticks_msec(); player.set_controls_enabled(false); show(); get_tree().paused = true; set_process_input(true)
	_layout(); _layout.call_deferred()
	_play_open()

func _layout() -> void:
	if not is_instance_valid(_panel): return
	var width: float = minf(MAX_WIDTH,get_viewport().get_visible_rect().size.x-SCREEN_MARGIN*2.0)
	_body.custom_minimum_size.x = maxf(width-PADDING.x*2.0,160); _title.custom_minimum_size.x = maxf(width-PADDING.x*2.0,160)
	_panel.size = Vector2(width,0); _panel.reset_size(); _center_panel()

func _center_panel() -> void:
	_panel.position = (get_viewport().get_visible_rect().size-_panel.size)*0.5
	_panel.pivot_offset = _panel.size*0.5

## Giấy bung dọc từ giữa (như mở cuộn giấy), nét bút kẻ dần, chữ hiện theo
func _play_open() -> void:
	if _open_tween: _open_tween.kill()
	_panel.modulate.a = 0.0; _panel.scale = Vector2(1.0, SKIN.press_scale.y); _rule.head = 0.0
	var time: float = maxf(STYLE.open_time, 0.01)
	_open_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_open_tween.tween_property(_panel,"modulate:a",1.0,time)
	_open_tween.tween_property(_panel,"scale:y",1.0,time).set_trans(Tween.TRANS_BACK)
	_open_tween.tween_property(_rule,"head",1.0,SKIN.swipe_time*SKIN.stroke_time_ratio).set_delay(time*0.5)

func _input(event: InputEvent) -> void:
	if Time.get_ticks_msec()-_opened_at < 220 or event.is_echo(): return
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") or (allow_cancel and event.is_action_pressed("ui_cancel")):
		close(); get_viewport().set_input_as_handled()

func close() -> void:
	if not visible: return
	_detach_custom_visual()
	hide(); set_process_input(false); get_tree().paused = _was_paused
	get_tree().create_timer(0.1).timeout.connect(func() -> void:
		if is_instance_valid(_player): _player.set_controls_enabled(_was_enabled))
	dismissed.emit()

func _detach_custom_visual() -> void:
	if _custom_holder == null:
		return
	for child: Node in _custom_holder.get_children():
		_custom_holder.remove_child(child)
	_custom_holder.hide()

func _exit_tree() -> void:
	if visible and is_instance_valid(get_tree()): get_tree().paused = _was_paused
