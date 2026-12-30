class_name OccludedSilhouette
extends Node
## Bóng một màu hiện xuyên vật che khi nhân vật đứng khuất sau tường, cột... (kiểu Death's Door). Tường giữ nguyên.
## Vẽ bằng bản hình riêng qua RenderingServer, dùng chung mesh và khung xương với model: không đụng material_overlay /
## material_override (nháy trúng đòn, viền, đóng băng, tan biến đang dùng) và các script quét MeshInstance3D không thấy.
## Hiệu năng: vài tia dò mỗi check_interval; chỉ khi có thể bị che mới vẽ và đồng bộ mỗi frame. Tia chỉ quyết định bật tắt,
## còn pixel nào bị che là do GPU so độ sâu nên luôn khớp hình.
## Loại nhân vật mới: kế thừa, viết lại _is_wanted() (lúc nào được hiện bóng).

## Quá số này thì xoá bộ nhớ đệm: id của đạn, mảnh vỡ đã mất không dùng lại nữa
const SCENERY_CACHE_LIMIT: int = 2048

## Nhân vật cần dò; trống = node cha
@export var body: Node3D
## Nhánh chứa model. Chỉ lấy MeshInstance3D đặc, bỏ hiệu ứng trong suốt
@export var visual: Node3D
## Vật liệu trong look/: đổi màu, độ đậm, min_gap ở next_pass của nó
@export var material: ShaderMaterial

@export_group("Dò vật che")
@export_flags_3d_physics var occluder_mask: int = 1
## Dò thêm theo khối hình của cảnh: mũ cột, mái cổng, cánh buồm có va chạm nhỏ hơn hình hoặc không có va chạm
@export var check_scenery: bool = true
## Khối hình to hơn cỡ này (mây nền, vách đá xa, cả dãy cây ghép chung) thì bỏ qua: khung bao quá thô, lúc nào cũng trúng
@export_range(1.0, 200.0, 1.0, "suffix:m") var scenery_max_size: float = 24.0
## Độ cao các điểm dò trên thân (m)
@export var sample_heights: PackedFloat32Array = [0.3, 0.9, 1.5]
## Dò thêm hai bên thân cách tâm bấy nhiêu mét, để bóng kịp hiện khi mới khuất nửa người. 0 = chỉ dò giữa thân
@export_range(0.0, 3.0, 0.05, "suffix:m") var side_offset: float = 0.45
@export_range(0.0, 0.5, 0.01, "suffix:s") var check_interval: float = 0.05
## Hết bị che vẫn giữ thêm chừng này giây: chạy dọc hàng cột thì không nhấp nháy
@export_range(0.0, 1.0, 0.01, "suffix:s") var linger: float = 0.12

## Hình này có tính là vật che không, theo instance id. Dùng chung cho mọi nhân vật để không phải leo cây node lại
static var _scenery: Dictionary[int, bool] = {}

var _sources: Array[MeshInstance3D] = []
var _instances: Array[RID] = []
var _shown_flags: Array[bool] = []
var _collected: bool = false
var _shown: bool = false
var _check_left: float = 0.0
var _linger_left: float = 0.0
## Dùng lại một query cho mọi lần dò
var _query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	set_process(false)
	# Đồng bộ sau khi nhân vật và animation đã cập nhật trong frame
	process_priority = 100
	if body == null:
		body = get_parent() as Node3D
	if body == null or visual == null or material == null:
		push_error("%s cần body, visual và material" % get_path())
		set_active(false)
		return
	_query.collision_mask = occluder_mask
	# Lệch nhịp giữa các con quái để không dồn tia dò vào cùng một tick
	_check_left = randf() * check_interval


func _exit_tree() -> void:
	_release()


func _physics_process(delta: float) -> void:
	_check_left -= delta
	_linger_left -= delta
	if _check_left > 0.0:
		return
	_check_left = check_interval
	if not _is_wanted():
		_set_shown(false)
		return
	if _is_occluded():
		_linger_left = linger
		_set_shown(true)
	elif _linger_left <= 0.0:
		_set_shown(false)


func _process(_delta: float) -> void:
	for i: int in _sources.size():
		var source := _sources[i]
		var on: bool = is_instance_valid(source) and _can_mirror(source)
		if on:
			RenderingServer.instance_set_transform(_instances[i], source.get_global_transform_interpolated())
		if on != _shown_flags[i]:
			_shown_flags[i] = on
			RenderingServer.instance_set_visible(_instances[i], on)


func is_shown() -> bool:
	return _shown


## Tắt hẳn phần dò khi không cần (quái không đuổi ai): không còn chạy mỗi tick
func set_active(active: bool) -> void:
	set_physics_process(active)
	if not active:
		_set_shown(false)


## Lớp con viết lại: nhân vật có đang được phép hiện bóng không
func _is_wanted() -> bool:
	return true


func _is_occluded() -> bool:
	var camera := body.get_viewport().get_camera_3d()
	# Chỉ với camera chơi: camera cắt cảnh có góc quay riêng, hiện bóng vào đó là hỏng cảnh
	if camera == null or not camera.get_parent() is CameraRig:
		return false
	var eye: Vector3 = camera.global_position
	var side: Vector3 = camera.global_basis.x * side_offset
	for height: float in sample_heights:
		var point: Vector3 = body.global_position + Vector3.UP * height
		if _is_blocked(point, eye):
			return true
		if side_offset > 0.0 and (_is_blocked(point + side, eye) or _is_blocked(point - side, eye)):
			return true
	if check_scenery:
		# Đắt hơn tia va chạm nên chỉ dò giữa thân, và chỉ khi va chạm không thấy gì
		for height: float in sample_heights:
			if _is_behind_scenery(body.global_position + Vector3.UP * height, eye):
				return true
	return false


func _is_blocked(from: Vector3, to: Vector3) -> bool:
	_query.from = from
	_query.to = to
	return not body.get_world_3d().direct_space_state.intersect_ray(_query).is_empty()


func _is_behind_scenery(from: Vector3, to: Vector3) -> bool:
	for id: int in RenderingServer.instances_cull_ray(from, to, body.get_world_3d().scenario):
		if _is_scenery(id, from):
			return true
	return false


## Khối hình bao cả điểm dò (sàn, phòng ghép một mesh) thì không nói lên điều gì: để tia va chạm lo
func _is_scenery(id: int, point: Vector3) -> bool:
	var geometry := instance_from_id(id) as GeometryInstance3D
	if geometry == null:
		return false
	if not _scenery.has(id):
		if _scenery.size() >= SCENERY_CACHE_LIMIT:
			_scenery.clear()
		_scenery[id] = _can_occlude(geometry)
	if not _scenery[id]:
		return false
	var box: AABB = geometry.get_aabb()
	return not box.has_point(geometry.to_local(point)) and (geometry.global_transform * box).get_longest_axis_size() <= scenery_max_size


## Hạt, chữ và hình trên nhân vật, đạn, vật phẩm không tính: đánh nhau chỗ trống mà bóng nhấp nháy thì rối
func _can_occlude(geometry: GeometryInstance3D) -> bool:
	var mesh: Mesh = null
	if geometry is MeshInstance3D:
		mesh = (geometry as MeshInstance3D).mesh
	elif geometry is MultiMeshInstance3D and (geometry as MultiMeshInstance3D).multimesh != null:
		mesh = (geometry as MultiMeshInstance3D).multimesh.mesh
	if mesh == null or not _is_solid(geometry, mesh):
		return false
	var node: Node = geometry
	while node != null:
		if node is CharacterBody3D or node is Area3D or node is RigidBody3D:
			return false
		node = node.get_parent()
	return true


func _set_shown(shown: bool) -> void:
	if shown == _shown:
		return
	_shown = shown
	if shown:
		if not _collected:
			_collect()
		_process(0.0)
	else:
		for i: int in _instances.size():
			RenderingServer.instance_set_visible(_instances[i], false)
			_shown_flags[i] = false
	set_process(shown)


## Mesh đang ẩn (nhấp nháy, dịch chuyển) hoặc đang bị hiệu ứng khác thay hẳn vật liệu (tan biến) thì không có bóng
func _can_mirror(source: MeshInstance3D) -> bool:
	return source.is_visible_in_tree() and source.material_override == null


## Gom một lần ở lần đầu bị che: phần lớn quái không bao giờ cần tới
func _collect() -> void:
	_collected = true
	var scenario: RID = body.get_world_3d().scenario
	for node: Node in visual.find_children("*", "MeshInstance3D", true, false):
		var source := node as MeshInstance3D
		if source.mesh == null or not _is_solid(source, source.mesh):
			continue
		var instance: RID = RenderingServer.instance_create2(source.mesh.get_rid(), scenario)
		var skin: SkinReference = source.get_skin_reference()
		if skin != null:
			RenderingServer.instance_attach_skeleton(instance, skin.get_skeleton())
		RenderingServer.instance_geometry_set_material_override(instance, material.get_rid())
		RenderingServer.instance_geometry_set_cast_shadows_setting(instance, RenderingServer.SHADOW_CASTING_SETTING_OFF)
		RenderingServer.instance_set_layer_mask(instance, source.layers)
		RenderingServer.instance_set_visible(instance, false)
		_sources.append(source)
		_instances.append(instance)
		_shown_flags.append(false)


## Vệt sáng, quầng, mây, khối cảnh báo là hiệu ứng trong suốt: không phải thân nhân vật, cũng không che được ai
func _is_solid(geometry: GeometryInstance3D, mesh: Mesh) -> bool:
	if geometry.material_override != null:
		return not _is_see_through(geometry.material_override)
	for surface: int in mesh.get_surface_count():
		var look: Material = mesh.surface_get_material(surface)
		if geometry is MeshInstance3D:
			look = (geometry as MeshInstance3D).get_active_material(surface)
		if not _is_see_through(look):
			return true
	return false


func _is_see_through(look: Material) -> bool:
	if look is BaseMaterial3D:
		return (look as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA
	if look is ShaderMaterial and (look as ShaderMaterial).shader != null:
		# Shader không cho hỏi thẳng có trong suốt không: ghi ALPHA mà không ghi độ sâu, hoặc cộng sáng, là trong suốt
		var code: String = (look as ShaderMaterial).shader.code
		if code.contains("depth_draw_always") or code.contains("depth_prepass_alpha") or code.contains("ALPHA_SCISSOR"):
			return false
		return code.contains("blend_add") or code.contains("ALPHA =") or code.contains("ALPHA=")
	return false


func _release() -> void:
	set_process(false)
	for instance: RID in _instances:
		RenderingServer.free_rid(instance)
	_instances.clear()
	_sources.clear()
	_shown_flags.clear()
	_collected = false
	_shown = false
