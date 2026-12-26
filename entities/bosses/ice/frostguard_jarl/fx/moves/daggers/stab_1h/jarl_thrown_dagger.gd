class_name JarlThrownDagger
extends Node3D
## Thực thể dao găm ném của 1H_stab (bản trùng tu đa tầng):
## 1) Bay đi tốc độ cao kèm vỏ nón xé gió băng + đèn lạnh -> xuyên Player (1 hit) -> găm tường (Wall Ice Impact).
## 2) Cắm tường phát sáng cả tay lẫn dao + dây năng lượng kéo căng (dòng xung chảy về tay) + vệt báo tuyến dưới sàn.
## 3) Kéo dao bay ngược về tay -> kéo theo dải băng rộng nhọn nghiêng chéo trùng hướng bay về, trồi cực nhanh
##    (đuôi làm player_blocker chắn đường); trúng Player sẽ gây sát thương + impale snap khít đỉnh ngọn băng chéo
##    trong khi dải băng VẪN TIẾP TỤC mọc theo dao về tới tận tay gấu.
## 4) Dao về tới tay gấu -> giữ ngắn (stab_return_shatter_delay) -> rạn sáng & nổ vỡ đồng loạt + khói lạnh + thả cáo.

signal wall_impaled(pos: Vector3)
signal returned_to_hand

const DAGGER_SCENE := preload("res://assets/models/bosses/ice/weapons/ice_dagger_makeshift.glb")
const TETHER_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/shaders/jarl_ice_tether.gdshader")
const SPIKE_GROW_TIME: float = 0.075
const CRACK_WINDOW: float = 0.16

enum Phase { OUTBOUND, STUCK_WAIT, RETURNING, SHATTER_HOLD, DONE }

var is_stuck: bool = false

var _boss: Enemy
var _vfx: FrostguardJarlVfx
var _fx: JarlIceFx
var _data: FrostguardJarlPhase1Data
var _dir: Vector3 = Vector3.BACK
var _wall_normal: Vector3 = Vector3.FORWARD
var _phase: Phase = Phase.OUTBOUND
var _traveled: float = 0.0
var _timer: float = 0.0
var _return_origin: Vector3 = Vector3.ZERO
var _return_dir_flat: Vector3 = Vector3.FORWARD
var _return_traveled: float = 0.0
var _next_row_dist: float = 0.45

var _visual: Node3D
var _mat: ShaderMaterial
var _slipstream: MeshInstance3D
var _slip_mat: ShaderMaterial
var _tether_mesh: MeshInstance3D
var _tether_mat: ShaderMaterial
var _trail_particles: CPUParticles3D
var _light: OmniLight3D

## Cây node cố định trong không gian sân chứa dải băng chéo, vệt sàn & collider chắn đường (không trôi theo dao).
var _trail_root: Node3D
var _lane_mesh: MeshInstance3D
var _lane_mat: ShaderMaterial
var _trail_crystal_mat: ShaderMaterial
var _rows: Array[Node3D] = []
var _row_entries: Array[Dictionary] = []
var _cascade_cursor: int = 0
var _last_burst_dist: float = -10.0
var _last_flourish_dist: float = -10.0
var _flourish_count: int = 0
var _smoke_spawned: bool = false
var _impaled_player: Player

var _out_hits: Array[HurtboxComponent] = []
var _ret_hits: Array[HurtboxComponent] = []
var _ray := PhysicsRayQueryParameters3D.new()
var _hit_box := BoxShape3D.new()
var _shape_query := PhysicsShapeQueryParameters3D.new()
var _rng := RandomNumberGenerator.new()


func launch(boss: Enemy, vfx: FrostguardJarlVfx, fx: JarlIceFx, data: FrostguardJarlPhase1Data, origin: Vector3, dir: Vector3) -> void:
	_boss = boss
	_vfx = vfx
	_fx = fx
	_data = data
	_rng.randomize()
	_dir = Vector3(dir.x, 0.0, dir.z).normalized()
	if _dir.is_zero_approx():
		_dir = Vector3.BACK
	# Bay ngang tầm ngực Player (1.1m) để đọc rõ và khớp đường chém/né ở góc camera top-down.
	global_position = Vector3(origin.x, clampf(origin.y, 0.95, 1.25), origin.z)
	look_at(global_position + _dir, Vector3.UP, true)

	_build_visuals()
	_ray.collision_mask = JarlIceFx.LAYER_WORLD
	_ray.collide_with_areas = false
	_ray.collide_with_bodies = true
	var r := maxf(_data.dagger_hit_radius, 0.25)
	_hit_box.size = Vector3(r * 2.0, 1.8, r * 2.0)
	_shape_query.shape = _hit_box
	_shape_query.collision_mask = JarlIceFx.LAYER_PLAYER_HURTBOX
	_shape_query.collide_with_areas = true
	_shape_query.collide_with_bodies = false


func _exit_tree() -> void:
	_release_impaled_player()
	if is_instance_valid(_trail_root):
		_trail_root.queue_free()


func force_cancel() -> void:
	if _phase == Phase.DONE:
		return
	_phase = Phase.DONE
	is_stuck = false
	_release_impaled_player()
	if is_instance_valid(_trail_root):
		_trail_root.queue_free()
		_trail_root = null
	queue_free()


func on_boss_died() -> void:
	force_cancel()


func _build_visuals() -> void:
	_visual = DAGGER_SCENE.instantiate() as Node3D
	# GLB có mũi dao dọc +Y; xoay +90° quanh trục X đưa mũi dao hướng thẳng theo +Z (chiều look_at(..., true)).
	_visual.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_visual.scale = Vector3.ONE * 1.12
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://entities/bosses/ice/frostguard_jarl/fx/shaders/ice_crystal_weapon.gdshader")
	_mat.set_shader_parameter(&"vertex_color_weight", 0.72)
	_mat.set_shader_parameter(&"emission_strength", 0.65)
	_mat.set_shader_parameter(&"conjure_min_y", -0.62)
	_mat.set_shader_parameter(&"conjure_max_y", 1.60)
	_mat.set_shader_parameter(&"conjure_progress", 1.0)
	for child: Node in _visual.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi != null:
			mi.material_override = _mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_visual)

	# Vỏ nón xé gió & cánh vệt băng hiện đại bọc mũi dao bay tốc độ cao.
	_slipstream = MeshInstance3D.new()
	_slipstream.mesh = JarlStabMeshes.get_dagger_slipstream_mesh()
	_slip_mat = ShaderMaterial.new()
	_slip_mat.shader = TETHER_SHADER
	_slip_mat.set_shader_parameter(&"mode", 1)
	_slip_mat.set_shader_parameter(&"intensity", 1.95)
	_slip_mat.set_shader_parameter(&"seed", _rng.randf_range(0.0, 20.0))
	_slipstream.material_override = _slip_mat
	_slipstream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_slipstream)

	_trail_particles = CPUParticles3D.new()
	_trail_particles.amount = 22
	_trail_particles.lifetime = 0.24
	var qm := QuadMesh.new()
	qm.size = Vector2(0.32, 0.32)
	_trail_particles.mesh = qm
	_trail_particles.material_override = JarlIceFx.get_snow_material()
	_trail_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail_particles.gravity = Vector3.ZERO
	_trail_particles.initial_velocity_max = 1.4
	add_child(_trail_particles)

	# Dây năng lượng kéo dao chữ X có sóng lực hút ngược từ dao về tay gấu (thay CylinderMesh thô).
	_tether_mesh = MeshInstance3D.new()
	_tether_mesh.mesh = JarlStabMeshes.get_tether_cross_mesh()
	_tether_mat = ShaderMaterial.new()
	_tether_mat.shader = TETHER_SHADER
	_tether_mat.set_shader_parameter(&"mode", 0)
	_tether_mat.set_shader_parameter(&"intensity", 2.0)
	_tether_mat.set_shader_parameter(&"seed", _rng.randf_range(0.0, 20.0))
	_tether_mesh.material_override = _tether_mat
	_tether_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tether_mesh.visible = false
	add_child(_tether_mesh)

	_light = OmniLight3D.new()
	_light.light_color = Color(0.24, 0.84, 1.0)
	_light.omni_range = 6.5
	_light.light_energy = 2.8
	_light.shadow_enabled = false
	add_child(_light)


func _ensure_trail_root() -> void:
	if is_instance_valid(_trail_root):
		return
	var host := get_parent() if get_parent() != null else self
	_trail_root = Node3D.new()
	_trail_root.name = "JarlStabIceTrail"
	host.add_child(_trail_root)
	_trail_root.top_level = true
	_trail_root.global_transform = Transform3D.IDENTITY

	_trail_crystal_mat = JarlIceFx.get_crystal_material().duplicate() as ShaderMaterial
	_trail_crystal_mat.set_shader_parameter(&"crack_intensity", 0.0)
	_trail_crystal_mat.set_shader_parameter(&"crack_heat", 0.0)
	_trail_crystal_mat.set_shader_parameter(&"glow_boost", 0.45)

	# Vệt rạn băng sàn clean hiện đại báo hướng & lót chân dải băng kéo về.
	_lane_mesh = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(maxf(_data.stab_return_ice_width * 1.15, 2.2), 1.0)
	_lane_mesh.mesh = pm
	_lane_mat = ShaderMaterial.new()
	_lane_mat.shader = TETHER_SHADER
	_lane_mat.set_shader_parameter(&"mode", 2)
	_lane_mat.set_shader_parameter(&"intensity", 1.55)
	_lane_mat.set_shader_parameter(&"progress", 0.0)
	_lane_mat.set_shader_parameter(&"close_progress", 0.0)
	_lane_mat.set_shader_parameter(&"seed", _rng.randf_range(0.0, 20.0))
	_lane_mesh.material_override = _lane_mat
	_lane_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lane_mesh.visible = false
	_trail_root.add_child(_lane_mesh)


func _physics_process(delta: float) -> void:
	match _phase:
		Phase.OUTBOUND:
			_step_outbound(delta)
		Phase.STUCK_WAIT:
			_step_stuck_wait(delta)
		Phase.RETURNING:
			_step_returning(delta)
		Phase.SHATTER_HOLD:
			_step_shatter_hold(delta)


func _step_outbound(delta: float) -> void:
	var step := _data.dagger_speed * delta
	var next := global_position + _dir * step
	var space := get_world_3d().direct_space_state
	_ray.from = global_position
	_ray.to = next
	var wall := space.intersect_ray(_ray)
	var hit_wall := not wall.is_empty()
	if hit_wall:
		next = wall["position"]
		_wall_normal = wall["normal"]
		step = global_position.distance_to(next)

	_hit_players_outbound(space, global_position, next)
	global_position = next
	_traveled += step

	if hit_wall or _traveled >= _data.dagger_max_distance:
		if not hit_wall:
			_wall_normal = -_dir
		_enter_stuck()


func _enter_stuck() -> void:
	_phase = Phase.STUCK_WAIT
	_timer = 0.0
	is_stuck = true
	_slipstream.visible = false
	_trail_particles.emitting = false
	_ensure_trail_root()
	if is_instance_valid(_boss) and _boss is FrostguardJarl:
		(_boss as FrostguardJarl).play_sfx_at(&"weapon_shatter", global_position, -3.0, 0.14, 0.0, true)

	var host := get_parent() if get_parent() != null else self
	JarlSlashAftermath.spawn_wall_ice_splash(host, global_position - Vector3.UP * 0.45, _wall_normal, 2.2, _fx)
	JarlSlashAftermath.spawn_conjure_halo(self, maxf(_data.dagger_wall_hold_time, 0.2))
	wall_impaled.emit(global_position)


func _step_stuck_wait(delta: float) -> void:
	_timer += delta
	var hold_t := maxf(_data.dagger_wall_hold_time, 0.04)
	var u := clampf(_timer / hold_t, 0.0, 1.0)
	_mat.set_shader_parameter(&"glow_boost", lerpf(0.6, 4.4, u * u))
	_light.light_energy = lerpf(2.2, 5.0, u)
	_update_tether_and_lane(u)
	if _timer >= hold_t:
		_begin_returning()


func _begin_returning() -> void:
	_phase = Phase.RETURNING
	_timer = 0.0
	is_stuck = false
	_tether_mesh.visible = false
	_slipstream.visible = true
	_slip_mat.set_shader_parameter(&"intensity", 2.45)
	_trail_particles.emitting = true
	if is_instance_valid(_boss) and _boss is FrostguardJarl:
		(_boss as FrostguardJarl).play_sfx_at(&"dagger_recall", global_position, 0.0, 0.0, 0.0, false)

	_return_origin = Vector3(global_position.x, 0.0, global_position.z)
	var hand_pos := _get_hand_target()
	var span := (hand_pos - global_position).slide(Vector3.UP)
	_return_dir_flat = span.normalized() if span.length_squared() > 0.001 else -_dir
	_return_traveled = 0.0
	_next_row_dist = 0.35

	var host := get_parent() if get_parent() != null else self
	JarlSlashAftermath.spawn_anticipation_flare(host, global_position, 2.2, 0.24)
	JarlSlashAftermath.spawn_shockwave_v2(host, _return_origin + Vector3.UP * 0.08, 0.4, maxf(_data.stab_return_ice_width * 0.85, 2.4), 0.32, Vector3.UP)
	# Mọc hàng băng chéo đầu tiên ngay tại chân tường khi giật dao ra.
	_spawn_diagonal_row(_return_origin + _return_dir_flat * 0.35, _return_dir_flat)


func _step_returning(delta: float) -> void:
	if not is_instance_valid(_boss) or _boss.is_dead():
		force_cancel()
		return
	var hand_pos := _get_hand_target()
	var to_hand := hand_pos - global_position
	var dist := to_hand.length()
	var step := _data.dagger_return_speed * delta
	var fly_dir := to_hand / maxf(dist, 0.001)
	var flat_fly := Vector3(fly_dir.x, 0.0, fly_dir.z).normalized()
	if not flat_fly.is_zero_approx():
		_return_dir_flat = flat_fly
	if dist > 0.05:
		look_at(global_position + fly_dir, Vector3.UP, true)

	var arrived := dist <= maxf(step, 0.85)
	var prev_pos := global_position
	var next := hand_pos if arrived else (global_position + fly_dir * step)

	# Quét hitbox rộng & kỹ dọc đoạn kéo về (tự impale snap đỉnh băng nếu trúng cáo nhưng VẪN chạy tiếp tới tay!).
	_hit_players_returning(get_world_3d().direct_space_state, prev_pos, next, _return_dir_flat)

	global_position = next
	var flat_step := Vector2(next.x - prev_pos.x, next.z - prev_pos.z).length()
	_return_traveled += flat_step

	# Mọc liên tục dải băng rộng nhọn nghiêng chéo ngay phía sau con dao đang bay về.
	var spacing := maxf(_data.stab_return_spike_spacing, 0.45)
	while _next_row_dist <= _return_traveled - 0.15:
		var row_pt := _return_origin + _return_dir_flat * _next_row_dist
		_spawn_diagonal_row(row_pt, _return_dir_flat)
		_next_row_dist += spacing

	_update_lane_to_point(Vector3(next.x, 0.0, next.z), 1.0)

	if arrived:
		_enter_shatter_hold()


func _enter_shatter_hold() -> void:
	_phase = Phase.SHATTER_HOLD
	_timer = 0.0
	_cascade_cursor = 0
	_last_burst_dist = -10.0
	_last_flourish_dist = -10.0
	_flourish_count = 0
	_smoke_spawned = false
	# Sắp xếp hàng băng + ngọn đâm xuyên theo đúng thứ tự mọc từ tường về phía tay gấu để vỡ lần lượt theo sóng.
	_row_entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["dist"]) < float(b["dist"]))
	# Dao đã về tới tay gấu -> ẩn model bay để Jarl1HStab hiện dao trên tay & giựt lùi ngay lập tức.
	_visual.visible = false
	_slipstream.visible = false
	_tether_mesh.visible = false
	_trail_particles.emitting = false
	_light.light_energy = 1.6
	returned_to_hand.emit()


func _step_shatter_hold(delta: float) -> void:
	if not is_instance_valid(_boss) or _boss.is_dead():
		force_cancel()
		return
	_timer += delta
	var hold_dur := maxf(_data.stab_return_shatter_delay, 0.08)
	var cascade_dur := minf(0.52, hold_dur * 0.72)
	var cascade_start := maxf(hold_dur - cascade_dur, 0.0)
	if _trail_crystal_mat != null:
		var crack_end := maxf(cascade_start, minf(CRACK_WINDOW, hold_dur))
		var crack_u := clampf(_timer / maxf(crack_end, 0.04), 0.0, 1.0)
		_trail_crystal_mat.set_shader_parameter(&"crack_intensity", crack_u)
		_trail_crystal_mat.set_shader_parameter(&"glow_boost", 0.45 + crack_u * 2.35)
	if _lane_mat != null:
		var lane_u := clampf((_timer - cascade_start * 0.6) / maxf(hold_dur - cascade_start * 0.6, 0.06), 0.0, 1.0)
		_lane_mat.set_shader_parameter(&"close_progress", lane_u)

	if _timer >= cascade_start:
		var wave_u := clampf((_timer - cascade_start) / maxf(cascade_dur, 0.04), 0.0, 1.0)
		var wave_dist := wave_u * (maxf(_return_traveled, 1.5) + 0.8)
		_advance_shatter_cascade(wave_dist)
		if not _smoke_spawned and wave_u >= 0.25:
			_smoke_spawned = true
			var host := get_parent() if get_parent() != null else self
			JarlSlashAftermath.spawn_lingering_frost_smoke(host, _return_origin, _return_dir_flat, maxf(_return_traveled, 1.5), _data.stab_return_ice_width, 1.85)

	if _timer >= hold_dur:
		_shatter_all_and_finish()


func _advance_shatter_cascade(wave_dist: float) -> void:
	var host := get_parent() if get_parent() != null else self
	while _cascade_cursor < _row_entries.size() and float(_row_entries[_cascade_cursor]["dist"]) <= wave_dist:
		var entry: Dictionary = _row_entries[_cascade_cursor]
		var row_node := entry["node"] as Node3D
		var row_dist := float(entry["dist"])
		var is_impale := bool(entry["is_impale"])
		_cascade_cursor += 1
		if not is_instance_valid(row_node):
			continue
		var wpos := row_node.global_position + Vector3.UP * (1.35 if is_impale else 1.05)
		if is_impale:
			# Thả cáo ngay đúng khung hình ngọn băng đâm xuyên vỡ tung dưới lưng.
			_release_impaled_player()
			if is_instance_valid(_fx):
				_fx.spawn_shatter_burst(wpos, maxi(_data.shatter_shard_count, 14), _data.shatter_spread_speed * 1.25, 1.2)
			JarlSlashAftermath.spawn_shatter_flourish(host, wpos - Vector3.UP * 0.35, 1.35, 0.95)
		else:
			if row_dist - _last_burst_dist >= 1.65:
				if is_instance_valid(_fx):
					@warning_ignore("integer_division")
					_fx.spawn_shatter_burst(wpos, maxi(_data.shatter_shard_count / 2, 8), _data.shatter_spread_speed * 1.15, 1.05)
				_last_burst_dist = row_dist
			if _flourish_count < 4 and row_dist - _last_flourish_dist >= 3.4:
				JarlSlashAftermath.spawn_shatter_flourish(host, wpos - Vector3.UP * 0.4, 1.2, 0.95)
				_last_flourish_dist = row_dist
				_flourish_count += 1
		row_node.queue_free()


func _shatter_all_and_finish() -> void:
	_phase = Phase.DONE
	_advance_shatter_cascade(1e6)
	_release_impaled_player()

	var host := get_parent() if get_parent() != null else self
	if not _smoke_spawned:
		_smoke_spawned = true
		JarlSlashAftermath.spawn_lingering_frost_smoke(host, _return_origin, _return_dir_flat, maxf(_return_traveled, 1.5), _data.stab_return_ice_width, 1.85)

	if is_instance_valid(_trail_root):
		_trail_root.queue_free()
		_trail_root = null
	_rows.clear()
	_row_entries.clear()
	queue_free()


# ---------- Hitbox quét kỹ (lượt đi & lượt kéo về kèm Impale Snap đỉnh băng) ----------

func _hit_players_outbound(space: PhysicsDirectSpaceState3D, from_pos: Vector3, to_pos: Vector3) -> void:
	var seg := to_pos - from_pos
	var r := maxf(_data.dagger_hit_radius, 0.25)
	_hit_box.size = Vector3(r * 2.0, 1.9, maxf(seg.length() + r * 2.0, r * 2.0))
	var yaw := atan2(_dir.x, _dir.z)
	_shape_query.transform = Transform3D(Basis(Vector3.UP, yaw), (from_pos + to_pos) * 0.5)
	for hit: Dictionary in space.intersect_shape(_shape_query, 4):
		var hb := hit["collider"] as HurtboxComponent
		if hb != null and hb.owner is Player and not hb in _out_hits:
			_out_hits.append(hb)
			var src: Node = _boss if is_instance_valid(_boss) else null
			var info := DamageInfo.new(_data.dagger_damage, DamageInfo.Type.ICE, _dir * _data.dagger_knockback, src)
			info.direction = _dir
			hb.receive_hit(info)


func _hit_players_returning(space: PhysicsDirectSpaceState3D, from_pos: Vector3, to_pos: Vector3, flat_dir: Vector3) -> void:
	var seg := Vector3(to_pos.x - from_pos.x, 0.0, to_pos.z - from_pos.z)
	var width := maxf(_data.stab_return_ice_width, _data.dagger_hit_radius * 2.0)
	var mid := (from_pos + to_pos) * 0.5
	# Quét trọn bề ngang dải băng chéo và nối liền toàn bộ bước chạy giữa 2 frame vật lý để không lướt hụt ở 40 m/s.
	_hit_box.size = Vector3(width, 2.3, maxf(seg.length() + 1.5, 1.8))
	var yaw := atan2(flat_dir.x, flat_dir.z)
	_shape_query.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(mid.x, 1.15, mid.z))
	for hit: Dictionary in space.intersect_shape(_shape_query, 4):
		var hb := hit["collider"] as HurtboxComponent
		if hb == null or not (hb.owner is Player) or hb in _ret_hits:
			continue
		var player := hb.owner as Player
		if not player.is_inside_tree() or player.health == null or player.health.is_dead():
			continue
		_ret_hits.append(hb)
		var src: Node = _boss if is_instance_valid(_boss) else null
		# Không đẩy knockback ngang để cáo bị ghim thẳng lên đỉnh ngọn băng ngay tại vị trí dính đòn.
		var info := DamageInfo.new(_data.dagger_return_damage, DamageInfo.Type.ICE, Vector3.ZERO, src)
		info.direction = flat_dir
		info.staggers = false
		var accepted := hb.receive_hit(info)
		if accepted and not player.health.is_dead() and not player.is_impaled():
			_impale_player_on_diagonal_spire(player, flat_dir)


func _impale_player_on_diagonal_spire(player: Player, flat_dir: Vector3) -> void:
	_ensure_trail_root()
	var tilt_rad := deg_to_rad(clampf(_data.stab_return_spike_tilt_deg, 10.0, 50.0))
	var yaw := atan2(flat_dir.x, flat_dir.z)
	# Xoay +tilt_rad quanh trục local +X làm ngọn băng nghiêng về phía +Z = hướng dao bay về tay gấu!
	var tilt_basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt_rad)
	var desired_h := clampf(_data.impale_lift_height, 1.8, 3.6)
	# Kéo dài thêm 0.38m để mũi băng sắc xuyên gọn qua thân cáo và nhô nhẹ phía trên, triệt tiêu cảm giác hở lưng.
	var spire_len := clampf((desired_h + 0.38) / maxf(cos(tilt_rad), 0.5), 2.6, 4.6)

	# Đặt gốc băng lùi nhẹ phía sau gót chân cáo để mũi băng đâm xiên chéo xuyên đúng tâm thân cáo.
	var p_floor := Vector3(player.global_position.x, 0.0, player.global_position.z)
	var base_pos := p_floor - flat_dir * (sin(tilt_rad) * spire_len * 0.25)
	var snap_point := base_pos + tilt_basis * Vector3(0.0, spire_len - 0.36, 0.0)

	var spire_row := _DiagonalImpaleSpire.new()
	_trail_root.add_child(spire_row)
	spire_row.global_position = base_pos
	spire_row.setup(tilt_basis, spire_len, _trail_crystal_mat)
	_rows.append(spire_row)
	var spire_dist := maxf((base_pos - _return_origin).dot(_return_dir_flat), 0.0)
	_row_entries.append({"node": spire_row, "dist": spire_dist, "is_impale": true})

	var host := get_parent() if get_parent() != null else self
	JarlSlashAftermath.spawn_shockwave_v2(host, p_floor + Vector3.UP * 0.08, 0.35, 2.4, 0.30, Vector3.UP)
	if is_instance_valid(_fx):
		_fx.spawn_shatter_burst(p_floor + Vector3.UP * 0.5, 10, 5.0, 0.85)

	# Snap tâm thân cáo nằm ngửa khớp CHÍNH XÁC ngay trên trục mũi băng chéo (cáo bị xuyên ghim thật không hở khoảng không).
	player.begin_impale(p_floor, snap_point.y, SPIKE_GROW_TIME + 0.02, snap_point)
	_impaled_player = player


func _spawn_diagonal_row(center_pos: Vector3, flat_dir: Vector3) -> void:
	_ensure_trail_root()
	var width := maxf(_data.stab_return_ice_width, 1.4)
	var spacing := maxf(_data.stab_return_spike_spacing, 0.45)
	var tilt_deg := clampf(_data.stab_return_spike_tilt_deg, 10.0, 50.0)
	var yaw := atan2(flat_dir.x, flat_dir.z)

	# Tránh đặt blocker đè trực tiếp lên vị trí cáo đang bị impale để không gây kẹt va chạm khi thả cáo.
	var allow_blocker := true
	if is_instance_valid(_impaled_player):
		var d2 := Vector2(center_pos.x - _impaled_player.global_position.x, center_pos.z - _impaled_player.global_position.z).length()
		if d2 < 1.35:
			allow_blocker = false

	var row := _DiagonalSpikeRow.new()
	_trail_root.add_child(row)
	row.global_position = Vector3(center_pos.x, 0.0, center_pos.z)
	row.rotation.y = yaw
	row.setup(
		width,
		_data.stab_return_spike_height_min,
		_data.stab_return_spike_height_max,
		tilt_deg,
		spacing,
		_trail_crystal_mat,
		allow_blocker,
		_rng
	)
	_rows.append(row)
	var row_dist := maxf((Vector3(center_pos.x, 0.0, center_pos.z) - _return_origin).dot(_return_dir_flat), 0.0)
	_row_entries.append({"node": row, "dist": row_dist, "is_impale": false})

	# Phun tuyết nhẹ & sóng xung kích thưa theo bước trồi để cảm giác băng xé mặt đất lao về cực đã.
	if _rows.size() % 3 == 1:
		var host := get_parent() if get_parent() != null else self
		JarlSlashAftermath.spawn_shockwave_v2(host, Vector3(center_pos.x, 0.07, center_pos.z), 0.3, width * 0.65, 0.26, Vector3.UP)


func _update_tether_and_lane(u: float) -> void:
	var hand_pos := _get_hand_target()
	var span := hand_pos - global_position
	var length := span.length()
	if length < 0.15:
		_tether_mesh.visible = false
		return
	_tether_mesh.visible = true
	var mid := (global_position + hand_pos) * 0.5
	_tether_mesh.global_position = mid
	_tether_mesh.look_at(hand_pos, Vector3.UP, true)
	# Xoay trục +Y của dây (UV.y = 0 -> 1) trùng trục +Z (từ dao hướng về tay gấu).
	_tether_mesh.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	var thick := lerpf(0.75, 1.35, u)
	_tether_mesh.scale = Vector3(thick, length, thick)
	_tether_mat.set_shader_parameter(&"span_length", length)
	_tether_mat.set_shader_parameter(&"progress", u)

	_update_lane_between(Vector3(global_position.x, 0.0, global_position.z), Vector3(hand_pos.x, 0.0, hand_pos.z), u)


func _update_lane_to_point(end_floor: Vector3, prog: float) -> void:
	_update_lane_between(_return_origin, end_floor, prog)


func _update_lane_between(start_floor: Vector3, end_floor: Vector3, prog: float) -> void:
	if not is_instance_valid(_lane_mesh):
		return
	var diff := end_floor - start_floor
	diff.y = 0.0
	var length := diff.length()
	if length < 0.35:
		_lane_mesh.visible = false
		return
	var d := diff / length
	_lane_mesh.visible = true
	_lane_mesh.global_position = (start_floor + end_floor) * 0.5 + Vector3.UP * 0.05
	_lane_mesh.rotation = Vector3(0.0, atan2(d.x, d.z), 0.0)
	_lane_mesh.scale = Vector3(1.0, 1.0, length)
	_lane_mat.set_shader_parameter(&"span_length", length)
	_lane_mat.set_shader_parameter(&"progress", prog)


func _get_hand_target() -> Vector3:
	if is_instance_valid(_vfx):
		var hp := _vfx.get_right_hand_world_pos()
		hp.y = maxf(hp.y, 1.05)
		return hp
	if is_instance_valid(_boss):
		return _boss.global_position + Vector3.UP * 1.35
	return global_position - _dir * 6.0


func _release_impaled_player() -> void:
	if is_instance_valid(_impaled_player):
		_impaled_player.release_impale()
		_impaled_player = null


# ---------- Hàng cụm băng chéo trồi cực nhanh + vật cản player_blocker ----------

class _DiagonalSpikeRow extends Node3D:
	var _meshes: Array[MeshInstance3D] = []
	var _target_scales: Array[Vector3] = []
	var _elapsed: float = 0.0

	func setup(
		width: float,
		h_min: float,
		h_max: float,
		tilt_deg: float,
		spacing: float,
		mat: ShaderMaterial,
		with_blocker: bool,
		rng: RandomNumberGenerator
	) -> void:
		var variants := JarlSlashMeshes.get_cluster_meshes()
		var half_w := width * 0.46
		var count := rng.randi_range(3, 4)
		for i: int in range(count):
			var lane_u := (float(i) + rng.randf_range(0.16, 0.84)) / float(count)
			var lx := lerpf(-half_w, half_w, lane_u)
			var lz := rng.randf_range(-spacing * 0.34, spacing * 0.34)
			var center_bias := 1.0 - clampf(absf(lx) / maxf(half_w, 0.1), 0.0, 1.0) * 0.28
			var h := rng.randf_range(h_min, h_max) * center_bias
			var w := rng.randf_range(0.62, 1.02)

			var mi := MeshInstance3D.new()
			mi.mesh = variants[rng.randi_range(0, variants.size() - 1)]
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = Vector3(lx, 0.0, lz)
			# Nghiêng chéo mạnh về phía +Z (hướng dao bay về gấu) kết hợp góc xoay phụ tự nhiên.
			var tilt_r := deg_to_rad(tilt_deg + rng.randf_range(-5.0, 6.0))
			var roll_r := signf(lx) * rng.randf_range(0.06, 0.22)
			mi.basis = Basis(Vector3.RIGHT, tilt_r) * Basis(Vector3.FORWARD, roll_r) * Basis(Vector3.UP, rng.randf_range(-PI, PI))
			mi.scale = Vector3(w, 0.05, w)
			add_child(mi)
			_meshes.append(mi)
			_target_scales.append(Vector3(w, h, w))

		if with_blocker:
			# Đuôi dải băng sau khi mọc đứng làm vật cản cứng (player_blocker = 256, không gây sát thương).
			var body := StaticBody3D.new()
			body.collision_layer = JarlIceFx.LAYER_PLAYER_BLOCKER
			body.collision_mask = 0
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(width * 0.82, maxf(h_min, 2.2), maxf(spacing * 0.92, 0.7))
			cs.shape = box
			cs.position = Vector3(0.0, box.size.y * 0.5, 0.35)
			body.add_child(cs)
			add_child(body)

	func _process(delta: float) -> void:
		_elapsed += delta
		var u := clampf(_elapsed / JarlThrownDagger.SPIKE_GROW_TIME, 0.0, 1.0)
		var y_mult := 1.0
		if u < 1.0:
			y_mult = lerpf(0.04, 1.09, 1.0 - pow(1.0 - u, 3.0))
		else:
			var s_u := clampf((_elapsed - JarlThrownDagger.SPIKE_GROW_TIME) / 0.06, 0.0, 1.0)
			y_mult = lerpf(1.09, 1.0, s_u)
			if s_u >= 1.0:
				set_process(false)
		for idx: int in range(_meshes.size()):
			var sc := _target_scales[idx]
			_meshes[idx].scale = Vector3(sc.x, sc.y * y_mult, sc.z)


class _DiagonalImpaleSpire extends Node3D:
	var _mi: MeshInstance3D
	var _target_len: float = 3.0
	var _elapsed: float = 0.0

	func setup(tilt_basis: Basis, spire_len: float, mat: ShaderMaterial) -> void:
		_target_len = maxf(spire_len, 1.2)
		_mi = MeshInstance3D.new()
		_mi.mesh = JarlStabMeshes.get_angled_impale_spire_mesh()
		_mi.material_override = mat
		_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mi.basis = tilt_basis
		_mi.scale = Vector3(1.22, 0.05, 1.22)
		add_child(_mi)

	func _physics_process(delta: float) -> void:
		_elapsed += delta
		var u := clampf(_elapsed / (JarlThrownDagger.SPIKE_GROW_TIME + 0.02), 0.0, 1.0)
		var ease_out := 1.0 - pow(1.0 - u, 3.0)
		_mi.scale = Vector3(1.25, _target_len * ease_out, 1.25)
		if u >= 1.0:
			set_physics_process(false)
