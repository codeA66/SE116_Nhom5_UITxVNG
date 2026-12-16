class_name Enemy
extends Character
## Lớp cơ sở cho mọi quái. Lo: thông số từ EnemyData, mục tiêu (player), đòn đánh, nháy sáng khi trúng đòn,
## nháy báo trước khi ra đòn, chết vì hết máu / vực / gai. Hành vi nằm ở các state (entities/enemies/_base/states).
## Quái mới: New Inherited Scene từ enemy.tscn, gán EnemyData, thêm model vào Model/Visual, thêm state riêng nếu cần.

signal died(enemy: Enemy)
## Điều kiện được ngủ ngoài màn hình vừa đổi (có / mất mục tiêu, chết). OffscreenSleep nghe signal này
signal offscreen_sleep_blockers_changed

const ATTACK_POOL_SCOPE := &"enemy_attack_pool_scope"

@export var data: EnemyData
## Tên & biệt danh boss (`Name - The ...`) hiện kèm hiệu ứng nguyên tố khi camera zoom lúc mở màn.
@export var boss_title: BossTitleData
## Phủ lên model khi bị đánh trúng
@export var hit_flash_material: Material
@export var hit_flash_time: float = 0.06
## Phủ lên model trong lúc lấy đà ra đòn: báo trước cho người chơi né
@export var telegraph_material: Material
## Viền phủ thường trực lên model (tách quái khỏi nền cùng màu). Hit flash tạm thay chỗ rồi trả lại viền
@export var outline_material: Material
## Phủ lên model trong lúc bị đóng băng (kỹ năng Băng Giá); hit flash tạm thay chỗ rồi trả lại lớp băng
@export var frozen_material: Material

@export_group("Behaviour States")
## Tên node state dùng khi có mục tiêu. Quái có cách tiếp cận riêng (giữ khoảng cách, bay vòng...)
## thêm node state mới vào StateMachine rồi đổi tên ở đây, không sửa state dùng chung
@export var chase_state: StringName = &"Chase"
## Tên node state ra đòn (cận chiến, bắn, lao húc... mỗi kiểu một state)
@export var attack_state: StringName = &"Attack"

## Mục tiêu đang đuổi (null = không đuổi)
var target: Node3D:
	set(value):
		var next_player: Player = value as Player
		if next_player and not next_player.is_targetable():
			return
		if target == value:
			return
		var previous_player: Player = target as Player
		if is_instance_valid(previous_player) and previous_player.targetability_changed.is_connected(_on_targetability_changed):
			previous_player.targetability_changed.disconnect(_on_targetability_changed)
		target = value
		if next_player:
			next_player.targetability_changed.connect(_on_targetability_changed)
		offscreen_sleep_blockers_changed.emit()
		_on_target_changed(target)
## Đòn gần nhất trúng quái, state Hurt đọc để đẩy lùi
var last_hit: DamageInfo
## Số giây đóng băng còn lại, state Frozen đọc và đếm lùi
var freeze_time_left: float = 0.0
var home_position: Vector3
var _attack_cooldown_left: float = 0.0
var _flash_tween: Tween
var _area_speed_factors: Dictionary[Node, float] = {}
var _area_speed_factor: float = 1.0
var _persistent_overlay_hook: Callable = Callable()
var _dormant: bool = false

@onready var hitbox: HitboxComponent = $Model/Hitbox
@onready var health: HealthComponent = $HealthComponent
@onready var hurtbox: HurtboxComponent = $HurtboxComponent
@onready var sensor: EnemySensor = $EnemySensor
@onready var spacing: EnemySpacing = get_node_or_null(^"EnemySpacing") as EnemySpacing


func _ready() -> void:
	assert(data != null, "%s chưa gán EnemyData" % name)
	# Áp dụng cả scene kế thừa đã override collision_mask từ trước.
	set_collision_mask_value(3, true)
	movement = data.movement
	super()
	home_position = global_position
	health.max_health = data.max_health
	health.heal_full()
	sensor.radius = data.detect_range
	hitbox.set_reach(data.hitbox_reach)
	if wind_receiver:
		wind_receiver.wind_multiplier = data.wind_multiplier
		wind_receiver.pushed.connect(_on_wind_pushed)
	sensor.target_entered.connect(_on_target_entered)
	hurtbox.hurt.connect(_on_hurt)
	health.died.connect(_on_died)
	# Nghe chính signal died (không nghe máu về 0): boss nhiều phase chỉ phát died khi chết thật
	if not data.bestiary_id.is_empty():
		died.connect(_record_bestiary_kill, CONNECT_ONE_SHOT)
	if outline_material:
		_set_overlay(null)


func _pre_state_update(delta: float) -> void:
	_attack_cooldown_left = maxf(_attack_cooldown_left - delta, 0.0)

func move_toward_direction(direction: Vector3, delta: float) -> void:
	var steered_direction: Vector3 = spacing.steer(direction) if spacing != null else direction
	super(steered_direction * _area_speed_factor, delta)


## Giữ từng nguồn riêng để rời một vùng không gỡ luôn vùng còn chồng lên quái.
func set_area_speed_modifier(area_source: Node, factor: float) -> void:
	if factor < 1.0:
		_area_speed_factors[area_source] = clampf(factor, 0.1, 1.0)
	else:
		_area_speed_factors.erase(area_source)
	_area_speed_factor = 1.0
	for area_factor: float in _area_speed_factors.values():
		_area_speed_factor = minf(_area_speed_factor, area_factor)


# ---------- Mục tiêu ----------

func has_target() -> bool:
	return is_instance_valid(target)


## Khoảng cách ngang tới mục tiêu (bỏ chênh lệch độ cao)
func distance_to_target() -> float:
	if not has_target():
		return INF
	var offset := target.global_position - global_position
	offset.y = 0.0
	return offset.length()


func direction_to_target() -> Vector3:
	if not has_target():
		return Vector3.ZERO
	var offset := target.global_position - global_position
	offset.y = 0.0
	return offset.normalized()


func distance_from_home() -> float:
	var offset := global_position - home_position
	offset.y = 0.0
	return offset.length()


func forget_target() -> void:
	target = null


## Nhận lại mục tiêu cảm biến đang thấy. Cảm biến chỉ báo lúc player vừa bước vào vùng, nên nếu quái bỏ
## mục tiêu khi player vẫn đứng trong vùng thì không có lần báo nào nữa và quái đứng im mãi
func reacquire_target() -> void:
	if not has_target() and not is_dead() and is_instance_valid(sensor.target):
		target = sensor.target


## Ngủ ngoài màn hình chỉ khi chưa phát hiện ai và còn sống: quái đang đuổi / đánh / diễn cảnh chết luôn chạy
func can_sleep_offscreen() -> bool:
	return not has_target() and not is_dead()


## Mục tiêu đã ra quá xa, hoặc quái bị kéo quá xa chỗ xuất phát
func should_give_up_chase() -> bool:
	return not has_target() or distance_to_target() > data.lose_range or distance_from_home() > data.leash_range


# ---------- Đòn đánh ----------

func can_attack() -> bool:
	return data.attack != null and _attack_cooldown_left <= 0.0 and distance_to_target() <= data.attack_range


func start_attack_cooldown() -> void:
	_attack_cooldown_left = data.attack_cooldown


func resists_knockback() -> bool:
	return false


## Đang lấy đà / ra đòn có giáp: trúng đòn vẫn mất máu nhưng không bị ngắt chiêu.
## State ra đòn tự báo pha có giáp (EnemyState.is_hit_armored), EnemyData.attack_armor tắt cho từng loại quái
func is_attack_armored() -> bool:
	if not data.attack_armor:
		return false
	var state := state_machine.current_state as EnemyState
	return state != null and state.is_hit_armored()


func get_slip_steering() -> Vector3:
	return direction_to_target()


func get_slip_recovery_state() -> StringName:
	return &"Dead" if is_dead() else (chase_state if has_target() else &"Patrol")


func play_slip_animation() -> void:
	play_anim(&"Idle")


func set_telegraph(_on: bool) -> void:
	# Đã bỏ hiệu ứng chớp cam cảnh báo trên cơ thể cho toàn bộ boss và quái.
	_set_overlay(null)


# ---------- Animation: bỏ qua nếu model chưa có clip (quái dùng hình tạm) ----------

func play_anim(anim_name: StringName) -> void:
	if _anim.has_animation(anim_name):
		super(anim_name)


func play_action(anim_name: StringName, speed: float = 1.0, blend: float = -1.0) -> void:
	if _anim.has_animation(anim_name):
		super(anim_name, speed, blend)


## Dừng hình animation (bị đóng băng) hoặc chạy tiếp; dùng speed_scale nên clip đang chạy giữ nguyên tư thế
func set_animation_frozen(frozen: bool) -> void:
	_anim.speed_scale = 0.0 if frozen else 1.0


# ---------- Chết vì môi trường (KillZone / gai gọi tới) ----------

func on_kill_zone_entered() -> void:
	_die_now()


func on_lethal_zone_entered(_red_flash: bool = false) -> void:
	_die_now()


func is_dead() -> bool:
	return health.is_dead()


## Đóng băng duration giây (nhân freeze_multiplier). Đang đóng băng thì lấy thời gian dài hơn, không cộng dồn.
## Trả false nếu quái miễn băng, đã chết hoặc scene quái không có state Frozen
func freeze(duration: float) -> bool:
	var time := duration * data.freeze_multiplier
	if is_dead() or not data.freezable or time <= 0.0 or not state_machine.has_state(EnemyState.FROZEN):
		return false
	freeze_time_left = maxf(freeze_time_left, time)
	if not is_frozen():
		state_machine.transition_to(EnemyState.FROZEN)
	return true


func is_frozen() -> bool:
	return state_machine != null and state_machine.current_state != null and state_machine.current_state.name == EnemyState.FROZEN


## Ngủ yên (đứng sẵn trong phòng, trận chưa bắt đầu): tắt cảm biến nên không tự lao vào player.
## Bị đánh vẫn phản ứng như thường. Gọi trễ vì có thể chạy trong callback vật lý (player bước vào Trigger)
## Hộp bao (toạ độ thế giới) của mọi mesh trong model; model trống thì là hộp 0 tại chân quái
func get_model_aabb() -> AABB:
	var box := AABB(global_position, Vector3.ZERO)
	var first := true
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		if not mesh_node.is_visible_in_tree() or mesh_node.mesh == null:
			continue
		var b := mesh_node.global_transform * mesh_node.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


func set_dormant(dormant: bool) -> void:
	_dormant = dormant
	sensor.set_deferred(&"monitoring", not dormant)


func is_dormant() -> bool:
	return _dormant


func _on_target_changed(_new_target: Node3D) -> void:
	pass


## Đòn đã phóng sống theo phạm vi giao tranh, dù quái tạo đòn đã chết.
func get_attack_pool_scope() -> Node:
	var scope: Node = self
	var parent: Node = scope.get_parent()
	while parent != null and parent != get_tree().root and not scope.is_in_group(ATTACK_POOL_SCOPE):
		scope = parent
		parent = scope.get_parent()
	return scope


# ---------- Nội bộ ----------

func _die_now() -> void:
	if health.is_dead():
		return
	health.take_damage(health.current_health)


func _on_target_entered(body: Node3D) -> void:
	if not is_dead():
		target = body


func _on_targetability_changed(targetable: bool) -> void:
	if targetable:
		return
	forget_target()
	_cancel_targeted_attack.call_deferred()


func _cancel_targeted_attack() -> void:
	if is_dead() or has_target() or state_machine.current_state == null:
		return
	var current: StringName = state_machine.current_state.name
	if current == attack_state or current == chase_state:
		state_machine.transition_to(get_slip_recovery_state())


func _on_hurt(info: DamageInfo, _damage_taken: int) -> void:
	last_hit = info
	# Bị đánh từ xa (tên bắn, sau lưng) thì quay sang đuổi người đánh
	if info.source is Node3D and target == null:
		target = info.source as Node3D
	_flash_hit()
	# Đòn không làm khựng (tick cháy) thì cũng không đẩy nhẹ: lửa không bao giờ đẩy
	# Đang trong băng: vẫn mất máu nhưng không khựng, không bị đẩy ra khỏi băng
	if is_dead() or is_frozen() or resists_knockback() or not info.staggers:
		return
	if data.stagger_on_hit and not is_attack_armored():
		state_machine.transition_to(EnemyState.HURT)
	else:
		# Quái có giáp hoặc đang vung đòn: không khựng, chỉ bị đẩy nhẹ
		velocity += info.knockback * data.armored_knockback_scale


func _on_wind_pushed(_impulse: Vector3) -> void:
	if is_dead() or is_frozen() or not data.stagger_on_wind or is_zero_approx(data.wind_multiplier):
		return
	state_machine.transition_to(EnemyState.BLOWN)


## Ghi vào Sổ Quái Vật. Nối một lần: đường chết phụ phát died lần nữa cũng không tính thêm
func _record_bestiary_kill(_enemy: Enemy) -> void:
	GameState.record_kill(data.bestiary_id)


func _on_died() -> void:
	_area_speed_factors.clear()
	_area_speed_factor = 1.0
	state_machine.transition_to(EnemyState.DEAD)
	died.emit(self)
	offscreen_sleep_blockers_changed.emit()


func _flash_hit() -> void:
	if hit_flash_material == null:
		return
	_set_overlay(hit_flash_material)
	if _flash_tween:
		_flash_tween.kill()
	_flash_tween = create_tween()
	_flash_tween.tween_interval(hit_flash_time)
	_flash_tween.tween_callback(_set_overlay.bind(null))


## Đăng ký callback vẽ lớp phủ thường trực (vd vệt nứt máu boss) để hit flash luôn trả về đúng trạng thái hiện tại.
func set_persistent_overlay_hook(hook: Callable) -> void:
	_persistent_overlay_hook = hook
	refresh_persistent_overlay()


func refresh_persistent_overlay() -> void:
	_set_overlay(null)


## mat = null: trả về lớp phủ thường trực (viền hoặc hook nứt máu, nếu có)
func _set_overlay(mat: Material) -> void:
	if mat == null:
		if frozen_material and is_frozen():
			mat = frozen_material
		elif _persistent_overlay_hook.is_valid():
			_persistent_overlay_hook.call(outline_material)
			return
		else:
			mat = outline_material
	if model == null:
		return
	for node in model.find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).material_overlay = mat
