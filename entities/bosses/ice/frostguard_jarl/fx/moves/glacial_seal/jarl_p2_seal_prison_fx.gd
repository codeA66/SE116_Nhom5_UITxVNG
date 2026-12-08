class_name JarlP2SealPrisonFx
extends Node3D
## Tổ hợp VFX & va chạm cho cụm 8 Khối Cube Băng Trong Suốt Lấp Lánh (chia 3 tầng độ cao & vị trí cân đối tự nhiên)
## xoay bám Player -> dừng lóe -> lùi lấy đà (cửa sổ Dash né) -> lao hợp nhất thành Khối Cube Băng Phong Ấn trong suốt
## kèm icon nhấn chuột trái nhấp nháy, rung trái-phải & rạn nứt mỗi click, và BurnableComponent riêng cho khắc hệ Lửa (FireRain).

signal snap_resolved(caught_player: bool, locked_pos: Vector3)
signal prison_broken(by_fire: bool, fire_kind: StringName)

const CUBE_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/glacial_seal/jarl_p2_seal_cube.gdshader")
const CIRCLE_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/glacial_seal/jarl_p2_magic_circle.gdshader")
const BURNABLE_LAYER_BIT: int = 512

# Bố cục 8 khối cube băng chia 3 tầng độ cao đối xứng tự nhiên:
# - 3 khối lớn thấp gần mặt đất (0.52m, 0.82m, 0.66m)
# - 3 khối trung bình tầm giữa (1.68m, 2.18m, 1.90m)
# - 2 khối nhỏ bay cao trên không trung (3.05m, 3.60m)
const CUBE_LAYOUT: Array[Dictionary] = [
	{"angle_deg": 18.0,  "radius_mult": 1.06, "height": 0.52, "size": 0.90, "speed_mult": 1.00, "bob_amp": 0.08, "tier": 0},
	{"angle_deg": 142.0, "radius_mult": 1.20, "height": 0.82, "size": 1.00, "speed_mult": 0.96, "bob_amp": 0.09, "tier": 0},
	{"angle_deg": 258.0, "radius_mult": 1.12, "height": 0.66, "size": 0.86, "speed_mult": 1.04, "bob_amp": 0.07, "tier": 0},
	{"angle_deg": 78.0,  "radius_mult": 1.38, "height": 1.68, "size": 0.74, "speed_mult": 1.24, "bob_amp": 0.14, "tier": 1},
	{"angle_deg": 198.0, "radius_mult": 0.96, "height": 2.18, "size": 0.70, "speed_mult": 1.30, "bob_amp": 0.16, "tier": 1},
	{"angle_deg": 318.0, "radius_mult": 1.28, "height": 1.90, "size": 0.78, "speed_mult": 1.20, "bob_amp": 0.13, "tier": 1},
	{"angle_deg": 112.0, "radius_mult": 0.84, "height": 3.05, "size": 0.58, "speed_mult": 1.56, "bob_amp": 0.20, "tier": 2},
	{"angle_deg": 292.0, "radius_mult": 1.06, "height": 3.60, "size": 0.54, "speed_mult": 1.64, "bob_amp": 0.22, "tier": 2},
]

enum Stage { IDLE, ORBIT, PAUSE_GLINT, PULLBACK, SNAP_SEAL, SEALED, SHATTERED }

static var _beveled_cube_mesh: ArrayMesh
static var _mouse_tex_idle: ImageTexture
static var _mouse_tex_press: ImageTexture

var _fx: JarlIceFx
var _data: FrostguardJarlPhase2Data
var _target: Node3D
var _sealed_player: Player

var _stage: Stage = Stage.IDLE
var _elapsed: float = 0.0
var _floor_y: float = 0.0
var _capture_radius: float = 2.35
var _locked_pos: Vector3 = Vector3.ZERO
var _required_clicks: int = 10
var _clicks_done: int = 0
var _broken_by_fire: bool = false
var _fire_break_kind: StringName = &""

var _orbit_root: Node3D
var _cube_nodes: Array[MeshInstance3D] = []
var _cube_mats: Array[ShaderMaterial] = []
var _cube_angles: PackedFloat32Array = PackedFloat32Array()
var _cube_radii: PackedFloat32Array = PackedFloat32Array()
var _cube_heights: PackedFloat32Array = PackedFloat32Array()
var _cube_sizes: PackedFloat32Array = PackedFloat32Array()
var _cube_speeds: PackedFloat32Array = PackedFloat32Array()
var _cube_bob_amps: PackedFloat32Array = PackedFloat32Array()
var _cube_spin_axes: Array[Vector3] = []
var _cube_pullback_starts: Array[Vector3] = []
var _floor_ring: MeshInstance3D
var _floor_ring_mat: ShaderMaterial
var _orbit_sparkles: CPUParticles3D
var _orbit_light: OmniLight3D

var _prison_root: Node3D
var _prison_cube: MeshInstance3D
var _prison_mat: ShaderMaterial
var _prison_accents: Array[MeshInstance3D] = []
var _prompt_sprite: Sprite3D
var _burnable: BurnableComponent
var _shake_time: float = 0.0
var _shake_duration: float = 0.16
var _prompt_blink_clock: float = 0.0
var _prompt_pop: float = 0.0
var _prison_flash: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	set_physics_process(false)


## Khởi chạy chuỗi 8 khối cube băng trong suốt lấp lánh xoay quanh Player -> dừng lóe -> lùi lấy đà -> hợp nhất phong ấn.
func launch(fx: JarlIceFx, data: FrostguardJarlPhase2Data, target_node: Node3D, floor_y: float) -> void:
	_fx = fx
	_data = data if data != null else FrostguardJarlPhase2Data.new()
	_target = target_node
	_sealed_player = null
	_floor_y = floor_y
	_capture_radius = maxf(_data.seal_capture_radius, 0.9)
	_required_clicks = maxi(_data.seal_break_clicks, 1)
	_clicks_done = 0
	_broken_by_fire = false
	_fire_break_kind = &""
	_rng.randomize()

	_locked_pos = _sample_target_floor_pos(global_position)
	global_position = _locked_pos

	_ensure_shared_assets()
	_build_orbit_visuals()
	_elapsed = 0.0
	_stage = Stage.ORBIT
	set_physics_process(true)


func get_stage_name() -> StringName:
	match _stage:
		Stage.ORBIT:
			return &"ORBIT"
		Stage.PAUSE_GLINT:
			return &"PAUSE_GLINT"
		Stage.PULLBACK:
			return &"PULLBACK"
		Stage.SNAP_SEAL:
			return &"SNAP_SEAL"
		Stage.SEALED:
			return &"SEALED"
		Stage.SHATTERED:
			return &"SHATTERED"
		_:
			return &"IDLE"


func get_orbit_cube_count() -> int:
	return _cube_nodes.size()


func get_orbit_cube_heights() -> PackedFloat32Array:
	return _cube_heights.duplicate()


func get_orbit_cube_radii() -> PackedFloat32Array:
	return _cube_radii.duplicate()


func get_crack_progress() -> float:
	if _broken_by_fire:
		return 1.0
	return clampf(float(_clicks_done) / float(maxi(_required_clicks, 1)), 0.0, 1.0)


func get_clicks_done() -> int:
	return _clicks_done


func is_prompt_visible() -> bool:
	return is_instance_valid(_prompt_sprite) and _prompt_sprite.visible


func was_broken_by_fire() -> bool:
	return _broken_by_fire


func get_fire_break_kind() -> StringName:
	return _fire_break_kind


func is_actively_sealing() -> bool:
	return _stage == Stage.SEALED


func get_locked_position() -> Vector3:
	return _locked_pos


## PlayerFrozenState gọi mỗi khi nhấn Chuột Trái (không cầm Kiếm Lửa): rung trái-phải + rạn sáng + văng mảnh băng.
func register_escape_click() -> bool:
	if _stage != Stage.SEALED:
		return false
	_clicks_done += 1
	_shake_time = _shake_duration
	_prompt_pop = 1.0
	_prison_flash = 1.35
	var crack := get_crack_progress()
	if _prison_mat != null:
		_prison_mat.set_shader_parameter(&"crack_intensity", crack)
		_prison_mat.set_shader_parameter(&"flash_boost", 1.35)
	if is_instance_valid(_fx):
		_fx.spawn_shatter_burst(_locked_pos + Vector3.UP * 1.15, 7, 6.2, 0.72)
	ScreenShake.add_trauma(0.10)
	if _clicks_done >= _required_clicks:
		_shatter_prison(false, &"", true)
		return true
	return false


## Khắc hệ Lửa bí mật phá tan Khối Băng Phong Ấn bằng làn hơi nước nóng + mảng băng văng tỏa cực nổi bật!
func break_by_fire(kind: StringName, _breaker: Node = null) -> void:
	if _stage != Stage.SEALED:
		return
	var release_player_here := (kind == &"fire_rain")
	_shatter_prison(true, kind, release_player_here)


## Đại Kiếm Trời Giáng cắm trúng khối băng -> vỡ tan khối băng (không tính là phá bằng lửa) & trả Player trước khi trừ máu.
func shatter_by_sky_sword() -> void:
	if _stage != Stage.SEALED:
		return
	_shatter_prison(false, &"", true)


## Hủy cưỡng bức (boss chết / Menu O dừng) -> giải phóng Player an toàn & tự dọn sạch.
func force_cancel() -> void:
	if is_instance_valid(_sealed_player) and _sealed_player.is_glacial_frozen():
		_sealed_player.release_glacial_freeze()
	_sealed_player = null
	_disable_burnable()
	_stage = Stage.SHATTERED
	set_physics_process(false)
	queue_free()


func _physics_process(delta: float) -> void:
	if _stage == Stage.IDLE or _stage == Stage.SHATTERED:
		set_physics_process(false)
		return
	_elapsed += delta

	match _stage:
		Stage.ORBIT:
			_tick_orbit(delta)
		Stage.PAUSE_GLINT:
			_tick_pause_glint(delta)
		Stage.PULLBACK:
			_tick_pullback(delta)
		Stage.SNAP_SEAL:
			_tick_snap_seal(delta)
		Stage.SEALED:
			_tick_sealed(delta)


func _tick_orbit(delta: float) -> void:
	var dur := maxf(_data.seal_orbit_duration, 0.15)
	var u := clampf(_elapsed / dur, 0.0, 1.0)
	_locked_pos = _sample_target_floor_pos(_locked_pos)
	global_position = _locked_pos

	var fade_in := _smoothstep(0.0, 0.20, u)
	var base_omega := lerpf(2.15, 3.65, u)
	for i: int in range(_cube_nodes.size()):
		var mi := _cube_nodes[i]
		if not is_instance_valid(mi):
			continue
		_cube_angles[i] += delta * base_omega * _cube_speeds[i]
		var ang := _cube_angles[i]
		var rad := _cube_radii[i] * lerpf(1.22, 1.0, fade_in)
		var bob := sin(_elapsed * (2.6 + _cube_speeds[i]) + float(i) * 1.35) * _cube_bob_amps[i]
		mi.position = Vector3(cos(ang) * rad, _cube_heights[i] + bob, sin(ang) * rad)
		mi.rotate_object_local(_cube_spin_axes[i], delta * (1.85 + _cube_speeds[i] * 0.85))
		var sc := _cube_sizes[i] * lerpf(0.25, 1.0, fade_in)
		mi.scale = Vector3.ONE * sc
		_cube_mats[i].set_shader_parameter(&"fade", fade_in)
		_cube_mats[i].set_shader_parameter(&"flash_boost", 0.0)

	if _floor_ring_mat != null:
		_floor_ring_mat.set_shader_parameter(&"progress", lerpf(0.35, 1.05, fade_in))
		_floor_ring_mat.set_shader_parameter(&"charge", u * 0.45)
		_floor_ring_mat.set_shader_parameter(&"fade", fade_in * 0.82)
	if is_instance_valid(_orbit_light):
		_orbit_light.light_energy = lerpf(1.2, 3.0, u)

	if u >= 1.0:
		_stage = Stage.PAUSE_GLINT
		_elapsed = 0.0


func _tick_pause_glint(delta: float) -> void:
	var dur := maxf(_data.seal_pause_duration, 0.08)
	var u := clampf(_elapsed / dur, 0.0, 1.0)
	# Vẫn giữ bám cứng quanh Player trong pha dừng lóe để Player chuẩn bị phản xạ Dash ở nhịp lùi lấy đà kế tiếp.
	_locked_pos = _sample_target_floor_pos(_locked_pos)
	global_position = _locked_pos

	var pop := 1.0 + sin(u * PI) * 0.22
	var flash := sin(u * PI) * 2.15 + u * 0.65
	for i: int in range(_cube_nodes.size()):
		var mi := _cube_nodes[i]
		if not is_instance_valid(mi):
			continue
		mi.rotate_object_local(_cube_spin_axes[i], delta * 0.55)
		mi.scale = Vector3.ONE * (_cube_sizes[i] * pop)
		_cube_mats[i].set_shader_parameter(&"flash_boost", flash)
		_cube_mats[i].set_shader_parameter(&"sparkle_strength", 2.65 + flash * 0.95)

	if _floor_ring_mat != null:
		_floor_ring_mat.set_shader_parameter(&"charge", lerpf(0.45, 0.88, u))
		_floor_ring_mat.set_shader_parameter(&"fade", 0.92)
	if is_instance_valid(_orbit_light):
		_orbit_light.light_energy = lerpf(3.0, 5.4, sin(u * PI))

	if u >= 1.0:
		# Chốt khóa tọa độ & lưu vị trí từng khối cube -> MỞ KHÓA bám vị trí cho cửa sổ lùi lấy đà (Player có thể Dash né!).
		_cube_pullback_starts.clear()
		for mi: MeshInstance3D in _cube_nodes:
			_cube_pullback_starts.append(mi.position if is_instance_valid(mi) else Vector3.UP)
		_stage = Stage.PULLBACK
		_elapsed = 0.0


func _tick_pullback(delta: float) -> void:
	var dur := maxf(_data.seal_pullback_duration, 0.06)
	var u := clampf(_elapsed / dur, 0.0, 1.0)
	var ease_out := 1.0 - pow(1.0 - u, 2.2)

	# KHÔNG cập nhật global_position nữa: mở khóa bám vị trí hoàn toàn!
	for i: int in range(_cube_nodes.size()):
		var mi := _cube_nodes[i]
		if not is_instance_valid(mi):
			continue
		var start_p := _cube_pullback_starts[i]
		var horiz := Vector3(start_p.x, 0.0, start_p.z)
		var out_p := Vector3(horiz.x * 1.38, start_p.y + 0.18, horiz.z * 1.38)
		mi.position = start_p.lerp(out_p, ease_out)
		mi.rotate_object_local(_cube_spin_axes[i], delta * 3.2)
		mi.scale = Vector3.ONE * (_cube_sizes[i] * lerpf(1.0, 1.08, ease_out))
		_cube_mats[i].set_shader_parameter(&"flash_boost", lerpf(0.85, 1.85, u))

	if _floor_ring_mat != null:
		_floor_ring_mat.set_shader_parameter(&"charge", lerpf(0.88, 1.0, u))
		_floor_ring_mat.set_shader_parameter(&"fade", 0.96)

	if u >= 1.0:
		_cube_pullback_starts.clear()
		for mi: MeshInstance3D in _cube_nodes:
			_cube_pullback_starts.append(mi.position if is_instance_valid(mi) else Vector3.UP)
		_stage = Stage.SNAP_SEAL
		_elapsed = 0.0


func _tick_snap_seal(delta: float) -> void:
	var dur := maxf(_data.seal_snap_duration, 0.05)
	var u := clampf(_elapsed / dur, 0.0, 1.0)
	var ease_in := pow(u, 2.15)

	var center_pt := Vector3(0.0, 1.05, 0.0)
	for i: int in range(_cube_nodes.size()):
		var mi := _cube_nodes[i]
		if not is_instance_valid(mi):
			continue
		var from_p := _cube_pullback_starts[i]
		mi.position = from_p.lerp(center_pt, ease_in)
		mi.rotate_object_local(_cube_spin_axes[i], delta * 6.5)
		mi.scale = Vector3.ONE * (_cube_sizes[i] * lerpf(1.08, 0.72, ease_in))
		_cube_mats[i].set_shader_parameter(&"flash_boost", lerpf(1.85, 2.8, ease_in))

	if u >= 1.0:
		_resolve_snap_collision()


func _resolve_snap_collision() -> void:
	if is_instance_valid(_orbit_root):
		_orbit_root.visible = false
	if is_instance_valid(_floor_ring):
		_floor_ring.visible = false
	if is_instance_valid(_orbit_sparkles):
		_orbit_sparkles.emitting = false

	# Kiểm tra xem Player còn nằm trong bán kính bắt phong ấn tại tâm đã chốt hay đã Dash né ra ngoài.
	var caught := false
	var target_player := _target as Player
	if is_instance_valid(target_player) and target_player.health != null and not target_player.health.is_dead():
		var flat_dist := Vector2(target_player.global_position.x - _locked_pos.x, target_player.global_position.z - _locked_pos.z).length()
		if flat_dist <= _capture_radius:
			caught = true
			_sealed_player = target_player

	if not caught:
		# Phương án 2.A: Player né thoát kịp -> 8 khối cube va chạm ở chỗ trống vỡ tan ngay, không đóng băng & không gọi Đại Kiếm!
		if is_instance_valid(_fx):
			_fx.spawn_shatter_burst(_locked_pos + Vector3.UP * 1.15, 28, 9.2, 1.05)
		ScreenShake.add_trauma(0.24)
		_stage = Stage.SHATTERED
		set_physics_process(false)
		snap_resolved.emit(false, _locked_pos)
		queue_free()
		return

	# Bắt trúng Player -> dựng Khối Cube Băng Phong Ấn pha lê trong suốt đúng ngay tọa độ Player & đóng băng đúng frame hiện tại!
	_locked_pos = Vector3(_sealed_player.global_position.x, _floor_y, _sealed_player.global_position.z)
	global_position = _locked_pos
	_build_sealed_prison_visuals()
	_sealed_player.begin_glacial_freeze(self, _sealed_player.global_position)

	if is_instance_valid(_fx):
		_fx.spawn_shatter_burst(_locked_pos + Vector3.UP * 1.10, 18, 7.6, 0.92)
	ScreenShake.add_trauma(0.32)
	if is_instance_valid(_orbit_light):
		_orbit_light.light_energy = 4.6
		_orbit_light.omni_range = 7.5

	_stage = Stage.SEALED
	_elapsed = 0.0
	snap_resolved.emit(true, _locked_pos)


func _tick_sealed(delta: float) -> void:
	if not is_instance_valid(_sealed_player) or (_sealed_player.health != null and _sealed_player.health.is_dead()):
		_shatter_prison(false, &"", false)
		return

	# Hiệu ứng rung trái-phải của Khối Cube Phong Ấn mỗi khi Player nhấn chuột trái.
	if _shake_time > 0.0:
		_shake_time = maxf(_shake_time - delta, 0.0)
		var t := _shake_time / maxf(_shake_duration, 0.01)
		var sway := sin(t * PI * 5.0) * t * 0.16
		if is_instance_valid(_prison_root):
			_prison_root.position = Vector3(sway, 0.0, sway * 0.35)
			_prison_root.rotation.z = sway * 0.32
	elif is_instance_valid(_prison_root):
		_prison_root.position = Vector3.ZERO
		_prison_root.rotation.z = 0.0

	if _prison_flash > 0.0:
		_prison_flash = maxf(_prison_flash - delta * 6.5, 0.0)
		if _prison_mat != null:
			_prison_mat.set_shader_parameter(&"flash_boost", _prison_flash)

	# Nhấp nháy liên tục icon nhấn chuột trái trên đầu Foxy (không hiện hướng dẫn khắc hệ Lửa).
	_prompt_blink_clock += delta
	_prompt_pop = maxf(_prompt_pop - delta * 7.0, 0.0)
	if is_instance_valid(_prompt_sprite):
		var pressed_frame := fmod(_prompt_blink_clock, 0.32) < 0.16
		_prompt_sprite.texture = _mouse_tex_press if pressed_frame else _mouse_tex_idle
		var bob := sin(_prompt_blink_clock * 5.2) * 0.08
		_prompt_sprite.position = Vector3(1.75, 2.15 + bob, 0.0)
		var ps := (1.08 if pressed_frame else 0.96) + _prompt_pop * 0.26
		_prompt_sprite.scale = Vector3.ONE * ps


func _shatter_prison(by_fire: bool, fire_kind: StringName, release_player: bool) -> void:
	_broken_by_fire = by_fire
	_fire_break_kind = fire_kind
	_disable_burnable()
	_stage = Stage.SHATTERED
	set_physics_process(false)

	var burst_pos := _locked_pos + Vector3.UP * 1.15
	if by_fire:
		# Vụ phá băng bằng Lửa cực nổi bật: làn hơi nước nóng trắng-cam cuộn bùng + mảng băng vỡ văng tỏa!
		if is_instance_valid(_fx):
			_fx.spawn_shatter_burst(burst_pos, 34, 11.4, 1.25)
			_fx.spawn_fire_break_steam(burst_pos)
			_fx.spawn_fire_break_steam(burst_pos + Vector3.UP * 0.65)
		_spawn_fire_melt_flare(burst_pos)
		ScreenShake.add_trauma(0.44)
		HitStop.stop(0.035)
	else:
		if is_instance_valid(_fx):
			_fx.spawn_shatter_burst(burst_pos, 32, 10.2, 1.12)
		ScreenShake.add_trauma(0.28)

	if is_instance_valid(_prison_root):
		_prison_root.visible = false
	if is_instance_valid(_prompt_sprite):
		_prompt_sprite.visible = false
	if is_instance_valid(_orbit_light):
		_orbit_light.light_energy = 0.0

	var p_ref := _sealed_player
	_sealed_player = null
	if release_player and is_instance_valid(p_ref) and p_ref.is_glacial_frozen():
		p_ref.release_glacial_freeze()

	prison_broken.emit(by_fire, fire_kind)


func _build_orbit_visuals() -> void:
	_orbit_root = Node3D.new()
	_orbit_root.name = &"OrbitIceCubesRoot"
	add_child(_orbit_root)

	_cube_nodes.clear()
	_cube_mats.clear()
	_cube_angles.clear()
	_cube_radii.clear()
	_cube_heights.clear()
	_cube_sizes.clear()
	_cube_speeds.clear()
	_cube_bob_amps.clear()
	_cube_spin_axes.clear()

	var rad_scale := _capture_radius / 2.35
	var seed_base := _rng.randf_range(0.0, 20.0)
	for i: int in range(CUBE_LAYOUT.size()):
		var spec: Dictionary = CUBE_LAYOUT[i]
		var ang := deg_to_rad(float(spec["angle_deg"]))
		var rad := 2.45 * float(spec["radius_mult"]) * rad_scale
		var h := float(spec["height"])
		var sz := float(spec["size"]) * clampf(rad_scale, 0.85, 1.38)
		var spd := float(spec["speed_mult"])
		var bob := float(spec["bob_amp"])

		var mat := ShaderMaterial.new()
		mat.shader = CUBE_SHADER
		mat.set_shader_parameter(&"base_alpha", 0.56)
		mat.set_shader_parameter(&"fresnel_power", 2.25)
		mat.set_shader_parameter(&"edge_bevel_glow", 1.28)
		mat.set_shader_parameter(&"sparkle_strength", 2.85)
		mat.set_shader_parameter(&"emission_strength", 0.78)
		mat.set_shader_parameter(&"fade", 0.0)
		mat.set_shader_parameter(&"seed", seed_base + float(i) * 3.7)

		var mi := MeshInstance3D.new()
		mi.name = StringName("IceCube_%d" % i)
		mi.mesh = _beveled_cube_mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(cos(ang) * rad, h, sin(ang) * rad)
		mi.rotation_degrees = Vector3(_rng.randf_range(-28.0, 28.0), float(spec["angle_deg"]), _rng.randf_range(-28.0, 28.0))
		mi.scale = Vector3.ONE * (sz * 0.25)
		_orbit_root.add_child(mi)

		_cube_nodes.append(mi)
		_cube_mats.append(mat)
		_cube_angles.append(ang)
		_cube_radii.append(rad)
		_cube_heights.append(h)
		_cube_sizes.append(sz)
		_cube_speeds.append(spd)
		_cube_bob_amps.append(bob)
		var ax := Vector3(_rng.randf_range(-0.6, 0.6), 1.0, _rng.randf_range(-0.6, 0.6)).normalized()
		_cube_spin_axes.append(ax)

	# Ấn khóa sàn báo chuẩn bán kính capture_radius.
	_floor_ring_mat = ShaderMaterial.new()
	_floor_ring_mat.shader = CIRCLE_SHADER
	_floor_ring_mat.set_shader_parameter(&"tier_mode", 3)
	_floor_ring_mat.set_shader_parameter(&"progress", 0.35)
	_floor_ring_mat.set_shader_parameter(&"charge", 0.0)
	_floor_ring_mat.set_shader_parameter(&"fade", 0.0)
	_floor_ring_mat.set_shader_parameter(&"intensity", 1.24)
	_floor_ring_mat.set_shader_parameter(&"seed", seed_base + 11.3)

	_floor_ring = MeshInstance3D.new()
	_floor_ring.name = &"SealOrbitFloorRing"
	var pm := PlaneMesh.new()
	pm.size = Vector2(_capture_radius * 2.18, _capture_radius * 2.18)
	_floor_ring.mesh = pm
	_floor_ring.material_override = _floor_ring_mat
	_floor_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_floor_ring.position = Vector3(0.0, 0.072, 0.0)
	add_child(_floor_ring)

	# Hạt sao tuyết kim cương lấp lánh vây quanh quỹ đạo 8 khối cube.
	_orbit_sparkles = CPUParticles3D.new()
	_orbit_sparkles.amount = 28
	_orbit_sparkles.lifetime = 0.72
	_orbit_sparkles.explosiveness = 0.0
	_orbit_sparkles.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_orbit_sparkles.emission_ring_radius = _capture_radius * 1.15
	_orbit_sparkles.emission_ring_inner_radius = _capture_radius * 0.55
	_orbit_sparkles.emission_ring_height = 2.6
	_orbit_sparkles.position = Vector3(0.0, 1.55, 0.0)
	_orbit_sparkles.direction = Vector3.UP
	_orbit_sparkles.spread = 55.0
	_orbit_sparkles.gravity = Vector3(0.0, 0.45, 0.0)
	_orbit_sparkles.initial_velocity_min = 0.35
	_orbit_sparkles.initial_velocity_max = 1.25
	var sp_mesh := QuadMesh.new()
	sp_mesh.size = Vector2(0.18, 0.18)
	sp_mesh.material = JarlIceFx.get_snow_material()
	_orbit_sparkles.mesh = sp_mesh
	_orbit_sparkles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_orbit_sparkles)

	_orbit_light = OmniLight3D.new()
	_orbit_light.light_color = Color(0.24, 0.84, 1.0)
	_orbit_light.omni_range = _capture_radius * 2.8
	_orbit_light.light_energy = 1.4
	_orbit_light.shadow_enabled = false
	_orbit_light.position = Vector3(0.0, 1.45, 0.0)
	add_child(_orbit_light)


func _build_sealed_prison_visuals() -> void:
	_prison_root = Node3D.new()
	_prison_root.name = &"CrystalCubePrisonRoot"
	add_child(_prison_root)

	# Khối Cube Băng Phong Ấn pha lê trong suốt (base_alpha thấp ở tâm để thấy rõ Foxy bị đóng băng đúng frame bên trong!).
	_prison_mat = ShaderMaterial.new()
	_prison_mat.shader = CUBE_SHADER
	_prison_mat.set_shader_parameter(&"base_alpha", 0.34)
	_prison_mat.set_shader_parameter(&"fresnel_power", 2.05)
	_prison_mat.set_shader_parameter(&"edge_bevel_glow", 1.38)
	_prison_mat.set_shader_parameter(&"sparkle_strength", 3.25)
	_prison_mat.set_shader_parameter(&"emission_strength", 0.72)
	_prison_mat.set_shader_parameter(&"crack_intensity", 0.0)
	_prison_mat.set_shader_parameter(&"crack_heat", 0.0)
	_prison_mat.set_shader_parameter(&"fade", 1.0)
	_prison_mat.set_shader_parameter(&"seed", _rng.randf_range(0.0, 16.0))

	_prison_cube = MeshInstance3D.new()
	_prison_cube.name = &"MainIceCubePrison"
	_prison_cube.mesh = _beveled_cube_mesh
	_prison_cube.material_override = _prison_mat
	_prison_cube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_prison_cube.position = Vector3(0.0, 1.02, 0.0)
	_prison_cube.rotation_degrees = Vector3(0.0, 22.0, 0.0)
	_prison_cube.scale = Vector3(1.52, 2.04, 1.52)
	_prison_root.add_child(_prison_cube)

	# 4 khối cube tinh thể vệ tinh ghim nghiêng quanh chân & góc khối băng chính tạo khối hình pha lê sắc sảo.
	_prison_accents.clear()
	var accent_specs: Array[Dictionary] = [
		{"pos": Vector3(0.76, 0.42, 0.56), "scale": Vector3(0.54, 0.76, 0.54), "rot": Vector3(16.0, 35.0, -18.0)},
		{"pos": Vector3(-0.78, 0.48, 0.46), "scale": Vector3(0.58, 0.84, 0.52), "rot": Vector3(-14.0, -28.0, 20.0)},
		{"pos": Vector3(0.62, 0.36, -0.74), "scale": Vector3(0.52, 0.70, 0.56), "rot": Vector3(-18.0, 52.0, -12.0)},
		{"pos": Vector3(-0.56, 1.56, -0.58), "scale": Vector3(0.42, 0.48, 0.42), "rot": Vector3(24.0, 18.0, 26.0)},
	]
	for spec: Dictionary in accent_specs:
		var acc := MeshInstance3D.new()
		acc.mesh = _beveled_cube_mesh
		acc.material_override = _prison_mat
		acc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		acc.position = spec["pos"]
		acc.scale = spec["scale"]
		acc.rotation_degrees = spec["rot"]
		_prison_root.add_child(acc)
		_prison_accents.append(acc)

	# Icon chuột nhấn chuột trái nhấp nháy billboard rõ nét trên đầu khối băng (tuyệt đối không hiện hướng dẫn khắc hệ Lửa!).
	_prompt_sprite = Sprite3D.new()
	_prompt_sprite.name = &"LeftClickMousePrompt"
	_prompt_sprite.texture = _mouse_tex_idle
	_prompt_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt_sprite.no_depth_test = true
	_prompt_sprite.render_priority = 12
	_prompt_sprite.pixel_size = 0.0150
	_prompt_sprite.position = Vector3(1.75, 2.15, 0.0)
	_prompt_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_prompt_sprite)

	# BurnableComponent riêng (owner = self, KHÔNG thuộc Player) để FireRain rơi trúng vị trí Player tự động châm lửa phá băng!
	_burnable = BurnableComponent.new()
	_burnable.name = &"IcePrisonBurnable"
	_burnable.collision_layer = BURNABLE_LAYER_BIT
	_burnable.collision_mask = 0
	var b_data := BurnData.new()
	b_data.duration = 1.0
	b_data.tick_interval = 1.0
	b_data.tick_damage = 0
	b_data.immune = false
	_burnable.data = b_data
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.3, 2.6, 2.3)
	cs.shape = box
	cs.position = Vector3(0.0, 1.25, 0.0)
	_burnable.add_child(cs)
	add_child(_burnable)
	_burnable.owner = self
	_burnable.ignited.connect(_on_prison_ignited)


func _on_prison_ignited() -> void:
	if _stage != Stage.SEALED:
		return
	var src: Node = _burnable.get_source() if is_instance_valid(_burnable) else null
	break_by_fire(&"fire_rain", src)


func _disable_burnable() -> void:
	if is_instance_valid(_burnable):
		_burnable.set_enabled(false)


func _spawn_fire_melt_flare(pos: Vector3) -> void:
	var host: Node = get_parent() if get_parent() != null else self
	var ring := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(5.4, 5.4)
	ring.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(1.0, 0.56, 0.14, 0.85)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.45, 0.08)
	mat.emission_energy_multiplier = 2.6
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(ring)
	ring.global_position = Vector3(pos.x, _floor_y + 0.12, pos.z)
	ring.scale = Vector3.ONE * 0.25
	var tw := ring.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3.ONE * 1.35, 0.28).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.30)
	tw.chain().tween_callback(ring.queue_free)


func _sample_target_floor_pos(fallback: Vector3) -> Vector3:
	if is_instance_valid(_target):
		return Vector3(_target.global_position.x, _floor_y, _target.global_position.z)
	return Vector3(fallback.x, _floor_y, fallback.z)


static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / maxf(edge1 - edge0, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func _ensure_shared_assets() -> void:
	if _beveled_cube_mesh == null:
		_beveled_cube_mesh = _build_beveled_cube_mesh(0.5, 0.085)
	if _mouse_tex_idle == null:
		_mouse_tex_idle = _build_mouse_prompt_texture(false)
	if _mouse_tex_press == null:
		_mouse_tex_press = _build_mouse_prompt_texture(true)


## Dựng khối lập phương vát cạnh pha lê chuẩn (mọi pháp tuyến hướng ra ngoài, bắt sáng Fresnel sắc trên 12 cạnh vát).
static func _build_beveled_cube_mesh(half_s: float, bevel: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := half_s
	var b := half_s - bevel

	# 6 mặt chính phẳng (thu vào trong độ rộng bevel).
	var face_normals: Array[Vector3] = [
		Vector3(1, 0, 0), Vector3(-1, 0, 0),
		Vector3(0, 1, 0), Vector3(0, -1, 0),
		Vector3(0, 0, 1), Vector3(0, 0, -1),
	]
	for n: Vector3 in face_normals:
		var u := Vector3(0, 1, 0) if absf(n.y) < 0.5 else Vector3(1, 0, 0)
		var v := n.cross(u).normalized()
		u = v.cross(n).normalized()
		var c := n * a
		_add_outward_quad(st, c - u * b - v * b, c + u * b - v * b, c + u * b + v * b, c - u * b + v * b, n)

	# 12 dải vát cạnh nối giữa từng cặp mặt kề nhau.
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			# 4 cạnh dọc trục Z
			var n_z := Vector3(sx, sy, 0.0).normalized()
			_add_outward_quad(st,
				Vector3(sx * a, sy * b, -b), Vector3(sx * b, sy * a, -b),
				Vector3(sx * b, sy * a, b), Vector3(sx * a, sy * b, b), n_z)
			# 4 cạnh dọc trục Y
			var n_y := Vector3(sx, 0.0, sy).normalized()
			_add_outward_quad(st,
				Vector3(sx * a, -b, sy * b), Vector3(sx * b, -b, sy * a),
				Vector3(sx * b, b, sy * a), Vector3(sx * a, b, sy * b), n_y)
			# 4 cạnh dọc trục X
			var n_x := Vector3(0.0, sx, sy).normalized()
			_add_outward_quad(st,
				Vector3(-b, sx * a, sy * b), Vector3(-b, sx * b, sy * a),
				Vector3(b, sx * b, sy * a), Vector3(b, sx * a, sy * b), n_x)

	# 8 góc vát tam giác.
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var n_c := Vector3(sx, sy, sz).normalized()
				var p1 := Vector3(sx * a, sy * b, sz * b)
				var p2 := Vector3(sx * b, sy * a, sz * b)
				var p3 := Vector3(sx * b, sy * b, sz * a)
				_add_outward_tri(st, p1, p2, p3, n_c)

	return st.commit()


static func _add_outward_tri(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, outward: Vector3) -> void:
	# Godot Front-Face là CW nhìn từ ngoài: cross(p1 - p0, p2 - p0) hướng VÀO TRONG khi CW, nhưng SurfaceTool dùng chuẩn
	# cross(p2 - p0, p1 - p0) hướng RA NGOÀI. Kiểm tra bằng tích vô hướng để đảm bảo 100% mặt ngoài hướng đúng outward!
	var n := (p2 - p0).cross(p1 - p0)
	st.set_normal(outward)
	if n.dot(outward) >= 0.0:
		st.add_vertex(p0); st.add_vertex(p1); st.add_vertex(p2)
	else:
		st.add_vertex(p0); st.add_vertex(p2); st.add_vertex(p1)


static func _add_outward_quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, outward: Vector3) -> void:
	_add_outward_tri(st, p0, p1, p2, outward)
	_add_outward_tri(st, p0, p2, p3, outward)


## Tự vẽ icon chuột nhấn chuột trái cực nét (128x128, viền trắng sáng + nút chuột trái phát sáng cyan nhấp nháy).
static func _build_mouse_prompt_texture(left_pressed: bool) -> ImageTexture:
	const SIZE := 128
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var cx := 64.0
	var cy := 68.0
	var rx := 28.0
	var ry := 40.0

	for y: int in range(SIZE):
		for x: int in range(SIZE):
			var fx := float(x) + 0.5
			var fy := float(y) + 0.5
			var dx := (fx - cx) / rx
			var dy := (fy - cy) / ry
			# Dáng thân chuột bo tròn (superellipse bậc 2.6 cho đầu/đáy mềm mại).
			var dist := pow(pow(absf(dx), 2.5) + pow(absf(dy), 2.5), 1.0 / 2.5)
			var col := Color(0.0, 0.0, 0.0, 0.0)

			# Huy hiệu nền tròn lam đậm giúp icon chuột nổi bật cực nét trước mọi nền băng/pháp trận ở camera 38m.
			var badge_r := sqrt((fx - cx) * (fx - cx) + (fy - 64.0) * (fy - 64.0)) / 56.0
			if badge_r <= 1.0:
				var bg_a := (1.0 - _smoothstep(0.86, 1.0, badge_r)) * 0.78
				col = Color(0.015, 0.07, 0.22, bg_a)
				if badge_r >= 0.88 and badge_r <= 0.96:
					col = Color(0.32, 0.88, 1.0, 0.88) if left_pressed else Color(0.18, 0.56, 0.92, 0.65)

			if dist <= 1.04:
				# Viền ngoài thân chuột trắng tuyết sắc nét.
				if dist >= 0.87:
					col = Color(0.95, 0.99, 1.0, 0.98)
				else:
					var is_top_half := fy < (cy - 4.0)
					var is_left_btn := is_top_half and fx < (cx - 2.5)
					var is_center_line := is_top_half and absf(fx - cx) <= 2.5
					var is_horiz_div := absf(fy - (cy - 4.0)) <= 2.4
					if is_center_line or is_horiz_div:
						col = Color(0.86, 0.97, 1.0, 0.95)
					elif is_left_btn:
						col = Color(0.18, 0.96, 1.0, 1.0) if left_pressed else Color(0.14, 0.56, 0.92, 0.92)
					else:
						col = Color(0.10, 0.22, 0.44, 0.88)

				# Con lăn giữa (scroll wheel).
				if absf(fx - cx) <= 4.2 and fy >= (cy - 28.0) and fy <= (cy - 10.0):
					col = Color(0.94, 0.99, 1.0, 1.0)

			# Tia sóng nhấn chuột bung ở góc trên trái nút chuột trái lúc trạng thái đang nhấn!
			if left_pressed:
				var bx := fx - (cx - 17.0)
				var by := fy - (cy - 26.0)
				var br := sqrt(bx * bx + by * by)
				var bang := atan2(by, bx)
				if bang < -1.15 and bang > -2.95 and absf(br - 21.0) <= 3.0:
					col = Color(0.75, 0.99, 1.0, 0.96)
				elif bang < -1.25 and bang > -2.85 and absf(br - 31.0) <= 2.4:
					col = Color(0.32, 0.92, 1.0, 0.78)

			if col.a > 0.005:
				img.set_pixel(x, y, col)

	return ImageTexture.create_from_image(img)
