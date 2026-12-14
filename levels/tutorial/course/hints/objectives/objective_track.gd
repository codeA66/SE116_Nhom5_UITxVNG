class_name ObjectiveTrack
extends CanvasLayer
## Dòng mục tiêu giữa mép trên màn hình: các con CourseObjective hiện lần lượt, xong cái này sang cái sau.
## Mục tiêu có marker_target thì một mũi tên vàng nhấp nhô trên vật cần tìm.

signal objective_changed(objective: CourseObjective)

@export_group("Mũi tên")
@export var marker_text: String = "▼"
@export var marker_color: Color = Color(1.0, 0.84, 0.3)
@export var marker_outline_color: Color = Color(0.25, 0.15, 0.05)
@export var marker_font_size: int = 96
@export var marker_outline_size: int = 18
@export var marker_pixel_size: float = 0.011
@export var bob_height: float = 0.3
@export var bob_time: float = 0.45
@export_group("Hiệu ứng đổi mục tiêu")
@export var pop_scale: float = 1.15
@export var pop_time: float = 0.25

var _objectives: Array[CourseObjective] = []
var _index: int = -1
var _marker: Label3D
var _bob: Tween

@onready var _panel: Control = %Panel
@onready var _label: Label = %Text


func _ready() -> void:
	for child: Node in get_children():
		var objective := child as CourseObjective
		if objective == null:
			continue
		_objectives.append(objective)
		objective.completed.connect(_on_objective_completed.bind(objective))
		if objective.progress_step:
			objective.progress_step.progressed.connect(_on_progressed.bind(objective))
	_marker = Label3D.new()
	_marker.name = "ObjectiveMarker"
	_marker.text = marker_text
	_marker.modulate = marker_color
	_marker.outline_modulate = marker_outline_color
	_marker.font_size = marker_font_size
	_marker.outline_size = marker_outline_size
	_marker.pixel_size = marker_pixel_size
	_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_marker.no_depth_test = true
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.visible = false
	_marker.top_level = true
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


func get_marker() -> Label3D:
	return _marker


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
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2.ONE * pop_scale
	create_tween().tween_property(_panel, ^"scale", Vector2.ONE, pop_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Bảng đã rời cây (đang đổi khu) thì không đặt mũi tên: global_position của node ngoài cây báo lỗi engine
	var spot := current.get_marker_position() if _marker.is_inside_tree() else Vector3.INF
	_marker.visible = spot.is_finite()
	if _marker.visible:
		_marker.global_position = spot
		_bob = create_tween().set_loops()
		_bob.tween_property(_marker, ^"global_position:y", spot.y + bob_height, bob_time).set_trans(Tween.TRANS_SINE)
		_bob.tween_property(_marker, ^"global_position:y", spot.y, bob_time).set_trans(Tween.TRANS_SINE)
	objective_changed.emit(current)


func _on_objective_completed(objective: CourseObjective) -> void:
	if objective == get_current():
		_advance()


func _on_progressed(_count: int, _required: int, objective: CourseObjective) -> void:
	if objective == get_current():
		_label.text = objective.get_display_text()
