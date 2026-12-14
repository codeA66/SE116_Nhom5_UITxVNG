class_name ArrowProjectile
extends Node3D
## Tên bay thẳng theo +Z. Quét cả đoạn đường mỗi physics frame để không xuyên vật mỏng.
## Kéo theo một vệt sáng (Trail) dài dần theo quãng đã bay. Trúng vật: dừng tại chỗ trúng, ẩn mũi tên,
## gọi hiệu ứng trúng, để vệt co về và mờ hết rồi mới coi là xong.
## Dùng với ObjectPool: hết việc thì phát finished để pool thu lại; không ai nghe (không có pool) thì tự xoá.

## Trúng vật hoặc hết thời gian bay, và vệt đã tắt
signal finished(arrow: ArrowProjectile)

## Tên trúng thứ gì đó (quái hoặc tường) tại position: buff nguyên tố của cung nghe signal này
signal impacted(position: Vector3, direction: Vector3)
signal enemy_damaged
signal enemy_damage_confirmed(hurtbox: HurtboxComponent, position: Vector3, direction: Vector3)

@export_flags_3d_physics var collision_mask: int = 5 # world + enemy

@export_group("Hit")
## Độ "dày" của tên khi chạm quái (m): quét một khối cầu theo đường bay để lệch chuột một chút vẫn trúng
## (cách game top-down hay làm: phóng to vùng trúng thay vì bắt nhắm thật chuẩn). 0 = tia mỏng như cũ.
## Tường / vật cản vẫn dò bằng tia mỏng, để tên bay sát mép tường không bị dừng sớm.
@export_range(0.0, 2.0, 0.01, "or_greater") var hit_radius: float = 0.35
## Lớp được dò bằng khối cầu (chỉ phe bị bắn: quái); tường không thuộc lớp này
@export_flags_3d_physics var target_mask: int = 4 # enemy

@export_group("Trail")
## Chiều dài tối đa của vệt sau mũi tên (m); 0 = tắt vệt
@export_range(0.0, 20.0, 0.1, "or_greater") var trail_length: float = 2.5
## Thời gian vệt co về và mờ hết sau khi trúng / hết tầm (s)
@export_range(0.0, 2.0, 0.01, "or_greater") var trail_fade_time: float = 0.15
## Vệt bắt đầu lùi sau mũi tên bao nhiêu mét (để vệt không phủ lên model tên); 0 = ngay tại mũi
@export_range(0.0, 5.0, 0.01, "or_greater") var trail_head_offset: float = 0.0

@export_group("Flight FX")
## Hạt chỉ phát lúc tên đang bay (đốm sáng rơi theo đuôi...); tắt khi trúng / hết tầm / về pool
@export var flight_particles: Array[CPUParticles3D] = []

@export_group("Impact")
## Kích thước hiệu ứng trúng (CombatFx.spawn_arrow_impact); 0 = không phát
@export_range(0.0, 4.0, 0.05, "or_greater") var impact_scale: float = 1.0
## Hiệu ứng trúng riêng của loại tên này (gốc scene là ArrowImpact); để trống = hiệu ứng tên mặc định của CombatFx
@export var impact_scene: PackedScene

## Danh sách tĩnh các mũi tên đang bay để Boss/AI đọc trực tiếp không cần quét group mỗi frame.
static var active_arrows: Array[ArrowProjectile] = []

var _attack: AttackData
var _damage: int = 0
var _velocity: Vector3
var _remaining: float
var _source: Node3D
var _previous_position: Vector3
var _traveled: float = 0.0
var _dodged_rids: Array[RID] = []
## > 0: đã trúng / hết tầm, đang cho vệt tắt dần
var _fade_left: float = 0.0
var _fading: bool = false
var _trail_intensity: float = 1.0
var _default_visual_enabled: bool = true
var _visual_trail_length: float = 0.0
var _reported_enemy_damage: bool = false
var _damage_being_applied: DamageInfo
var _confirmed_damage: int = 0
var _deflected: bool = false
var _deflect_vel: Vector3 = Vector3.ZERO
var _deflect_left: float = 0.0
## Truy vấn quét khối cầu tạo một lần, mỗi frame chỉ đổi vị trí / quãng (không cấp phát trong vòng lặp nóng)
var _sweep: PhysicsShapeQueryParameters3D
var _sweep_shape: SphereShape3D
## Tư thế gốc của Model trong scene (có thể đã xoay sẵn để đầu tên hướng +Z); trả về đúng tư thế này thay vì
## đặt rotation = 0, nếu không tên dùng lại từ pool sẽ bị lật ngược 180 độ
var _model_rest: Transform3D

@onready var _model: Node3D = $Model
@onready var _trail: MeshInstance3D = $Trail
@onready var _trail_material: ShaderMaterial = _trail.material_override as ShaderMaterial


func _ready() -> void:
	add_to_group(&"arrows")
	_model_rest = _model.transform
	_trail_intensity = float(_trail_material.get_shader_parameter(&"intensity"))
	# Tạo pool hiệu ứng trúng ngay khi tên được tạo (lúc pool tên khởi tạo), tránh giật ở phát trúng đầu tiên
	if impact_scene:
		CombatFx.prepare_arrow_impact_scene(impact_scene)
	_sweep_shape = SphereShape3D.new()
	_sweep = PhysicsShapeQueryParameters3D.new()
	_sweep.shape = _sweep_shape
	_sweep.collide_with_areas = true
	_sweep.collide_with_bodies = true
	set_physics_process(false)


## damage < 0 = dùng attack.damage
func launch(attack: AttackData, speed: float, lifetime: float, direction: Vector3, source: Node3D, origin: Vector3, damage: int = -1) -> void:
	_attack = attack
	_damage = attack.damage if damage < 0 else damage
	_velocity = direction.normalized() * speed
	_remaining = lifetime
	_source = source
	_previous_position = origin
	_traveled = 0.0
	_fading = false
	_deflected = false
	_deflect_vel = Vector3.ZERO
	_deflect_left = 0.0
	_visual_trail_length = 0.0
	_reported_enemy_damage = false
	set_default_visual_enabled(true)
	_model.visible = true
	_trail_material.set_shader_parameter(&"intensity", _trail_intensity)
	_set_trail_length(0.0)
	_sweep_shape.radius = maxf(hit_radius, 0.001)
	_sweep.collision_mask = target_mask
	_dodged_rids.clear()
	_sweep.exclude = [(source as CollisionObject3D).get_rid()] if source is CollisionObject3D else []
	look_at(global_position + direction, Vector3.UP, true)
	reset_physics_interpolation()
	for particles in flight_particles:
		particles.restart()
	if not active_arrows.has(self):
		active_arrows.append(self)
	set_physics_process(true)


func _exit_tree() -> void:
	active_arrows.erase(self)


func is_in_flight() -> bool:
	return is_physics_processing() and not _fading and not _deflected


func get_flight_direction() -> Vector3:
	return _velocity.normalized() if not _velocity.is_zero_approx() else Vector3.ZERO


## Đòn của lượt bắn hiện tại (người bắn đọc hitstop khi tên gây sát thương thật)
func get_attack() -> AttackData:
	return _attack


func _physics_process(delta: float) -> void:
	if _deflected:
		_deflect_left -= delta
		_deflect_vel.y -= 24.0 * delta
		global_position += _deflect_vel * delta
		_model.rotation_degrees += Vector3(680.0, 260.0, 420.0) * delta
		if _deflect_left <= 0.0:
			_model.transform = _model_rest
			_deflected = false
			_finish()
		return
	if _fading:
		_update_fade(delta)
		return
	var next := global_position + _velocity * minf(delta, _remaining)
	var query := PhysicsRayQueryParameters3D.create(_previous_position, next, collision_mask)
	query.collide_with_areas = true
	query.hit_from_inside = true
	var exclude_rids: Array[RID] = []
	if is_instance_valid(_source) and _source is CollisionObject3D:
		exclude_rids.append((_source as CollisionObject3D).get_rid())
	if not _dodged_rids.is_empty():
		exclude_rids.append_array(_dodged_rids)
	query.exclude = exclude_rids
	_sweep.exclude = exclude_rids
	var space := get_world_3d().direct_space_state
	var result := space.intersect_ray(query)
	# Quái chạm khối cầu trước khi tia mỏng chạm thứ gì (kể cả tường) thì tính trúng quái
	var motion := next - _previous_position
	var target := _sweep_targets(space, motion)
	if not target.is_empty():
		var ray_fraction := 2.0
		if not result.is_empty():
			ray_fraction = _previous_position.distance_to(result["position"]) / maxf(motion.length(), 0.0001)
		if float(target["fraction"]) <= ray_fraction:
			result = target
	if not result.is_empty():
		var hit_position: Vector3 = result["position"]
		var collider := result["collider"] as Node
		var hurtbox := collider as HurtboxComponent
		if hurtbox == null and collider:
			hurtbox = collider.get_node_or_null(^"HurtboxComponent") as HurtboxComponent
		if hurtbox:
			var flight_direction: Vector3 = _velocity.normalized()
			var element_id: StringName = get_meta(&"fusion_element_id", &"")
			if hurtbox.owner != null and hurtbox.owner.has_method(&"try_proactive_arrow_dodge") and bool(hurtbox.owner.call(&"try_proactive_arrow_dodge", self, flight_direction)):
				# Boss chủ động né tên thành công ngay trước lúc va chạm: cho mũi tên bay vút qua sạch sẽ 0 sát thương.
				_dodged_rids.append(hurtbox.get_rid())
				if hurtbox.owner is CollisionObject3D:
					_dodged_rids.append((hurtbox.owner as CollisionObject3D).get_rid())
				_traveled += global_position.distance_to(next)
				global_position = next
				_previous_position = next
				_remaining -= delta
				_set_trail_length(_traveled)
				if _remaining <= 0.0:
					_start_fade()
				return
			if hurtbox.owner != null and hurtbox.owner.has_method(&"handle_shield_arrow_hit") and bool(hurtbox.owner.call(&"handle_shield_arrow_hit", self, hit_position, flight_direction, element_id)):
				active_arrows.erase(self)
				_deflected = true
				_deflect_left = 0.55
				_deflect_vel = Vector3(-flight_direction.x * 4.5, 11.5, -flight_direction.z * 4.5)
				global_position = hit_position - flight_direction * 0.15
				_trail.visible = false
				_stop_flight_particles()
				return
			var source: Node = _source if is_instance_valid(_source) else null
			var info: DamageInfo = DamageInfo.new(_damage, _attack.damage_type, flight_direction * _attack.knockback, source)
			info.set_meta(&"from_arrow", true)
			info.set_contact(hit_position, flight_direction)
			info.apply_weapon_damage_bonus(self)
			_apply_arrow_hit(hurtbox, info)
		# Lùi một chút khỏi điểm trúng để vật nở ra (hố hút) không lọt vào trong tường
		impacted.emit(hit_position - _velocity.normalized() * 0.3, _velocity.normalized())
		_traveled += global_position.distance_to(hit_position)
		global_position = hit_position
		# Nguyên tố có VFX riêng (Cung Lửa...) tắt lớp mặc định thì tự lo cả hình trúng
		if impact_scale > 0.0 and _default_visual_enabled:
			if impact_scene:
				CombatFx.spawn_arrow_impact_scene(impact_scene, hit_position, _velocity, impact_scale)
			else:
				CombatFx.spawn_arrow_impact(hit_position, _velocity, impact_scale)
		_start_fade()
		return
	_traveled += global_position.distance_to(next)
	global_position = next
	_previous_position = next
	_remaining -= delta
	_set_trail_length(_traveled)
	if _remaining <= 0.0:
		_start_fade()


func _apply_arrow_hit(hurtbox: HurtboxComponent, info: DamageInfo) -> void:
	if _reported_enemy_damage or hurtbox.health == null or not _counts_as_enemy(hurtbox):
		hurtbox.receive_hit(info)
		return
	# Dùng lượng máu signal báo để pha hồi máu của boss vẫn tính đúng nhát đã gây sát thương.
	_damage_being_applied = info
	_confirmed_damage = 0
	hurtbox.hurt.connect(_collect_damage)
	hurtbox.receive_hit(info)
	if is_instance_valid(hurtbox):
		hurtbox.hurt.disconnect(_collect_damage)
	_damage_being_applied = null
	if _confirmed_damage > 0:
		_reported_enemy_damage = true
		enemy_damaged.emit()
		if is_instance_valid(hurtbox):
			enemy_damage_confirmed.emit(hurtbox, info.contact_position, info.contact_direction)


## Quái / boss thật, hoặc hình nộm tập bắn (để thử nạp năng lượng bằng cung, như kiếm chém hình nộm cũng nạp)
func _counts_as_enemy(hurtbox: HurtboxComponent) -> bool:
	if hurtbox.owner is TrainingDummy:
		return true
	return hurtbox.get_collision_layer_value(3) and hurtbox.owner is Character


func _collect_damage(info: DamageInfo, amount: int) -> void:
	if info == _damage_being_applied:
		_confirmed_damage = amount


## Quét khối cầu bán kính hit_radius theo quãng bay frame này, chỉ trên target_mask.
## Trả về {collider, position, fraction} của mục tiêu có hurtbox chạm sớm nhất; rỗng nếu không chạm / hit_radius = 0
func _sweep_targets(space: PhysicsDirectSpaceState3D, motion: Vector3) -> Dictionary:
	if hit_radius <= 0.0 or motion.is_zero_approx():
		return {}
	_sweep.transform = Transform3D(Basis.IDENTITY, _previous_position)
	_sweep.motion = motion
	# [an toàn, chạm]: 1.0 = đi hết quãng không chạm gì
	var fractions := space.cast_motion(_sweep)
	if fractions.size() < 2 or fractions[1] >= 1.0:
		return {}
	var at := _previous_position + motion * fractions[1]
	_sweep.transform = Transform3D(Basis.IDENTITY, at)
	_sweep.motion = Vector3.ZERO
	for hit: Dictionary in space.intersect_shape(_sweep, 4):
		var collider := hit["collider"] as Node
		if collider is HurtboxComponent or (collider and collider.get_node_or_null(^"HurtboxComponent")):
			return {"collider": collider, "position": at, "fraction": fractions[1]}
	return {}


## ObjectPool gọi khi nhả về
func pool_released() -> void:
	active_arrows.erase(self)
	_dodged_rids.clear()
	set_physics_process(false)
	_deflected = false
	_fading = false
	_model.transform = _model_rest
	_stop_flight_particles()


func _start_fade() -> void:
	active_arrows.erase(self)
	_model.visible = false
	_stop_flight_particles()
	_fading = true
	_fade_left = trail_fade_time
	_update_fade(0.0)


## Vệt co về chỗ trúng và mờ dần; hết thì báo xong
func _update_fade(delta: float) -> void:
	_fade_left -= delta
	var t := clampf(_fade_left / trail_fade_time, 0.0, 1.0) if trail_fade_time > 0.0 else 0.0
	_set_trail_length(minf(_traveled, trail_length) * t)
	_trail_material.set_shader_parameter(&"intensity", _trail_intensity * t)
	if t <= 0.0:
		_finish()


## Vệt nằm sau đầu tên (gốc node), dài length nhưng không quá trail_length.
## Shader streak lấy trục và độ dài từ trục Y của node: Y hướng theo +Z (hướng bay)
func _set_trail_length(length: float) -> void:
	var l := minf(length, trail_length)
	_visual_trail_length = l
	_trail.visible = _default_visual_enabled and l > 0.001
	if not _trail.visible:
		return
	_trail.transform = Transform3D(Basis(Vector3.RIGHT, Vector3.BACK * l, Vector3.DOWN), Vector3(0.0, 0.0, -trail_head_offset - l * 0.5))


## Nguyên tố có VFX riêng thay lớp vệt/hạt/hình trúng mặc định; không đổi model hoặc đạn đạo.
func set_default_visual_enabled(enabled: bool) -> void:
	_default_visual_enabled = enabled
	_set_trail_length(_visual_trail_length)
	for particles: CPUParticles3D in flight_particles:
		particles.visible = enabled
		particles.emitting = enabled and is_physics_processing() and not _fading


## Ngừng phát hạt mới; hạt đã phát (toạ độ thế giới) tự tàn hết
func _stop_flight_particles() -> void:
	for particles in flight_particles:
		particles.emitting = false


func _finish() -> void:
	active_arrows.erase(self)
	_dodged_rids.clear()
	set_physics_process(false)
	_fading = false
	_trail.visible = false
	if finished.get_connections().is_empty():
		queue_free()
	else:
		finished.emit(self)
