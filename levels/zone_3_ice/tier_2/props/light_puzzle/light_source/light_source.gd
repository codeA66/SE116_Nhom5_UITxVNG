class_name LightSource
extends Node3D
## Bệ nguồn sáng: bắn một tia nằm ngang theo +Z cục bộ, phản xạ qua gương (LightBeamTarget) tới khi chạm vật chặn.
## Không dò tia mỗi frame: chỉ dò ở khung vật lý kế tiếp sau request_retrace() (gương xoay xong, cửa mở, bật nguồn),
## rồi tắt _physics_process. Người chơi / quái không nằm trong beam_mask nên không chặn tia.
## Có required_flag và nút InteractableComponent con: người chơi bấm bệ để đặt cờ (bật nguồn). Nạp lại khi đã có cờ thì sáng sẵn.

signal path_changed

const GROUP := &"light_source"

## Tắt hẳn nguồn (code bật lại bằng set_active)
@export var active: bool = true
## Có cờ này mới phát sáng (trống = luôn phát). Dùng khi phải bật nguồn ở phòng khác.
@export var required_flag: StringName
## Điểm tia bắt đầu, theo toạ độ cục bộ (khớp ống ngắm của model)
@export var beam_offset: Vector3 = Vector3(0.0, 1.2, 0.75)
@export_range(1.0, 300.0, 0.5) var max_length: float = 80.0
## Số lần phản xạ tối đa: chặn vòng lặp giữa các gương
@export_range(0, 64, 1) var max_bounces: int = 12
## world + light_beam
@export_flags_3d_physics var beam_mask: int = 1025

@export_group("Hình tia")
@export_range(0.01, 1.0, 0.01) var beam_width: float = 0.14
@export var beam_color: Color = Color(1.0, 0.16, 0.1)

## Số khung vật lý còn chờ trước khi dò: thân va chạm vừa thêm / vừa dời chỉ vào không gian vật lý ở bước mô phỏng
## kế tiếp, mà _physics_process chạy TRƯỚC bước đó, nên dò ngay khung đầu sẽ trượt qua vật mới
const RETRACE_DELAY_FRAMES := 2

var _pending_frames: int = 0
var _points: PackedVector3Array = PackedVector3Array()
var _touched: Dictionary[LightBeamTarget, bool] = {}
var _segments: Array[MeshInstance3D] = []
var _material: StandardMaterial3D
var _mesh: CylinderMesh

@onready var _crystal: Node3D = find_child("Crystal", true, false) as Node3D
@onready var _glow: Light3D = get_node_or_null(^"Glow") as Light3D
@onready var _button: InteractableComponent = get_node_or_null(^"InteractableComponent") as InteractableComponent


func _ready() -> void:
	add_to_group(GROUP)
	_build_visuals()
	set_physics_process(false)
	var waiting := not required_flag.is_empty() and not GameState.has_flag(required_flag)
	if waiting:
		GameState.progress_changed.connect(_on_progress_changed)
	if _button:
		_button.enabled = waiting
		_button.interacted.connect(_on_button_interacted)
	# trong khu (ZoneRoot) tường chỉ vào không gian vật lý sau combat_ready: dò sớm hơn thì tia xuyên tường
	await ZoneRoot.wait_combat_ready(self)
	request_retrace()


func _physics_process(_delta: float) -> void:
	_pending_frames -= 1
	if _pending_frames > 0:
		return
	set_physics_process(false)
	_trace()


## Dò lại tia sau RETRACE_DELAY_FRAMES khung vật lý (gọi nhiều lần liền nhau vẫn chỉ dò 1 lần)
func request_retrace() -> void:
	_pending_frames = RETRACE_DELAY_FRAMES
	set_physics_process(true)


func get_path_points() -> PackedVector3Array:
	return _points


func is_on() -> bool:
	return active and (required_flag.is_empty() or GameState.has_flag(required_flag))


func set_active(value: bool) -> void:
	active = value
	request_retrace()


func _on_progress_changed() -> void:
	if GameState.has_flag(required_flag):
		GameState.progress_changed.disconnect(_on_progress_changed)
		if _button:
			_button.enabled = false
		request_retrace()


func _on_button_interacted(_interactor: Node3D) -> void:
	if not required_flag.is_empty():
		GameState.set_flag(required_flag)


func _trace() -> void:
	var points := PackedVector3Array()
	var touched: Dictionary[LightBeamTarget, bool] = {}
	if is_on() and is_inside_tree():
		var space := get_world_3d().direct_space_state
		var origin := global_transform * beam_offset
		var dir := global_basis.z
		dir.y = 0.0
		dir = dir.normalized()
		var left := max_length
		var bounces := 0
		var exclude: Array[RID] = []
		points.append(origin)
		while left > 0.001:
			var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * left, beam_mask, exclude)
			var hit := space.intersect_ray(query)
			if hit.is_empty():
				points.append(origin + dir * left)
				break
			var at: Vector3 = hit.position
			points.append(at)
			left -= origin.distance_to(at)
			var target := _target_of(hit.collider as Node)
			if target == null:
				break
			touched[target] = true
			if bounces >= max_bounces:
				break
			var next := target.redirect(dir, at, hit.normal as Vector3)
			if next.is_zero_approx():
				break
			bounces += 1
			dir = next.normalized()
			origin = at
			# bỏ qua chính vật vừa chạm ở lần dò sau, không thì tia bắt đầu ngay trên mặt nó sẽ chạm lại
			exclude = [hit.rid as RID]
	_points = points
	_update_visuals()
	for t: LightBeamTarget in _touched:
		if is_instance_valid(t) and not touched.has(t):
			t.beam_exited()
	for t: LightBeamTarget in touched:
		if not _touched.has(t):
			t.beam_entered()
	_touched = touched
	path_changed.emit()


func _target_of(node: Node) -> LightBeamTarget:
	while node != null and node != self:
		if node is LightBeamTarget:
			return node as LightBeamTarget
		node = node.get_parent()
	return null


# ---------- hình tia: mỗi đoạn 1 ống trụ dùng chung mesh + material, tạo sẵn 1 lần ----------
func _build_visuals() -> void:
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.albedo_color = beam_color
	_mesh = CylinderMesh.new()
	_mesh.top_radius = beam_width * 0.5
	_mesh.bottom_radius = beam_width * 0.5
	_mesh.height = 1.0
	_mesh.radial_segments = 6
	_mesh.rings = 1
	_mesh.material = _material
	for i in max_bounces + 1:
		var seg := MeshInstance3D.new()
		seg.mesh = _mesh
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		seg.top_level = true
		seg.visible = false
		add_child(seg)
		_segments.append(seg)


func _update_visuals() -> void:
	var on := _points.size() >= 2
	if _crystal:
		_crystal.visible = on
	if _glow:
		_glow.visible = on
	for i in _segments.size():
		var seg := _segments[i]
		if i + 1 >= _points.size():
			seg.visible = false
			continue
		var a := _points[i]
		var b := _points[i + 1]
		var length := a.distance_to(b)
		if length < 0.001:
			seg.visible = false
			continue
		var axis := (b - a) / length
		@warning_ignore("shadowed_variable_base_class")
		var basis := Basis(Quaternion(Vector3.UP, axis)) * Basis.from_scale(Vector3(1.0, length, 1.0))
		seg.global_transform = Transform3D(basis, (a + b) * 0.5)
		seg.visible = true
