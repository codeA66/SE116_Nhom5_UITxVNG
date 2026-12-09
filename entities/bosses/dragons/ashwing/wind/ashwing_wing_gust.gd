class_name AshwingWingGust
extends Node3D
## Tạo luồng gió hướng tâm đẩy nhẹ player ra ngoài (0 sát thương) kèm VFX khi Rồng Ashwing hạ cánh hoặc cất cánh.

const LANDING_CLIP := &"landing"
const TAKEOFF_CLIP := &"takeoff"
const FLY_CLIP := &"fly"
const WIND_RECEIVER_MASK: int = 128

var _boss: Enemy
var _animator: AnimationPlayer
var _data: AshwingWingGustData
var _area: Area3D
var _vfx: AshwingWingGustVfx
var _receivers: Array[WindReceiverComponent] = []
var _visual_intensity: float = 0.0
var _gust_sfx_played: bool = false
var _last_fly_pos: float = -1.0


func setup(owner_boss: Enemy, gust_data: AshwingWingGustData) -> void:
	_boss = owner_boss
	_data = gust_data if gust_data != null else AshwingWingGustData.new()
	_animator = owner_boss.get_node_or_null("AnimationPlayer") as AnimationPlayer

	var shape := CylinderShape3D.new()
	shape.radius = _data.radius
	shape.height = _data.height
	var col := CollisionShape3D.new()
	col.name = &"GustCollision"
	col.shape = shape
	col.position = Vector3(0.0, _data.height * 0.5, 0.0)

	_area = Area3D.new()
	_area.name = &"GustArea"
	_area.collision_layer = 0
	_area.collision_mask = WIND_RECEIVER_MASK
	_area.monitoring = false
	_area.monitorable = false
	_area.add_child(col)
	_area.area_entered.connect(_on_area_entered)
	_area.area_exited.connect(_on_area_exited)
	add_child(_area)

	_vfx = AshwingWingGustVfx.new()
	_vfx.name = &"GustVfx"
	_vfx.top_level = true
	add_child(_vfx)
	_vfx.setup(_data.radius)

	if _animator != null and not _animator.animation_started.is_connected(_on_animation_started):
		_animator.animation_started.connect(_on_animation_started)
	set_physics_process(false)


func stop() -> void:
	if _area != null:
		_area.monitoring = false
	_receivers.clear()
	_visual_intensity = 0.0
	_gust_sfx_played = false
	_last_fly_pos = -1.0
	var drake := _boss as AshwingDrake
	if is_instance_valid(drake):
		drake.stop_sfx(&"wing_gust")
		drake.stop_sfx(&"wing_flap")
	if _vfx != null:
		_vfx.set_intensity(0.0, 0.0)
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_boss) or _animator == null or _boss.is_dead():
		stop()
		return
	var clip: StringName = _animator.current_animation
	if clip == FLY_CLIP and _animator.is_playing():
		if _area.monitoring:
			_area.monitoring = false
		_receivers.clear()
		if _animator.speed_scale <= 0.001:
			return
		var fly_pos := _animator.current_animation_position
		if _last_fly_pos < 0.0 or fly_pos < _last_fly_pos:
			var drake := _boss as AshwingDrake
			if drake != null:
				drake.play_sfx(&"wing_flap", 0.0, 0.0, 0.35)
		_last_fly_pos = fly_pos
		var clip_len := maxf(_animator.get_animation(FLY_CLIP).length, 0.2)
		var flap := 0.5 + 0.5 * sin((_animator.current_animation_position / clip_len) * TAU - 0.6)
		var height_atten := clampf(1.0 - maxf(_boss.model.position.y - 2.0, 0.0) / 10.0, 0.28, 1.0)
		_visual_intensity = move_toward(_visual_intensity, lerpf(0.62, 1.05, flap) * height_atten, 5.5 * delta)
		_vfx.global_position = _boss.global_position
		_vfx.set_intensity(_visual_intensity, delta)
		return
	var in_wind_clip: bool = _animator.is_playing() and (clip == LANDING_CLIP or clip == TAKEOFF_CLIP)
	if not in_wind_clip:
		_fade_out(delta, true)
		return
	if _animator.speed_scale <= 0.001:
		return

	var window: Vector2 = _data.landing_window if clip == LANDING_CLIP else _data.takeoff_window
	var pos_t: float = _animator.current_animation_position
	if pos_t > window.y:
		_fade_out(delta, true)
		return
	if pos_t < window.x:
		# Đang trong giai đoạn lấy đà trước cửa sổ đẩy gió: giữ vùng quét và _physics_process bật để không lỡ nhịp.
		if not _area.monitoring:
			_area.monitoring = true
		_fade_out(delta, false)
		return

	if not _area.monitoring:
		_area.monitoring = true
	if not _gust_sfx_played:
		_gust_sfx_played = true
		var drake := _boss as AshwingDrake
		if drake != null:
			drake.play_sfx(&"wing_gust")
	var u: float = clampf((pos_t - window.x) / maxf(window.y - window.x, 0.001), 0.0, 1.0)
	var envelope: float = sin(u * PI)
	_visual_intensity = move_toward(_visual_intensity, clampf(envelope * 1.15, 0.25, 1.1), 5.0 * delta)
	_vfx.global_position = _boss.global_position
	_vfx.set_intensity(_visual_intensity, delta)

	var base_speed: float = _data.landing_push_speed if clip == LANDING_CLIP else _data.takeoff_push_speed
	_push_receivers(base_speed * maxf(envelope, 0.35), delta)


func _fade_out(delta: float, stop_monitoring: bool) -> void:
	if stop_monitoring:
		if _area.monitoring:
			_area.monitoring = false
		_receivers.clear()
	_visual_intensity = move_toward(_visual_intensity, 0.0, 4.5 * delta)
	if _vfx != null:
		_vfx.global_position = _boss.global_position
		_vfx.set_intensity(_visual_intensity, delta)
	if stop_monitoring and _visual_intensity <= 0.005:
		set_physics_process(false)


func _push_receivers(peak_speed: float, delta: float) -> void:
	if _receivers.is_empty():
		return
	var origin: Vector3 = _boss.global_position
	var max_r: float = maxf(_data.radius, 0.1)
	for idx: int in range(_receivers.size() - 1, -1, -1):
		var receiver: WindReceiverComponent = _receivers[idx]
		if not is_instance_valid(receiver):
			_receivers.remove_at(idx)
			continue
		var offset := Vector3(receiver.global_position.x - origin.x, 0.0, receiver.global_position.z - origin.z)
		var dist: float = offset.length()
		var outward: Vector3 = offset / dist if dist >= 0.05 else _boss.get_facing_direction()
		var ratio: float = clampf(1.0 - dist / max_r, 0.0, 1.0)
		var speed: float = peak_speed * lerpf(_data.edge_falloff_min, 1.0, ratio)
		receiver.steer_push(outward * speed, _data.push_accel, delta)


func _on_animation_started(anim_name: StringName) -> void:
	if anim_name == LANDING_CLIP or anim_name == TAKEOFF_CLIP:
		_gust_sfx_played = false
		_last_fly_pos = -1.0
		if _area != null:
			_area.monitoring = true
		set_physics_process(true)
	elif anim_name == FLY_CLIP:
		_gust_sfx_played = false
		_last_fly_pos = -1.0
		if _area != null:
			_area.monitoring = false
		_receivers.clear()
		set_physics_process(true)


func _on_area_entered(area: Area3D) -> void:
	var receiver := area as WindReceiverComponent
	if receiver == null or receiver == _boss.wind_receiver:
		return
	if not _receivers.has(receiver):
		_receivers.append(receiver)


func _on_area_exited(area: Area3D) -> void:
	var receiver := area as WindReceiverComponent
	if receiver != null:
		_receivers.erase(receiver)
