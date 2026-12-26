class_name ObjectiveTrack
extends CanvasLayer
## Dòng mục tiêu giữa mép trên màn hình: các con CourseObjective hiện lần lượt, xong cái này sang cái sau.
## Nền là vệt bút lông tối quét ngang mỗi lần đổi mục tiêu, chữ Signika sáng hiện sau vệt (giống banner nhận đồ).
## Mục tiêu có marker_target thì một mũi tên vàng nhấp nhô trên vật cần tìm.
## Mũi tên là khối nón 3D chúc xuống, không dùng chữ "▼": font mặc định thiếu ký tự này, bản web không mượn được
## font máy nên mũi tên chữ biến mất.

signal objective_changed(objective: CourseObjective)

@export_group("Mũi tên")
@export var marker_color: Color = Color(1.0, 0.84, 0.3)
@export var marker_outline_color: Color = Color(0.25, 0.15, 0.05)
## Bán kính miệng nón (m)
@export_range(0.05, 2.0, 0.01) var marker_radius: float = 0.3
## Chiều dài từ miệng tới mũi nón (m)
@export_range(0.05, 3.0, 0.01) var marker_length: float = 0.55
## Độ dày viền tối quanh nón (m), 0 = không viền
@export_range(0.0, 0.5, 0.01) var marker_outline_width: float = 0.06
@export_range(3, 32) var marker_segments: int = 12
@export var bob_height: float = 0.3
@export var bob_time: float = 0.45
@export_group("Giấy mực")
@export var skin: UiSkin = preload("res://resources/ui/skins/ink_night.tres")
## Để trống = vệt xám của skin (hover_swipe)
@export var stroke_texture: Texture2D
@export var stroke_tint: Color = Color(0.24, 0.23, 0.22, 0.92)
@export var text_outline: Color = Color(0.114, 0.122, 0.133, 0.9)
@export_group("Hiệu ứng đổi mục tiêu")
## Giây vệt bút quét hết bề ngang
@export_range(0.05, 2.0, 0.01) var sweep_time: float = 0.3
## Chữ bắt đầu hiện sau khi vệt quét được bấy nhiêu giây
@export_range(0.0, 2.0, 0.01) var text_delay: float = 0.12
@export_range(0.01, 2.0, 0.01) var text_fade_time: float = 0.2

var _objectives: Array[CourseObjective] = []
var _index: int = -1
var _marker: MeshInstance3D
var _bob: Tween
var _reveal: Tween

@onready var _panel: Control = %Panel
@onready var _label: Label = %Text
@onready var _stroke: InkStroke = %Stroke


func _ready() -> void:
	_stroke.texture = stroke_texture if stroke_texture != null else skin.hover_swipe
	_stroke.tint = stroke_tint
	_label.add_theme_color_override(&"font_color", skin.light)
	_label.add_theme_color_override(&"font_outline_color", text_outline)
	for child: Node in get_children():
		var objective := child as CourseObjective
		if objective == null:
			continue
		_objectives.append(objective)
		objective.completed.connect(_on_objective_completed.bind(objective))
		if objective.progress_step:
			objective.progress_step.progressed.connect(_on_progressed.bind(objective))
	_marker = _make_cone(marker_radius, marker_length, marker_color, 0)
	_marker.name = "ObjectiveMarker"
	_marker.visible = false
	_marker.top_level = true
	if marker_outline_width > 0.0:
		# Viền: nón tối to hơn vẽ trước, nón vàng đè lên; cả hai bỏ kiểm tra độ sâu nên luôn thấy qua tường
		var outline := _make_cone(marker_radius + marker_outline_width, marker_length + marker_outline_width * 2.0,
				marker_outline_color, -1)
		outline.position.y = -marker_outline_width * 0.5
		_marker.add_child(outline)
	add_child(_marker)
	_panel.visible = false
	# Chờ cả khu sẵn sàng: chỗ nhặt đã nhặt từ trước tự xoá trong _ready của nó, mục tiêu đó phải được bỏ qua
	_advance.call_deferred()


func _notification(what: int) -> void:
	# Đổi ngôn ngữ giữa chừng (menu tạm dừng): chữ mục tiêu ghép số nên phải dựng lại
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready() and get_current() != null:
		_label.text = get_current().get_display_text()


func get_current() -> CourseObjective:
	return _objectives[_index] if _index >= 0 and _index < _objectives.size() else null


func get_marker() -> MeshInstance3D:
	return _marker


## Nón chúc mũi xuống, gốc node ở giữa nón (CylinderMesh có tâm ở giữa); marker_height của mục tiêu là độ cao tâm nón
func _make_cone(radius: float, length: float, color: Color, priority: int) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = 0.0
	mesh.height = length
	mesh.radial_segments = marker_segments
	mesh.rings = 0
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.no_depth_test = true
	material.render_priority = priority
	mesh.material = material
	var cone := MeshInstance3D.new()
	cone.mesh = mesh
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return cone


func _advance() -> void:
	_index += 1
	while _index < _objectives.size() and _objectives[_index].is_done():
		_index += 1
	_show_current()


func _show_current() -> void:
	var current := get_current()
	if _bob:
		_bob.kill()
	if current == null:
		_panel.visible = false
		_marker.visible = false
		objective_changed.emit(null)
		return
	_label.text = current.get_display_text()
	_panel.visible = true
	# Bề ngang bảng theo chữ mới (chữ ngắn hơn thì co lại) và luôn giữa màn: đặt offset hai bên quanh neo giữa
	var width: float = _panel.get_combined_minimum_size().x
	_panel.offset_left = -width * 0.5
	_panel.offset_right = width * 0.5
	_play_reveal()
	# Bảng đã rời cây (đang đổi khu) thì không đặt mũi tên: global_position của node ngoài cây báo lỗi engine
	var spot := current.get_marker_position() if _marker.is_inside_tree() else Vector3.INF
	_marker.visible = spot.is_finite()
	if _marker.visible:
		_marker.global_position = spot
		_bob = create_tween().set_loops()
		_bob.tween_property(_marker, ^"global_position:y", spot.y + bob_height, bob_time).set_trans(Tween.TRANS_SINE)
		_bob.tween_property(_marker, ^"global_position:y", spot.y, bob_time).set_trans(Tween.TRANS_SINE)
	objective_changed.emit(current)


## Vệt bút quét từ trái sang, chữ hiện dần theo sau
func _play_reveal() -> void:
	if _reveal:
		_reveal.kill()
	_stroke.tail = 0.0
	_stroke.head = 0.0
	_label.modulate.a = 0.0
	_reveal = create_tween().set_parallel()
	_reveal.tween_property(_stroke, ^"head", 1.0, sweep_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_reveal.tween_property(_label, ^"modulate:a", 1.0, text_fade_time).set_delay(text_delay)


func _on_objective_completed(objective: CourseObjective) -> void:
	if objective == get_current():
		_advance()


func _on_progressed(_count: int, _required: int, objective: CourseObjective) -> void:
	if objective == get_current():
		_label.text = objective.get_display_text()
