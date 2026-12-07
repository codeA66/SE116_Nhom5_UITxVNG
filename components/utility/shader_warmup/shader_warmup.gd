class_name ShaderWarmup
extends Node
## Renderer Compatibility biên dịch shader vào lần đầu một vật liệu được vẽ, nên lần đầu chém trúng, thổi gió,
## quái chết... bị đứng hình 0.2–0.5 s. Renderer này không có precompile; tài liệu Godot khuyên cho mọi vật liệu
## hiện ít nhất một frame lúc nạp màn. Node này làm việc đó khi vào khu, lúc màn còn phủ đen.
## Tự quét mesh / multimesh / particle 3D và CanvasItem có material trong khu và autoload (pool hiệu ứng), cộng thêm
## node / scene / material do group SOURCE_GROUP đưa ra (quái chờ trận...) và data.extra_scenes.
## Hiệu ứng mới nằm sẵn trong khu hoặc pool thì không cần khai báo gì thêm.
## Bản sao được vẽ theo lô chứ không dồn một lúc: trên web mỗi frame dài vài chục giây sẽ làm trình duyệt báo trang
## bị treo, chia lô thì frame nào cũng ngắn và thanh tiến trình chạy được. Cỡ lô tự co giãn theo thời gian vẽ thật
## (data.frame_budget_ms): web dịch shader chậm thì lô nhỏ, desktop nhanh thì lô lớn dần tới data.batch_size.

signal finished
## Sau mỗi lô vẽ xong (done = số bản sao đã vẽ). Bắn một lần với done = 0 trước lô đầu
signal progress(done: int, total: int)

## Node trong group này có hàm get_shader_warmup_sources() -> Array gồm Node chưa nằm trong cây, PackedScene hoặc Material
const SOURCE_GROUP := &"shader_warmup_source"
## Lớp phủ đen nằm trên mọi UI trong lúc vẽ bản sao
const OVERLAY_LAYER := 128
## Kích thước ô vẽ material 2D (px)
const CANVAS_PROBE_SIZE := Vector2(16, 16)

@export var data: ShaderWarmupData

## Mỗi tổ hợp (kiểu vẽ + vật liệu) chỉ vẽ một bản: map lớn vẫn chỉ vài chục bản sao
var _seen: Dictionary[String, bool] = {}
var _temp_instances: Array[Node] = []
## Bản sao chờ tới lượt vẽ (chưa nằm trong cây): Node3D vào _rig, CanvasItem vào _canvas
var _pending: Array[Node] = []
var _rig: Node3D
var _canvas: CanvasLayer
var _overlay: CanvasLayer
var _bar: ColorRect
var _material_quad: QuadMesh
## Camera bị giới hạn cull_mask trong lúc warmup (data.hide_scene) và mask gốc để trả lại
var _camera: Camera3D
var _saved_cull_mask: int = 0


## Bị gỡ giữa chừng (đổi khu khi chưa vẽ xong): bản sao chưa tới lượt nằm ngoài cây nên phải tự giải phóng
func _exit_tree() -> void:
	_restore_camera()
	for copy in _pending:
		if is_instance_valid(copy) and not copy.is_inside_tree():
			copy.free()
	_pending.clear()


## Vẽ bản sao theo lô, mỗi lô data.frames frame, rồi dọn sạch. Gọi sau khi camera đã về đúng chỗ
func run(scene_root: Node, camera: Camera3D) -> void:
	if data == null or camera == null or (data.skip_when_headless and DisplayServer.get_name() == "headless"):
		finished.emit()
		return
	_build_layers(camera)
	_collect(scene_root)
	for node in get_tree().root.get_children():
		if node != scene_root:
			_collect(node)
	for source in get_tree().get_nodes_in_group(SOURCE_GROUP):
		if source.has_method(&"get_shader_warmup_sources"):
			for item: Variant in source.call(&"get_shader_warmup_sources"):
				_collect_item(item)
	for scene in data.extra_scenes:
		_collect_item(scene)
	var total: int = _pending.size()
	var max_batch: int = maxi(data.get_max_batch_size(), 1)
	var min_batch: int = clampi(data.min_batch_size, 1, max_batch)
	var batch_size: int = min_batch if data.frame_budget_ms > 0.0 else max_batch
	var frames: int = maxi(data.frames, 1)
	if data.hide_scene:
		_hide_scene(camera)
	_report(0, total)
	var done: int = 0
	while done < total:
		var batch: Array[Node] = _pending.slice(done, mini(done + batch_size, total))
		var started_usec: int = Time.get_ticks_usec()
		for copy in batch:
			_show(copy)
		for i in frames:
			await RenderingServer.frame_post_draw
		var elapsed_ms: float = (Time.get_ticks_usec() - started_usec) / 1000.0
		batch_size = next_batch_size(batch.size(), elapsed_ms, data.frame_budget_ms, min_batch, max_batch)
		# Shader đã biên dịch khi lô được vẽ: bỏ lô ngay để số node trong cảnh không tăng dần theo từng lô
		for copy in batch:
			copy.queue_free()
		done += batch.size()
		_report(done, total)
	_pending.clear()
	for instance in _temp_instances:
		instance.free()
	_temp_instances.clear()
	_restore_camera()
	_rig.queue_free()
	_canvas.queue_free()
	_overlay.queue_free()
	finished.emit()


## Cỡ lô kế tiếp: lô vừa vẽ quá budget thì thu nhỏ theo tỉ lệ, nhanh hơn nửa budget thì gấp đôi (không nhảy thẳng
## lên tối đa vì lô sau có thể toàn shader mới), còn lại giữ nguyên. budget_ms <= 0 = luôn dùng max_size
static func next_batch_size(current: int, elapsed_ms: float, budget_ms: float, min_size: int, max_size: int) -> int:
	if budget_ms <= 0.0:
		return max_size
	var size: int = current
	if elapsed_ms > budget_ms:
		size = floori(current * budget_ms / elapsed_ms)
	elif elapsed_ms < budget_ms * 0.5:
		size = current * 2
	return clampi(size, min_size, max_size)


## Camera chỉ thấy layer của bản sao: cả khu không bị vẽ dồn vào lô đầu. Đèn giữ light_cull_mask mặc định
## nên vẫn chiếu lên bản sao, biến thể shader có ánh sáng vẫn được biên dịch
func _hide_scene(camera: Camera3D) -> void:
	_camera = camera
	_saved_cull_mask = camera.cull_mask
	camera.cull_mask = _probe_layer_bit()


func _restore_camera() -> void:
	if _camera != null and is_instance_valid(_camera):
		_camera.cull_mask = _saved_cull_mask
	_camera = null


func _probe_layer_bit() -> int:
	return 1 << (clampi(data.probe_layer, 1, 20) - 1)


func _build_layers(camera: Camera3D) -> void:
	_overlay = CanvasLayer.new()
	_overlay.layer = OVERLAY_LAYER
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(black)
	if data.show_progress_bar:
		_bar = ColorRect.new()
		_bar.color = data.progress_bar_color
		_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Bám đáy màn hình; bề rộng chạy theo anchor_right (0 → 1) nên không phụ thuộc độ phân giải
		_bar.anchor_left = 0.0
		_bar.anchor_top = 1.0
		_bar.anchor_bottom = 1.0
		_bar.anchor_right = 0.0
		_bar.offset_left = 0.0
		_bar.offset_right = 0.0
		_bar.offset_top = -data.progress_bar_height
		_bar.offset_bottom = 0.0
		_overlay.add_child(_bar)
	add_child(_overlay)
	# Bản sao 2D vẽ dưới lớp phủ đen: vẫn được vẽ (nên được biên dịch) nhưng người chơi không thấy
	_canvas = CanvasLayer.new()
	_canvas.layer = OVERLAY_LAYER - 1
	add_child(_canvas)
	_rig = Node3D.new()
	add_child(_rig)
	_rig.global_transform = camera.global_transform.translated_local(Vector3(0.0, 0.0, -data.distance_from_camera))
	_rig.reset_physics_interpolation()


func _collect_item(item: Variant) -> void:
	if item is PackedScene:
		# Không đưa vào cây: script của scene không chạy _ready nên không có tác dụng phụ
		var instance := (item as PackedScene).instantiate()
		_temp_instances.append(instance)
		_collect(instance)
	elif item is Material:
		_add_material(item as Material)
	elif item is Node:
		_collect(item as Node)


func _collect(root: Node) -> void:
	if root == null or root == self or is_ancestor_of(root):
		return
	var nodes: Array[Node] = [root]
	nodes.append_array(root.find_children("*", "", true, false))
	for node in nodes:
		if node == self or is_ancestor_of(node):
			continue
		if node is GeometryInstance3D:
			_add_3d(node as GeometryInstance3D)
		elif node is CanvasItem:
			_add_2d(node as CanvasItem)


func _add_3d(node: GeometryInstance3D) -> void:
	var key := _key_3d(node)
	if key.is_empty() or _seen.has(key):
		return
	_seen[key] = true
	var copy := _copy_3d(node)
	copy.visible = true
	copy.cast_shadow = node.cast_shadow
	copy.transparency = node.transparency
	_pending.append(copy)


## Material tạo lúc chạy (chưa gắn vào node nào): vẽ lên một ô vuông
func _add_material(material: Material) -> void:
	var key := "Material|%s" % _id(material)
	if _seen.has(key):
		return
	_seen[key] = true
	if _material_quad == null:
		_material_quad = QuadMesh.new()
	var quad := MeshInstance3D.new()
	quad.mesh = _material_quad
	quad.material_override = material
	_pending.append(quad)


func _add_2d(node: CanvasItem) -> void:
	var particles := node is GPUParticles2D or node is CPUParticles2D
	# Không có material riêng thì dùng shader canvas mặc định, giao diện đã biên dịch từ lúc mở game
	if node.material == null and not particles:
		return
	var key := "%s|%s" % [node.get_class() if particles else "Canvas", _id(node.material)]
	if node is GPUParticles2D:
		key += "|%s" % _id((node as GPUParticles2D).process_material)
	if _seen.has(key):
		return
	_seen[key] = true
	var copy: CanvasItem
	if particles:
		copy = node.duplicate(0) as CanvasItem
		for child in copy.get_children():
			child.free()
		(copy as Node2D).position = CANVAS_PROBE_SIZE
	else:
		var rect := ColorRect.new()
		rect.size = CANVAS_PROBE_SIZE
		rect.material = node.material
		copy = rect
	copy.visible = true
	if copy is GPUParticles2D:
		(copy as GPUParticles2D).one_shot = false
	elif copy is CPUParticles2D:
		(copy as CPUParticles2D).one_shot = false
	_pending.append(copy)


## Đưa một bản sao vào cây để được vẽ ở frame tới. Particle phải restart sau khi vào cây mới phát hạt
func _show(copy: Node) -> void:
	if copy is CanvasItem:
		_canvas.add_child(copy)
	else:
		if _camera != null and copy is VisualInstance3D:
			(copy as VisualInstance3D).layers = _probe_layer_bit()
		_rig.add_child(copy)
	if copy is GPUParticles3D:
		(copy as GPUParticles3D).restart()
	elif copy is CPUParticles3D:
		(copy as CPUParticles3D).restart()
	elif copy is GPUParticles2D:
		(copy as GPUParticles2D).restart()
	elif copy is CPUParticles2D:
		(copy as CPUParticles2D).restart()


func _report(done: int, total: int) -> void:
	if _bar != null:
		_bar.anchor_right = 1.0 if total == 0 else float(done) / float(total)
	progress.emit(done, total)


## Khóa nhận dạng: cùng kiểu vẽ (thường / instancing) + cùng vật liệu + cùng chế độ bóng thì cùng một shader
func _key_3d(node: GeometryInstance3D) -> String:
	var parts := PackedStringArray([node.get_class(), str(node.cast_shadow), str(node.transparency > 0.0), _id(node.material_override), _id(node.material_overlay)])
	if node is MeshInstance3D:
		var mesh := (node as MeshInstance3D).mesh
		if mesh == null:
			return ""
		for i in mesh.get_surface_count():
			parts.append(_id((node as MeshInstance3D).get_active_material(i)))
	elif node is MultiMeshInstance3D:
		var multimesh := (node as MultiMeshInstance3D).multimesh
		if multimesh == null or multimesh.mesh == null:
			return ""
		parts.append_array([_id(multimesh.mesh), str(multimesh.transform_format), str(multimesh.use_colors), str(multimesh.use_custom_data)])
	elif node is GPUParticles3D:
		var gpu := node as GPUParticles3D
		parts.append(_id(gpu.process_material))
		for i in gpu.draw_passes:
			parts.append(_id(gpu.get_draw_pass_mesh(i)))
	elif node is CPUParticles3D:
		parts.append(_id((node as CPUParticles3D).mesh))
	return "|".join(parts)


func _copy_3d(node: GeometryInstance3D) -> GeometryInstance3D:
	if node is MeshInstance3D:
		# Tạo mới thay vì duplicate: không kéo theo skin / skeleton, vẽ tư thế gốc là đủ để biên dịch
		var source := node as MeshInstance3D
		var mesh_copy := MeshInstance3D.new()
		mesh_copy.mesh = source.mesh
		for i in source.mesh.get_surface_count():
			mesh_copy.set_surface_override_material(i, source.get_active_material(i))
		mesh_copy.material_overlay = source.material_overlay
		return mesh_copy
	if node is MultiMeshInstance3D:
		# Một instance là đủ; multimesh gốc có thể đang 0 instance (hiệu ứng chưa phát)
		var multimesh := (node as MultiMeshInstance3D).multimesh.duplicate() as MultiMesh
		multimesh.instance_count = 1
		multimesh.visible_instance_count = -1
		if multimesh.transform_format == MultiMesh.TRANSFORM_2D:
			multimesh.set_instance_transform_2d(0, Transform2D.IDENTITY)
		else:
			multimesh.set_instance_transform(0, Transform3D.IDENTITY)
		if multimesh.use_colors:
			multimesh.set_instance_color(0, Color.WHITE)
		if multimesh.use_custom_data:
			multimesh.set_instance_custom_data(0, Color(0.0, 0.0, 0.0, 0.0))
		var multi_copy := MultiMeshInstance3D.new()
		multi_copy.multimesh = multimesh
		multi_copy.material_override = node.material_override
		multi_copy.material_overlay = node.material_overlay
		return multi_copy
	# Particle, sprite, label...: bản sao không kèm script / signal / group, bỏ node con
	var copy := node.duplicate(0) as GeometryInstance3D
	for child in copy.get_children():
		child.free()
	copy.transform = Transform3D.IDENTITY
	if copy is GPUParticles3D:
		var gpu := copy as GPUParticles3D
		gpu.one_shot = false
		gpu.sub_emitter = NodePath()
	elif copy is CPUParticles3D:
		(copy as CPUParticles3D).one_shot = false
	return copy


func _id(resource: Resource) -> String:
	return str(resource.get_instance_id()) if resource else "-"
