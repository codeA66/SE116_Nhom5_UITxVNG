class_name SummonCircle
extends Node3D
## Vòng triệu hồi 3 bước: (1) vòng ma thuật hiện trên mặt đất (charge_time) → (2) bóng ma đúng dáng quái dựng từ
## chân lên đầu (form_time) → (3) quái thật xuất hiện giữa vòng, vòng loé rồi tắt.
## Quái thật chỉ vào cây ở bước 3: player thấy trước chỗ và loại quái sắp ra, không bị đánh lén.
## Bóng ma là bản sao node Model/Visual của chính con quái (không script, không va chạm), nên loại quái mới tự có
## bóng đúng dáng mà không cần sửa file này.
## Dùng lại được qua ObjectPool (pool_released); xong việc phát finished để chủ nhả về pool.
## Hiệu năng: chỉ bật _process trong lúc chạy; bóng ma tạo một lần mỗi lượt triệu hồi, không tạo mỗi frame.

signal summoned(enemy: Enemy)
signal finished

const GHOST_SHADER: Shader = preload("res://assets/vfx/enemies/shared/summon_circle/summon_ghost.gdshader")

@export_group("Timing")
## Bước 1: vòng hiện và tụ (s). 0 = bỏ qua
@export_range(0.0, 5.0, 0.01) var charge_time: float = 0.3
## Bước 2: bóng ma dựng từ dưới lên (s). 0 = không có bóng ma
@export_range(0.0, 5.0, 0.01) var form_time: float = 0.5
## Vòng nở từ tâm ra đủ cỡ (s)
@export_range(0.01, 2.0, 0.01) var grow_time: float = 0.12
## Quái bật từ hơi nhỏ lên đủ cỡ (s)
@export_range(0.01, 2.0, 0.01) var rise_time: float = 0.18
## Vòng mờ tắt sau khi quái ra (s)
@export_range(0.01, 2.0, 0.01) var fade_time: float = 0.25

@export_group("Look")
## Bán kính vòng (m)
@export_range(0.1, 20.0, 0.05) var radius: float = 1.2
@export var glow_color: Color = Color(0.15, 0.95, 0.45)
## Cỡ Model lúc quái vừa ra (tỉ lệ), bật lên 1
@export_range(0.01, 1.0, 0.01) var rise_start_scale: float = 0.85
## Độ sáng vòng lúc tụ (đầu → cuối) và lúc loé khi quái ra
@export var charge_intensity: Vector2 = Vector2(0.5, 1.3)
@export_range(0.0, 6.0, 0.1) var flash_intensity: float = 2.6

var _enemy: Enemy
var _model: Node3D
var _parent: Node
var _at: Vector3
var _elapsed: float = 0.0
var _summon_at: float = -1.0
var _material: ShaderMaterial
var _ghost: Node3D
var _ghost_material: ShaderMaterial
## Độ cao thế giới chân / đỉnh bóng ma: dải dựng chạy từ x lên y
var _ghost_span: Vector2 = Vector2.ZERO

@onready var _ring: MeshInstance3D = $Ring


func _ready() -> void:
	# Material riêng mỗi vòng (vài vòng trong pool): độ sáng chỉnh riêng mà không ảnh hưởng vòng khác
	_material = (_ring.material_override as ShaderMaterial).duplicate() as ShaderMaterial
	_ring.material_override = _material
	_ghost_material = ShaderMaterial.new()
	_ghost_material.shader = GHOST_SHADER
	_hide()


## Bắt đầu triệu hồi enemy (chưa vào cây) làm con của parent, tại điểm at (toạ độ thế giới)
func play(enemy: Enemy, parent: Node, at: Vector3) -> void:
	_free_ghost()
	_enemy = enemy
	_model = null
	_parent = parent
	_at = at
	_elapsed = 0.0
	_summon_at = -1.0
	global_position = at
	_material.set_shader_parameter(&"glow_color", glow_color)
	_ghost_material.set_shader_parameter(&"glow_color", glow_color)
	visible = true
	set_process(true)
	_advance()


func is_playing() -> bool:
	return is_processing()


## Tiến độ bước tạo hình: 0 lúc bóng ma bắt đầu dựng, 1 khi dựng xong (và sau đó)
func get_form_progress() -> float:
	if form_time <= 0.0:
		return 1.0 if _elapsed >= charge_time else 0.0
	return clampf((_elapsed - charge_time) / form_time, 0.0, 1.0)


## ObjectPool: nhả về thì dừng hẳn (quái chưa ra thì không bao giờ ra)
func pool_released() -> void:
	_hide()


func _process(delta: float) -> void:
	_elapsed += delta
	_advance()
	if _summon_at >= 0.0 and _elapsed - _summon_at >= maxf(rise_time, fade_time):
		_finish()


## Chuyển bước theo thời gian đã trôi rồi cập nhật hình
func _advance() -> void:
	if _summon_at < 0.0:
		if _ghost == null and form_time > 0.0 and _elapsed >= charge_time:
			_build_ghost()
		if _elapsed >= charge_time + form_time:
			_summon()
	_apply()


func _build_ghost() -> void:
	if not is_instance_valid(_enemy):
		return
	var model := _enemy.get_node_or_null(^"Model") as Node3D
	if model == null:
		return
	var source := model.get_node_or_null(^"Visual") as Node3D
	if source == null:
		source = model
	# Không DUPLICATE_SCRIPTS / SIGNALS / GROUPS: bóng ma chỉ là hình, không chạy logic của quái
	_ghost = source.duplicate(0) as Node3D
	_ghost.name = "Ghost"
	add_child(_ghost)
	_ghost.transform = model.transform * (source.transform if source != model else Transform3D.IDENTITY)
	var bottom := INF
	var top := -INF
	for node in _ghost.find_children("*", "", true, false):
		if node is CollisionObject3D:
			# Phòng hờ Visual có vật va chạm: bóng ma không được chặn đường hay nhận đòn
			node.queue_free()
		elif node is GeometryInstance3D:
			var geo := node as GeometryInstance3D
			geo.material_override = _ghost_material
			geo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if geo.is_visible_in_tree():
				var box := geo.global_transform * geo.get_aabb()
				bottom = minf(bottom, box.position.y)
				top = maxf(top, box.end.y)
	if bottom == INF:
		bottom = global_position.y
		top = global_position.y + 1.0
	_ghost_span = Vector2(bottom, top)


func _summon() -> void:
	_summon_at = _elapsed
	_free_ghost()
	if not is_instance_valid(_enemy) or not is_instance_valid(_parent):
		_enemy = null
		return
	# Đặt vị trí trước khi vào cây: _ready của quái lấy chỗ đứng này làm nhà (home_position)
	if _parent is Node3D:
		_enemy.position = (_parent as Node3D).to_local(_at)
	else:
		_enemy.position = _at
	_parent.add_child(_enemy)
	_model = _enemy.get_node_or_null(^"Model") as Node3D
	summoned.emit(_enemy)


func _apply() -> void:
	var grow := clampf(_elapsed / grow_time, 0.0, 1.0)
	var size := radius * 2.0 * (1.0 - pow(1.0 - grow, 3.0))
	_ring.scale = Vector3(maxf(size, 0.001), 1.0, maxf(size, 0.001))
	var intensity: float
	if _summon_at < 0.0:
		var charge := clampf(_elapsed / maxf(charge_time + form_time, 0.001), 0.0, 1.0)
		intensity = lerpf(charge_intensity.x, charge_intensity.y, charge)
		if _ghost != null:
			# Dựng nhanh lúc đầu, chậm dần khi gần đỉnh: đầu quái "đông lại" rõ hơn
			var form := 1.0 - pow(1.0 - get_form_progress(), 2.0)
			# Vượt đỉnh một chút để dải sáng mép đi hết đầu quái
			_ghost_material.set_shader_parameter(&"reveal_y", lerpf(_ghost_span.x, _ghost_span.y + 0.2, form))
	else:
		var after := clampf((_elapsed - _summon_at) / fade_time, 0.0, 1.0)
		intensity = flash_intensity * (1.0 - after) * (1.0 - after)
		_apply_rise()
	_material.set_shader_parameter(&"intensity", intensity)


func _apply_rise() -> void:
	if not is_instance_valid(_model):
		return
	var t := clampf((_elapsed - _summon_at) / rise_time, 0.0, 1.0)
	# Nảy nhẹ quá cỡ rồi về 1: quái "bật" ra khỏi khuôn bóng ma
	var eased := 1.0 + 2.70158 * pow(t - 1.0, 3.0) + 1.70158 * pow(t - 1.0, 2.0)
	_model.scale = Vector3.ONE * lerpf(rise_start_scale, 1.0, eased)


func _finish() -> void:
	if is_instance_valid(_model):
		_model.scale = Vector3.ONE
	_hide()
	finished.emit()


func _free_ghost() -> void:
	if _ghost != null:
		_ghost.free()
		_ghost = null


func _hide() -> void:
	_free_ghost()
	_enemy = null
	_model = null
	_parent = null
	visible = false
	set_process(false)
