class_name InkSummon
extends EnemySummonEffect
## Quái hiện ra từ mực: (1) vũng mực loang, vệt mực xoáy vào tâm (gather_time) → (2) bóng quái đen như mực đắp từ
## chân lên (form_time) → (3) mực rã ra lộ màu thật (color_time) → (4) đổi bóng lấy quái thật, mực bắn tung, vũng thu lại.
## Quái thật chỉ vào cây ở bước 4: trước đó không có AI, va chạm hay vùng nhận đòn, nên không đánh và không bị đánh.
## Bóng là bản sao Model/Visual của chính con quái (không script, không va chạm): loại quái mới tự có bóng đúng dáng.
## Dùng lại qua ObjectPool; chỉ bật _process trong lúc chạy, bóng tạo một lần mỗi lượt.

const GHOST_SHADER: Shader = preload("res://assets/vfx/enemies/shared/ink_summon/ink_ghost.gdshader")

@export_group("Timing")
## Bước 1: vũng loang, mực xoáy vào (s)
@export_range(0.05, 5.0, 0.01) var gather_time: float = 0.7
## Bước 2: bóng mực đắp từ chân lên đầu (s)
@export_range(0.05, 5.0, 0.01) var form_time: float = 0.7
## Bước 3: mực rã, lộ màu thật (s)
@export_range(0.05, 5.0, 0.01) var color_time: float = 0.4
## Vũng thu lại sau khi quái ra (s)
@export_range(0.05, 3.0, 0.01) var pool_fade_time: float = 0.35

@export_group("Look")
## Bán kính vũng mực (m)
@export_range(0.2, 10.0, 0.05) var radius: float = 1.1
## Vũng loang vượt cỡ một chút lúc quái ra rồi thu lại
@export_range(1.0, 2.0, 0.01) var pool_burst_scale: float = 1.15

var _enemy: Enemy
var _parent: Node
var _at: Vector3
var _elapsed: float = 0.0
var _summon_at: float = -1.0
var _end_at: float = 0.0
var _pool_material: ShaderMaterial
var _ghost: Node3D
var _ghost_material: ShaderMaterial
## Hình học của bóng và vật liệu override gốc để bước 3 trả lại màu thật
var _ghost_geos: Array[GeometryInstance3D] = []
var _ghost_overrides: Array[Material] = []
var _ghost_span: Vector2 = Vector2.ZERO
var _colored: bool = false

@onready var _pool: MeshInstance3D = $Pool
@onready var _wisps: CPUParticles3D = $Wisps
@onready var _splash: CPUParticles3D = $Splash


func _ready() -> void:
	# Vài hiệu ứng trong pool chạy cùng lúc: mỗi cái một material để hình vũng và độ loang riêng
	_pool_material = (_pool.material_override as ShaderMaterial).duplicate() as ShaderMaterial
	_pool.material_override = _pool_material
	_ghost_material = ShaderMaterial.new()
	_ghost_material.shader = GHOST_SHADER
	_hide()


func _exit_tree() -> void:
	# Rời phòng giữa lúc hiện: quái chưa vào cây không có cha, tự giải phóng để không rò bộ nhớ
	if is_instance_valid(_enemy) and _enemy.get_parent() == null:
		_enemy.free()
	_enemy = null


func play(enemy: Enemy, parent: Node, at: Vector3) -> void:
	_free_ghost()
	_enemy = enemy
	_parent = parent
	_at = at
	_elapsed = 0.0
	_summon_at = -1.0
	_colored = false
	# Quay theo hướng đặt quái để bóng mực đứng đúng hướng quái thật sẽ đứng
	var facing := enemy.basis.orthonormalized()
	if parent is Node3D:
		facing = (parent as Node3D).global_basis.orthonormalized() * facing
	global_transform = Transform3D(facing, at)
	_pool_material.set_shader_parameter(&"seed", randf() * 100.0)
	_pool.scale = Vector3.ONE * radius * 2.0
	_wisps.emission_ring_radius = radius * 1.3
	_wisps.emission_ring_inner_radius = radius * 0.9
	_wisps.restart()
	_wisps.emitting = true
	visible = true
	set_process(true)
	_apply()


## ObjectPool: nhả về thì dừng hẳn (quái chưa ra thì không bao giờ ra)
func pool_released() -> void:
	_hide()


func _process(delta: float) -> void:
	_elapsed += delta
	if _summon_at < 0.0:
		if _ghost == null and _elapsed >= gather_time:
			_wisps.emitting = false
			_build_ghost()
		if not _colored and _elapsed >= gather_time + form_time:
			_start_color()
		if _elapsed >= gather_time + form_time + color_time:
			_summon()
	_apply()
	if _summon_at >= 0.0 and _elapsed >= _end_at:
		_hide()
		finished.emit()


func _apply() -> void:
	var spread: float
	var opacity := 1.0
	if _summon_at < 0.0:
		var t := clampf(_elapsed / gather_time, 0.0, 1.0)
		# Loang nhanh rồi chậm dần như mực thấm giấy
		spread = 1.0 - pow(1.0 - t, 3.0)
		if _ghost != null:
			var form := clampf((_elapsed - gather_time) / form_time, 0.0, 1.0)
			form = 1.0 - pow(1.0 - form, 2.0)
			_ghost_material.set_shader_parameter(&"reveal_y", lerpf(_ghost_span.x - 0.1, _ghost_span.y + 0.25, form))
			if _colored:
				var fade := clampf((_elapsed - gather_time - form_time) / color_time, 0.0, 1.0)
				_ghost_material.set_shader_parameter(&"dissolve", fade)
	else:
		var after := clampf((_elapsed - _summon_at) / pool_fade_time, 0.0, 1.0)
		spread = lerpf(pool_burst_scale, 0.0, after * after)
		opacity = 1.0 - after
	_pool_material.set_shader_parameter(&"spread", minf(spread, 1.0))
	_pool.scale = Vector3.ONE * radius * 2.0 * maxf(spread, 1.0)
	_pool_material.set_shader_parameter(&"opacity", opacity)


func _build_ghost() -> void:
	if not is_instance_valid(_enemy):
		return
	var model := _enemy.get_node_or_null(^"Model") as Node3D
	if model == null:
		return
	var source := model.get_node_or_null(^"Visual") as Node3D
	if source == null:
		source = model
	# Không DUPLICATE_SCRIPTS / SIGNALS / GROUPS: bóng chỉ là hình, không chạy logic của quái
	_ghost = source.duplicate(0) as Node3D
	_ghost.name = "Ghost"
	add_child(_ghost)
	_ghost.transform = model.transform * (source.transform if source != model else Transform3D.IDENTITY)
	_ghost_material.set_shader_parameter(&"dissolve", 0.0)
	var bottom := INF
	var top := -INF
	for node in _ghost.find_children("*", "", true, false):
		if node is CollisionObject3D:
			# Phòng hờ Visual có vật va chạm: bóng không được chặn đường hay nhận đòn
			node.queue_free()
		elif node is GeometryInstance3D:
			var geo := node as GeometryInstance3D
			_ghost_geos.append(geo)
			_ghost_overrides.append(geo.material_override)
			geo.material_override = _ghost_material
			geo.material_overlay = null
			geo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if geo.is_visible_in_tree():
				var box := geo.global_transform * geo.get_aabb()
				bottom = minf(bottom, box.position.y)
				top = maxf(top, box.end.y)
	if bottom == INF:
		bottom = global_position.y
		top = global_position.y + 1.0
	_ghost_span = Vector2(bottom, top)


## Bước 3: trả vật liệu gốc cho bóng, mực chuyển thành lớp phủ rã dần để lộ màu thật
func _start_color() -> void:
	_colored = true
	for i in _ghost_geos.size():
		var geo := _ghost_geos[i]
		if not is_instance_valid(geo):
			continue
		geo.material_override = _ghost_overrides[i]
		geo.material_overlay = _ghost_material


func _summon() -> void:
	_summon_at = _elapsed
	_end_at = _summon_at + maxf(pool_fade_time, _splash.lifetime)
	_free_ghost()
	_splash.restart()
	if not is_instance_valid(_enemy) or not is_instance_valid(_parent):
		_enemy = null
		return
	# Đặt vị trí trước khi vào cây: _ready của quái lấy chỗ đứng này làm nhà (home_position)
	if _parent is Node3D:
		_enemy.position = (_parent as Node3D).to_local(_at)
	else:
		_enemy.position = _at
	var enemy := _enemy
	_enemy = null
	_parent.add_child(enemy)
	summoned.emit(enemy)


func _free_ghost() -> void:
	if _ghost != null:
		_ghost.free()
		_ghost = null
	_ghost_geos.clear()
	_ghost_overrides.clear()


func _hide() -> void:
	_free_ghost()
	if is_instance_valid(_enemy) and _enemy.get_parent() == null:
		# Nhả về pool trước khi kịp ra: quái này không bao giờ vào trận, giải phóng luôn
		_enemy.free()
	_enemy = null
	_parent = null
	_wisps.emitting = false
	visible = false
	set_process(false)
