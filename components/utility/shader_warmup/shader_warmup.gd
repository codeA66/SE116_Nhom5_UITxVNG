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
## ShaderWarmupRequirement có điều kiện sai (kỹ năng chưa nhặt, khu không có quái...) thì bỏ qua cả cây con: web dịch
## mỗi shader vài giây nên chỉ dịch thứ người chơi có thể thấy. Điều kiện thành đúng giữa chừng thì node này (còn sống
## khi has_deferred()) dịch bổ sung bằng bản sao thu nhỏ, không che màn.

signal finished
## Sau mỗi lô vẽ xong (done = số bản sao đã vẽ). Bắn một lần với done = 0 trước lô đầu
signal progress(done: int, total: int)

## Node trong group này có hàm get_shader_warmup_sources() -> Array gồm Node chưa nằm trong cây, PackedScene hoặc Material
const SOURCE_GROUP := &"shader_warmup_source"
## Hiệu ứng diễn ở chỗ khác với chỗ nó nằm lúc nạp khu (mưa tiền của boss...) vào group này: dịch đủ mọi trường hợp có /
## không có đèn điểm của khu, vì đứng cạnh đèn hay không là hai biến thể shader khác nhau
const ROAMING_GROUP := &"shader_warmup_roaming"
## Lớp phủ đen nằm trên mọi UI trong lúc vẽ bản sao
const OVERLAY_LAYER := 128
## Kích thước ô vẽ material 2D (px)
const CANVAS_PROBE_SIZE := Vector2(16, 16)
## Thuộc tính bool / int của vật liệu không đổi mã shader (không tính khi so hai vật liệu có cùng shader không)
const NON_SHADER_PROPERTIES: Array[String] = ["render_priority", "resource_local_to_scene"]
## Template web vá engine (D:/GodotData/web_template_foxy) tự đặt cờ này khi trình duyệt có KHR_parallel_shader_compile
const ASYNC_SUPPORTED_SETTING := "rendering/gl_compatibility/foxy_async_shader_compile_supported"
## Bật thì engine chỉ ra lệnh dịch shader vật liệu 3D rồi bỏ qua lệnh vẽ, trình duyệt dịch song song. Chỉ bật trong lúc
## màn còn phủ đen: tắt rồi thì shader nào chưa xong được chờ dịch nốt lúc vẽ, không bao giờ có vật hiện trễ lúc đang chơi
const ASYNC_ACTIVE_SETTING := "rendering/gl_compatibility/foxy_async_shader_compile"
## Như trên cho shader xử lý hạt (ParticleProcessMaterial / shader particles), bật theo data.async_particles
const ASYNC_PARTICLE_SETTING := "rendering/gl_compatibility/foxy_async_particle_compile"
## Ô vẽ của camera phụ lúc dịch bổ sung: chỉ cần có pixel để GPU dịch shader, nhỏ để vẽ thêm gần như không tốn
const LATE_VIEW_SIZE := Vector2i(64, 64)

@export var data: ShaderWarmupData
## Bản web: mỗi khung gom hình tối đa chừng này rồi nhường cho màn tải vẽ
@export_range(5.0, 500.0, 5.0, "suffix:ms") var collect_budget_ms: float = 60.0

## Mỗi tổ hợp (kiểu vẽ + vật liệu) chỉ vẽ một bản: map lớn vẫn chỉ vài chục bản sao
var _seen: Dictionary[String, bool] = {}
## Tổ hợp đã vẽ xong trong phiên chơi, theo đường dẫn khu: hồi sinh / quay lại khu không phải vẽ lại vì chương trình
## shader còn trong bộ nhớ. Khoá chứa instance id của vật liệu (Godot không dùng lại id trong một phiên) nên vật liệu
## bị giải phóng rồi nạp lại sẽ có khoá mới và được vẽ lại. Tách theo khu vì mỗi khu có bộ đèn khác nhau
static var _session_done: Dictionary[String, Dictionary] = {}
## Phần của khu đang warmup trong _session_done, và khoá mới của lần này (chỉ ghi vào khi vẽ xong hết)
var _zone_done: Dictionary = {}
var _new_done: Array[String] = []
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
## Đèn có hướng được thêm probe layer trong lúc warmup: instance id -> layers gốc để trả lại. Godot bỏ hẳn đèn có hướng
## có layers không nằm trong cull_mask của camera; không thêm thì bản sao dịch biến thể "không có mặt trời" (vô dụng)
## còn biến thể thật (có bóng mặt trời) bị dịch lúc đang chơi
var _lifted_lights: Dictionary[int, int] = {}
## Đèn omni / spot đang bật trong khu; chỉ có trong lúc run() gom bản sao
var _positional_lights: Array[Light3D] = []
## Gốc khu đang warmup: chỉ vật trong khu mới xét đèn điểm (hiệu ứng trong pool chưa đứng ở chỗ thật)
var _zone_root: Node
## Bit layer đèn tạm của bản sao chờ vẽ (không có = không đèn điểm nào chiếu tới vật gốc)
var _light_bits: Dictionary[Node, int] = {}
## Đã cảnh báo layer đèn tạm trùng probe_layer (chỉ báo một lần, hàm kiểm tra chạy cho từng vật)
var _warned_layer_clash: bool = false
## Instance id của node bị bỏ qua (cả cây con) vì ShaderWarmupRequirement chưa đúng
var _blocked: Dictionary[int, bool] = {}
## Requirement trong cây chưa đúng lúc nạp khu: theo dõi tiến trình để dịch bổ sung khi thành đúng
var _deferred: Array[ShaderWarmupRequirement] = []
var _late_running: bool = false
## Tiến trình đổi trong lúc đang dịch bổ sung: xét lại sau khi xong lô hiện tại
var _late_recheck: bool = false
## Mã shader mà mỗi bản sao chờ vẽ dùng (để chia lô theo số shader mới)
var _shader_keys: Dictionary[Node, PackedStringArray] = {}
## Mã shader đã được đưa vào lô (coi như đã dịch)
var _compiled_shaders: Dictionary[String, bool] = {}
## Cache mã shader theo instance id vật liệu: đọc danh sách thuộc tính chỉ một lần mỗi vật liệu
var _material_keys: Dictionary[int, String] = {}
## Số shader mới của lô vừa chia (0 = lô chỉ có shader đã dịch)
var _last_batch_fresh: int = 0
## Đang gom chia theo khung, và lúc phải nhường khung kế tiếp
var _in_steps: bool = false
var _step_end_usec: int = 0
## Đang bật dịch song song (phải tắt lại kể cả khi bị gỡ giữa chừng)
var _async_on: bool = false
## Camera phụ ngoài màn hình vẽ bản sao lúc dịch bổ sung, và camera chơi đang bị bỏ probe layer (mask gốc để trả lại)
var _late_view: SubViewport
var _late_camera: Camera3D
var _late_main_camera: Camera3D
var _late_saved_mask: int = 0
## Mã shader xử lý hạt (process material của GPUParticles3D)
var _particle_keys: Dictionary[String, bool] = {}
## Dịch song song shader vật liệu nhưng shader hạt vẫn dịch kiểu cũ: giới hạn shader mới mỗi lô chỉ tính shader hạt
var _limit_particles_only: bool = false


## Bị gỡ giữa chừng (đổi khu khi chưa vẽ xong): bản sao chưa tới lượt nằm ngoài cây nên phải tự giải phóng
func _exit_tree() -> void:
	_set_async_compile(false)
	_restore_camera()
	_restore_late_main_camera()
	for copy in _pending:
		if is_instance_valid(copy) and not copy.is_inside_tree():
			copy.free()
	_pending.clear()
	_light_bits.clear()
	_shader_keys.clear()
	_material_keys.clear()
	# Bản tạm của scene (chưa vào cây) không tự được giải phóng theo node này
	for instance in _temp_instances:
		if is_instance_valid(instance) and not instance.is_inside_tree():
			instance.free()
	_temp_instances.clear()


## Vẽ bản sao theo lô, mỗi lô data.frames frame, rồi dọn sạch. Gọi sau khi camera đã về đúng chỗ
func run(scene_root: Node, camera: Camera3D) -> void:
	if data == null or camera == null or (data.skip_when_headless and DisplayServer.get_name() == "headless"):
		finished.emit()
		return
	_build_layers(camera)
	# Scene tạo lúc chạy (không có file) thì không nhận ra được lần sau: luôn vẽ đủ
	var zone_key: String = scene_root.scene_file_path
	_zone_done = _session_done.get_or_add(zone_key, {}) if not zone_key.is_empty() else {}
	if data.hide_scene:
		_zone_root = scene_root
		_positional_lights = _find_positional_lights(scene_root)
		# Gom chia nhiều khung thì khu phải ẩn từ trước khi gom, không thì khung ở giữa vẽ cả khu chưa dịch shader
		_hide_scene(camera)
	await _collect_everything(scene_root)
	_positional_lights.clear()
	_zone_root = null
	var total: int = _pending.size()
	var max_batch: int = maxi(data.get_max_batch_size(), 1)
	var min_batch: int = clampi(data.min_batch_size, 1, max_batch)
	var batch_size: int = min_batch if data.frame_budget_ms > 0.0 else max_batch
	var frames: int = maxi(data.frames, 1)
	var max_new: int = data.get_max_new_shaders()
	# Dịch song song: ra lệnh dịch không làm đứng trang nên không cần giới hạn shader mới mỗi lô. Thanh tiến trình chia
	# đôi: nửa đầu ra lệnh dịch (vẽ bản sao), nửa sau chờ trình duyệt dịch xong
	var async_compile: bool = data.async_compile and ProjectSettings.get_setting(ASYNC_SUPPORTED_SETTING, false)
	var progress_total: int = total * 2 if async_compile else total
	if async_compile:
		_set_async_compile(true)
		# Shader nào dịch song song thì không làm đứng trang nên không cần giới hạn. Shader hạt dịch kiểu cũ (data.
		# async_particles tắt) thì mỗi lô vẫn chỉ một shader hạt mới, để mỗi lần đứng chỉ còn một shader
		_limit_particles_only = not data.async_particles
		if not _limit_particles_only:
			max_new = 0
	if data.hide_scene:
		_add_light_probes()
	_report(0, progress_total)
	var done: int = 0
	while done < total:
		var batch: Array[Node] = _pending.slice(done, _batch_end(done, mini(done + batch_size, total), max_new))
		var started_usec: int = Time.get_ticks_usec()
		for copy in batch:
			_show(copy)
		for i in frames:
			await RenderingServer.frame_post_draw
		var elapsed_ms: float = (Time.get_ticks_usec() - started_usec) / 1000.0
		# Lô có shader mới thì thời gian chủ yếu là dịch shader, đã bị giới hạn bằng max_new: không thu nhỏ số bản sao
		# theo lô đó, kẻo các lô sau (shader đã dịch, vẽ nhanh) phải bò lên lại từ lô nhỏ
		if max_new <= 0 or _last_batch_fresh == 0:
			batch_size = next_batch_size(batch.size(), elapsed_ms, data.frame_budget_ms, min_batch, max_batch)
		# Shader đã biên dịch khi lô được vẽ: bỏ lô ngay để số node trong cảnh không tăng dần theo từng lô
		for copy in batch:
			copy.queue_free()
		done += batch.size()
		_report(done, progress_total)
	_limit_particles_only = false
	if async_compile:
		await _wait_async_compiles(total)
	_commit_done()
	_pending.clear()
	_light_bits.clear()
	_shader_keys.clear()
	for instance in _temp_instances:
		instance.free()
	_temp_instances.clear()
	_restore_camera()
	_rig.queue_free()
	_canvas.queue_free()
	_overlay.queue_free()
	_rig = null
	_canvas = null
	if not _deferred.is_empty():
		GameState.progress_changed.connect(_on_progress_changed)
		GameState.progress_replaced.connect(_on_progress_changed)
	finished.emit()


## Gom mọi hình cần vẽ thử. Bản web gom lâu (đo 30/12/2026 ở Gió tầng 1: 1 s, máy yếu 7 s) nên chia ra nhiều khung cho màn
## tải còn chạy; danh sách và thứ tự giống hệt gom một lượt
func _collect_everything(scene_root: Node) -> void:
	var tree: SceneTree = get_tree()
	_in_steps = data.hide_scene and OS.has_feature("web")
	_step_end_usec = Time.get_ticks_usec() + roundi(collect_budget_ms * 1000.0)
	# Xét điều kiện trước khi quét: node đích có thể nằm trước requirement của nó trong cây
	for requirement: Node in tree.get_nodes_in_group(ShaderWarmupRequirement.GROUP):
		_apply_requirement(requirement as ShaderWarmupRequirement, true)
	# Chụp danh sách ngay từ đầu: khu chạy giữa các khung nên node có thể vào hoặc rời cây
	var roots: Array[Node] = [scene_root]
	for node: Node in tree.root.get_children():
		if node != scene_root:
			roots.append(node)
	var nodes: Array[Node] = []
	for root: Node in roots:
		nodes.append_array(_drawables_of(root))
	var sources: Array[Node] = tree.get_nodes_in_group(SOURCE_GROUP)
	for i: int in nodes.size():
		if is_instance_valid(nodes[i]):
			_add_drawable(nodes[i])
		if _step_is_over():
			await _next_step()
	for i: int in sources.size():
		if not is_instance_valid(sources[i]) or not sources[i].has_method(&"get_shader_warmup_sources"):
			continue
		var items: Array = sources[i].call(&"get_shader_warmup_sources")
		for index: int in items.size():
			if typeof(items[index]) == TYPE_OBJECT and is_instance_valid(items[index]):
				_collect_item(items[index])
			if _step_is_over():
				await _next_step()
	for scene: PackedScene in data.extra_scenes:
		_collect_item(scene)
		if _step_is_over():
			await _next_step()


func _step_is_over() -> bool:
	return _in_steps and Time.get_ticks_usec() > _step_end_usec


## Nhường một khung cho màn tải vẽ rồi gom tiếp
func _next_step() -> void:
	await get_tree().process_frame
	for i: int in range(_positional_lights.size() - 1, -1, -1):
		if not is_instance_valid(_positional_lights[i]):
			_positional_lights.remove_at(i)
	_step_end_usec = Time.get_ticks_usec() + roundi(collect_budget_ms * 1000.0)


## Còn nhóm chờ điều kiện: người gọi giữ node này sống tới khi rời khu thay vì giải phóng ngay
func has_deferred() -> bool:
	return not _deferred.is_empty()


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


## Cuối lô bắt đầu từ start: tối đa tới limit, dừng trước bản sao làm số shader mới vượt max_new (0 = không giới hạn).
## Lô luôn có ít nhất một bản sao. Bản sao dùng shader đã dịch không tốn gì nên được gom tiếp tới limit
func _batch_end(start: int, limit: int, max_new: int) -> int:
	var end: int = start
	var fresh_total: int = 0
	while end < limit:
		var fresh := PackedStringArray()
		var keys: PackedStringArray = _shader_keys.get(_pending[end], PackedStringArray())
		for key in keys:
			if not _compiled_shaders.has(key) and not fresh.has(key):
				fresh.append(key)
		var counted: int = fresh.size()
		if _limit_particles_only:
			counted = 0
			for key in fresh:
				if _particle_keys.has(key):
					counted += 1
		if max_new > 0 and end > start and fresh_total + counted > max_new:
			break
		for key in fresh:
			_compiled_shaders[key] = true
		fresh_total += counted
		end += 1
	_last_batch_fresh = fresh_total
	return end


## Mã shader mọi vật liệu của vật (cả process material của hạt)
func _shader_keys_3d(node: GeometryInstance3D) -> PackedStringArray:
	var keys := PackedStringArray()
	_append_shader_keys(keys, node.material_override)
	_append_shader_keys(keys, node.material_overlay)
	var meshes: Array[Mesh] = []
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		for i in mesh_instance.mesh.get_surface_count():
			_append_shader_keys(keys, mesh_instance.get_active_material(i))
	elif node is MultiMeshInstance3D:
		meshes.append((node as MultiMeshInstance3D).multimesh.mesh)
	elif node is GPUParticles3D:
		var gpu := node as GPUParticles3D
		_append_shader_keys(keys, gpu.process_material)
		for i in gpu.draw_passes:
			meshes.append(gpu.get_draw_pass_mesh(i))
	elif node is CPUParticles3D:
		meshes.append((node as CPUParticles3D).mesh)
	for mesh in meshes:
		if mesh:
			for i in mesh.get_surface_count():
				_append_shader_keys(keys, mesh.surface_get_material(i))
	return keys


## Thêm mã shader của vật liệu và chuỗi next_pass. null = vật liệu mặc định của Godot
func _append_shader_keys(keys: PackedStringArray, material: Material) -> void:
	if material == null:
		keys.append("default")
		return
	var current := material
	while current:
		keys.append(_shader_key(current))
		current = current.next_pass


## Cùng mã = cùng shader, chỉ tốn dịch ở lần vẽ đầu. ShaderMaterial theo file shader; vật liệu tự sinh shader
## (StandardMaterial3D, ParticleProcessMaterial...) theo thuộc tính bool / int (cờ, enum), giống cách Godot chọn shader
func _shader_key(material: Material) -> String:
	var id: int = material.get_instance_id()
	if _material_keys.has(id):
		return _material_keys[id]
	var key: String
	if material is ShaderMaterial:
		var shader: Shader = (material as ShaderMaterial).shader
		key = "Shader|%s" % _id(shader)
		if shader != null and shader.get_mode() == Shader.MODE_PARTICLES:
			_particle_keys[key] = true
	else:
		var parts := PackedStringArray([material.get_class()])
		for property: Dictionary in material.get_property_list():
			var type: int = property["type"]
			var property_name: String = property["name"]
			if property["usage"] & PROPERTY_USAGE_STORAGE and (type == TYPE_BOOL or type == TYPE_INT) 					and not NON_SHADER_PROPERTIES.has(property_name):
				parts.append("%s=%s" % [property_name, material.get(property_name)])
		key = ";".join(parts)
		if material is ParticleProcessMaterial:
			_particle_keys[key] = true
	_material_keys[id] = key
	return key


## Camera chỉ thấy layer của bản sao: cả khu không bị vẽ dồn vào lô đầu. Đèn có hướng được thêm probe layer để vẫn
## được camera tính (kèm bóng), bản sao dịch đúng biến thể sẽ dùng lúc chơi. Đèn omni / spot của khu không thêm: bản
## sao nào cần biến thể đèn điểm đã có đèn tạm riêng (_add_light_probes)
func _hide_scene(camera: Camera3D) -> void:
	_camera = camera
	_saved_cull_mask = camera.cull_mask
	var probe_bit: int = _probe_layer_bit()
	camera.cull_mask = probe_bit
	# Quét một lần lúc vào khu; đèn có hướng có thể nằm ngoài cây khu (autoload)
	for node: Node in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		var light := node as DirectionalLight3D
		if light.is_visible_in_tree() and light.layers & probe_bit == 0:
			_lifted_lights[light.get_instance_id()] = light.layers
			light.layers |= probe_bit


func _restore_camera() -> void:
	if _camera != null and is_instance_valid(_camera):
		_camera.cull_mask = _saved_cull_mask
	_camera = null
	# Lưu theo instance id: đèn bị giải phóng giữa chừng (đổi khu) thì bỏ qua, không đụng object đã xoá
	for id: int in _lifted_lights:
		var light := instance_from_id(id) as DirectionalLight3D
		if light != null:
			light.layers = _lifted_lights[id]
	_lifted_lights.clear()


## Đèn tạm ở chỗ vẽ bản sao, mỗi loại (omni / spot, có / không bóng) chỉ chiếu đúng layer của loại đó.
## Chỉ tạo loại có bản sao cần: đèn có bóng làm mỗi frame warmup vẽ thêm pass bóng
func _add_light_probes() -> void:
	var used: int = 0
	for bits: int in _light_bits.values():
		used |= bits
	for is_spot: bool in [false, true]:
		for has_shadow: bool in [false, true]:
			var bit: int = _light_kind_bit(is_spot, has_shadow)
			if used & bit == 0:
				continue
			var light: Light3D
			if is_spot:
				var spot := SpotLight3D.new()
				spot.spot_range = data.light_probe_range
				spot.spot_angle = data.spot_probe_angle
				# Lùi về phía camera: AABB của nón kết thúc ở đỉnh nón, bản sao phẳng nằm đúng gốc rig sẽ không chạm
				spot.position = Vector3(0.0, 0.0, minf(1.0, data.distance_from_camera * 0.5))
				light = spot
			else:
				var omni := OmniLight3D.new()
				omni.omni_range = data.light_probe_range
				light = omni
			light.shadow_enabled = has_shadow
			light.layers = _probe_layer_bit()
			light.light_cull_mask = bit
			_rig.add_child(light)


func _probe_layer_bit() -> int:
	return _layer_bit(data.probe_layer)


## Trùng probe_layer thì đèn tạm sẽ chiếu mọi bản sao (dịch thừa biến thể): bỏ loại đó, trả 0
func _light_kind_bit(is_spot: bool, has_shadow: bool) -> int:
	var layer: int
	if is_spot:
		layer = data.spot_shadow_probe_layer if has_shadow else data.spot_probe_layer
	else:
		layer = data.omni_shadow_probe_layer if has_shadow else data.omni_probe_layer
	if clampi(layer, 1, 20) == clampi(data.probe_layer, 1, 20):
		if not _warned_layer_clash:
			_warned_layer_clash = true
			push_warning("ShaderWarmup: layer đèn tạm %d trùng probe_layer, bỏ biến thể loại đèn này" % layer)
		return 0
	return _layer_bit(layer)


static func _layer_bit(layer: int) -> int:
	return 1 << (clampi(layer, 1, 20) - 1)


## Đèn omni / spot đang bật trong khu. Đèn đang tắt (hiệu ứng, đèn cầm tay) không tính: chưa biết sẽ chiếu vật nào
static func _find_positional_lights(root: Node) -> Array[Light3D]:
	var lights: Array[Light3D] = []
	for node: Node in root.find_children("*", "Light3D", true, false):
		if (node is OmniLight3D or node is SpotLight3D) and (node as Light3D).is_visible_in_tree():
			lights.append(node as Light3D)
	return lights


## Mọi tổ hợp loại đèn điểm có trong khu, kể cả không đèn: khu chỉ có đèn omni thì hai, có cả spot thì bốn. Không tách
## đèn có bóng: phần đó engine vẽ ở lượt riêng mà hiệu ứng không ăn sáng thì bỏ qua
func _roaming_light_bits() -> Array[int]:
	var result: Array[int] = [0]
	for is_spot: bool in [false, true]:
		if not _positional_lights.any(func(light: Light3D) -> bool: return (light is SpotLight3D) == is_spot):
			continue
		var bit: int = _light_kind_bit(is_spot, false)
		for bits: int in result.duplicate():
			if bit != 0:
				result.append(bits | bit)
	return result


## Loại đèn điểm chiếu tới vật (bit layer gộp). Ghép giống engine: AABB của đèn giao AABB của vật và
## light_cull_mask khớp layers. Vật ngoài khu (pool hiệu ứng, scene tạm) chưa có chỗ đứng thật nên trả 0
func _light_bits_for(node: GeometryInstance3D) -> int:
	if _positional_lights.is_empty() or _zone_root == null or not _zone_root.is_ancestor_of(node):
		return 0
	var box: AABB = node.global_transform * node.get_aabb()
	var bits: int = 0
	for light in _positional_lights:
		if light.light_cull_mask & node.layers == 0:
			continue
		if _light_aabb(light).intersects(box):
			bits |= _light_kind_bit(light is SpotLight3D, light.shadow_enabled)
	return bits


## Cùng công thức LightStorage::light_get_aabb (drivers/gles3, Godot 4.7.2) để kết quả ghép đèn khớp engine
static func _light_aabb(light: Light3D) -> AABB:
	var local: AABB
	if light is SpotLight3D:
		var spot := light as SpotLight3D
		var length: float = spot.spot_range
		var angle: float = deg_to_rad(spot.spot_angle)
		if angle > PI * 0.5:
			local = AABB(-Vector3.ONE * length, Vector3.ONE * length * 2.0)
		else:
			var size: float = sin(angle) * length
			local = AABB(Vector3(-size, -size, -length), Vector3(size * 2.0, size * 2.0, length))
	else:
		var radius: float = (light as OmniLight3D).omni_range
		local = AABB(-Vector3.ONE * radius, Vector3.ONE * radius * 2.0)
	return light.global_transform * local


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


## true = tổ hợp này chưa vẽ (trong lần này và trong phiên ở khu này), nhận để vẽ
func _claim(key: String) -> bool:
	if _seen.has(key) or _zone_done.has(key):
		return false
	_seen[key] = true
	_new_done.append(key)
	return true


## Ghi nhớ những tổ hợp vừa vẽ xong cho lần vào khu sau
func _commit_done() -> void:
	for key: String in _new_done:
		_zone_done[key] = true
	_new_done.clear()


func _collect_item(item: Variant) -> void:
	if item is PackedScene:
		var scene_key := "Scene|%s" % _id(item as PackedScene)
		if _zone_done.has(scene_key):
			return
		var blocked_before: int = _blocked.size()
		# Không đưa vào cây: script của scene không chạy _ready nên không có tác dụng phụ
		var instance := (item as PackedScene).instantiate()
		_temp_instances.append(instance)
		_apply_detached_requirements(instance)
		_collect(instance)
		# Còn phần bị chặn vì chưa đủ điều kiện (kỹ năng chưa nhặt) thì lần sau phải xét lại
		if _blocked.size() == blocked_before:
			_new_done.append(scene_key)
	elif item is Material:
		_add_material(item as Material)
	elif item is Node:
		if not (item as Node).is_inside_tree():
			_apply_detached_requirements(item as Node)
		_collect(item as Node)


## Requirement trong node chưa vào cây (bản tạm, quái chờ trận) không có trong group nên phải tìm trong cây con.
## Không hoãn: node đó có thể bị giải phóng hoặc vào cây sau, lần nạp khu sau sẽ xét lại
func _apply_detached_requirements(root: Node) -> void:
	for node: Node in root.find_children("*", "", true, false):
		if node is ShaderWarmupRequirement:
			_apply_requirement(node as ShaderWarmupRequirement, false)


func _collect(root: Node) -> void:
	for node: Node in _drawables_of(root):
		_add_drawable(node)


## Mọi thứ vẽ được trong cây con, trừ những gì node này tự tạo
func _drawables_of(root: Node) -> Array[Node]:
	var result: Array[Node] = []
	if root == null or root == self or is_ancestor_of(root):
		return result
	var nodes: Array[Node] = [root]
	nodes.append_array(root.find_children("*", "", true, false))
	for node: Node in nodes:
		if (node is GeometryInstance3D or node is CanvasItem) and not is_ancestor_of(node):
			result.append(node)
	return result


func _add_drawable(node: Node) -> void:
	if _is_blocked(node):
		return
	if node is GeometryInstance3D:
		_add_3d(node as GeometryInstance3D)
	else:
		_add_2d(node as CanvasItem)


## Điều kiện đúng: thêm scene của requirement. Sai: chặn cây con của targets, hoãn lại nếu requirement còn sống trong cây
func _apply_requirement(requirement: ShaderWarmupRequirement, can_defer: bool) -> void:
	if requirement == null or _deferred.has(requirement):
		return
	if requirement.is_met(data):
		for scene in requirement.scenes:
			if scene:
				_collect_item(scene)
		return
	for target in requirement.get_targets():
		_blocked[target.get_instance_id()] = true
	if can_defer and requirement.is_inside_tree():
		_deferred.append(requirement)


## Chỉ gọi với node hình ảnh (số ít so với cả cây). Leo lên cha tới gốc: cây khu sâu khoảng chục tầng
func _is_blocked(node: Node) -> bool:
	if _blocked.is_empty():
		return false
	var current: Node = node
	while current:
		if _blocked.has(current.get_instance_id()):
			return true
		current = current.get_parent()
	return false


func _on_progress_changed() -> void:
	if _late_running:
		_late_recheck = true
		return
	var ready_now: Array[ShaderWarmupRequirement] = []
	var still_waiting: Array[ShaderWarmupRequirement] = []
	for requirement in _deferred:
		if not is_instance_valid(requirement):
			continue
		if requirement.is_met(data):
			ready_now.append(requirement)
		else:
			still_waiting.append(requirement)
	_deferred = still_waiting
	if _deferred.is_empty() and GameState.progress_changed.is_connected(_on_progress_changed):
		GameState.progress_changed.disconnect(_on_progress_changed)
		GameState.progress_replaced.disconnect(_on_progress_changed)
	if ready_now.is_empty():
		return
	for requirement in ready_now:
		for target in requirement.get_targets():
			_blocked.erase(target.get_instance_id())
	for requirement in ready_now:
		for target in requirement.get_targets():
			_collect(target)
		for scene in requirement.scenes:
			if scene:
				_collect_item(scene)
	_run_late()


## Dịch bổ sung giữa lúc chơi: bản sao thu nhỏ ngay trước camera, không lớp phủ đen, không giấu khu
func _run_late() -> void:
	var camera := get_viewport().get_camera_3d()
	if _pending.is_empty() or camera == null:
		_new_done.clear()
		_clear_late()
		return
	_late_running = true
	_rig = Node3D.new()
	add_child(_rig)
	_canvas = CanvasLayer.new()
	_canvas.layer = OVERLAY_LAYER - 1
	add_child(_canvas)
	_begin_late_view()
	var probe_bit: int = _probe_layer_bit()
	var total: int = _pending.size()
	var batch_size: int = maxi(data.late_batch_size, 1)
	var done: int = 0
	while done < total:
		if not is_instance_valid(camera) or not camera.is_inside_tree():
			camera = get_viewport().get_camera_3d()
		if camera:
			_rig.global_transform = camera.global_transform.translated_local(Vector3(0.0, 0.0, -data.distance_from_camera))
			_rig.scale = Vector3.ONE * data.late_copy_scale
			_sync_late_view(camera)
		var batch: Array[Node] = _pending.slice(done, mini(done + batch_size, total))
		for copy in batch:
			_prepare_late_copy(copy)
			# Bản sao 3D chỉ nằm ở probe layer: camera chơi bỏ layer này, chỉ camera phụ ngoài màn hình vẽ
			if copy is VisualInstance3D:
				(copy as VisualInstance3D).layers = probe_bit | int(_light_bits.get(copy, 0))
			_show(copy)
		for i in maxi(data.frames, 1):
			await RenderingServer.frame_post_draw
		for copy in batch:
			copy.queue_free()
		done += batch.size()
	_commit_done()
	_clear_late()
	_late_running = false
	if _late_recheck:
		_late_recheck = false
		_on_progress_changed()


## Bản 3D nhỏ theo rig (hạt phát theo transform có scale của emitter). Giữ nguyên local_coords để không đổi biến thể
## shader. Ô 2D gần như trong suốt và chỉ 1 px nên người chơi không thấy
func _prepare_late_copy(copy: Node) -> void:
	if copy is Control:
		(copy as Control).size = Vector2.ONE
	if copy is Node2D:
		(copy as Node2D).scale = Vector2.ONE * data.late_copy_scale
	if copy is CanvasItem:
		(copy as CanvasItem).modulate.a = 0.01


func _clear_late() -> void:
	_pending.clear()
	_light_bits.clear()
	_shader_keys.clear()
	for instance in _temp_instances:
		if is_instance_valid(instance):
			instance.free()
	_temp_instances.clear()
	if _rig:
		_rig.queue_free()
		_rig = null
	if _canvas:
		_canvas.queue_free()
		_canvas = null
	_end_late_view()


## Hạt dùng toạ độ thế giới không thu nhỏ theo rig, frame đầu sau restart() vẽ to cỡ thật trước camera (đo 13/12/2026:
## nhặt Thổi Gió chớp quả cầu lửa giữa màn 3 lần). Nên bản sao trễ được vẽ bằng camera phụ trong SubViewport nhỏ dùng
## chung World3D (cùng đèn, môi trường nên cùng biến thể shader), còn camera chơi tạm bỏ probe layer
func _begin_late_view() -> void:
	_late_view = SubViewport.new()
	_late_view.size = LATE_VIEW_SIZE
	_late_view.world_3d = get_viewport().find_world_3d()
	_late_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_late_camera = Camera3D.new()
	_late_view.add_child(_late_camera)
	add_child(_late_view)
	_late_camera.current = true


## Camera phụ trùng camera chơi (thấy cả khu + probe layer: đèn có hướng chỉ được tính khi layer của nó nằm trong
## cull_mask); camera chơi bỏ probe layer. Camera chơi có thể đổi giữa chừng (cắt cảnh) nên trả mask cho camera cũ
func _sync_late_view(camera: Camera3D) -> void:
	var probe_bit: int = _probe_layer_bit()
	if camera != _late_main_camera:
		_restore_late_main_camera()
		_late_main_camera = camera
		_late_saved_mask = camera.cull_mask
		camera.cull_mask &= ~probe_bit
	_late_camera.global_transform = camera.global_transform
	_late_camera.projection = camera.projection
	_late_camera.fov = camera.fov
	_late_camera.size = camera.size
	_late_camera.near = camera.near
	_late_camera.far = camera.far
	_late_camera.cull_mask = _late_saved_mask | probe_bit


func _restore_late_main_camera() -> void:
	if _late_main_camera != null and is_instance_valid(_late_main_camera):
		_late_main_camera.cull_mask = _late_saved_mask
	_late_main_camera = null


func _end_late_view() -> void:
	_restore_late_main_camera()
	if _late_view:
		_late_view.queue_free()
		_late_view = null
		_late_camera = null


func _add_3d(node: GeometryInstance3D) -> void:
	var key := _key_3d(node)
	if key.is_empty():
		return
	# Cùng vật liệu nhưng khác loại đèn điểm chiếu tới là biến thể shader khác: mỗi loại một bản sao
	if node.is_in_group(ROAMING_GROUP):
		for bits: int in _roaming_light_bits():
			_add_copy_3d(node, key, bits)
		return
	_add_copy_3d(node, key, _light_bits_for(node))


func _add_copy_3d(node: GeometryInstance3D, key: String, light_bits: int) -> void:
	key += "|L%d" % light_bits
	if not _claim(key):
		return
	var copy := _copy_3d(node)
	_shader_keys[copy] = _shader_keys_3d(node)
	copy.visible = true
	copy.cast_shadow = node.cast_shadow
	copy.transparency = node.transparency
	if light_bits != 0:
		_light_bits[copy] = light_bits
	_pending.append(copy)


## Material tạo lúc chạy (chưa gắn vào node nào): vẽ lên một ô vuông
func _add_material(material: Material) -> void:
	var key := "Material|%s" % _id(material)
	if not _claim(key):
		return
	if _material_quad == null:
		_material_quad = QuadMesh.new()
	var quad := MeshInstance3D.new()
	quad.mesh = _material_quad
	quad.material_override = material
	var keys := PackedStringArray()
	_append_shader_keys(keys, material)
	_shader_keys[quad] = keys
	_pending.append(quad)


func _add_2d(node: CanvasItem) -> void:
	var particles := node is GPUParticles2D or node is CPUParticles2D
	# Không có material riêng thì dùng shader canvas mặc định, giao diện đã biên dịch từ lúc mở game
	if node.material == null and not particles:
		return
	var key := "%s|%s" % [node.get_class() if particles else "Canvas", _id(node.material)]
	if node is GPUParticles2D:
		key += "|%s" % _id((node as GPUParticles2D).process_material)
	if not _claim(key):
		return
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
	var keys := PackedStringArray()
	_append_shader_keys(keys, node.material)
	if node is GPUParticles2D:
		_append_shader_keys(keys, (node as GPUParticles2D).process_material)
	_shader_keys[copy] = keys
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
			(copy as VisualInstance3D).layers = _probe_layer_bit() | int(_light_bits.get(copy, 0))
		_light_bits.erase(copy)
		_rig.add_child(copy)
	if copy is GPUParticles3D:
		(copy as GPUParticles3D).restart()
	elif copy is CPUParticles3D:
		(copy as CPUParticles3D).restart()
	elif copy is GPUParticles2D:
		(copy as GPUParticles2D).restart()
	elif copy is CPUParticles2D:
		(copy as CPUParticles2D).restart()


## Chờ các shader đang dịch song song xong (tối đa data.async_wait_timeout) rồi tắt chế độ dịch song song. Thanh tiến
## trình đi từ total tới total * 2 theo số shader đã xong
func _wait_async_compiles(total: int) -> void:
	var peak: int = 1
	var started_msec: int = Time.get_ticks_msec()
	var timeout_msec: int = roundi(data.async_wait_timeout * 1000.0)
	while true:
		var pending: int = _async_pending()
		peak = maxi(peak, pending)
		_report(total + roundi(total * (1.0 - float(pending) / float(peak))), total * 2)
		if pending == 0 or Time.get_ticks_msec() - started_msec > timeout_msec:
			break
		await RenderingServer.frame_post_draw
	_set_async_compile(false)


## Số shader template vá engine còn đang dịch song song
func _async_pending() -> int:
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION)


func _set_async_compile(on: bool) -> void:
	if _async_on == on:
		return
	_async_on = on
	ProjectSettings.set_setting(ASYNC_ACTIVE_SETTING, on)
	ProjectSettings.set_setting(ASYNC_PARTICLE_SETTING, on and data != null and data.async_particles)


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
