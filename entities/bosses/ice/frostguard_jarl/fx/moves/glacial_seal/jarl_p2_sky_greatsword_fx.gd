class_name JarlP2SkyGreatswordFx
extends Node3D
## Pháp Trận Bắc Âu 3 Tầng Cực Lớn trên đỉnh đầu + Đại Kiếm Băng Khổng Lồ từ từ lộ mũi trồi xuống
## rồi cắm phập thẳng vào ĐÚNG 1 điểm duy nhất (gây sát thương đơn điểm, HitStop, ScreenShake, nổ băng & sóng âm),
## sau đó Đại Kiếm & Pháp Trận tan biến gọn trước khi Frostguard Jarl tái kết tinh xuất hiện lại.

signal impacted(hit_player: bool)
signal finished

const CIRCLE_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/glacial_seal/jarl_p2_magic_circle.gdshader")
const ICE_WEAPON_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/shaders/ice_crystal_weapon.gdshader")
const GIANT_SWORD_SCENE := preload("res://assets/models/bosses/ice/weapons/ice_dagger_giant.glb")
const PRISON_FX_SCRIPT := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/glacial_seal/jarl_p2_seal_prison_fx.gd")

const DEFAULT_PORTAL_HEIGHT: float = 8.4
const DEFAULT_SWORD_SCALE := Vector3(3.75, 5.15, 3.75)
# Trong ice_dagger_giant.glb (lật 180° chỉ mũi xuống -Y): mũi kiếm tại local_y ≈ +1.48.
const SWORD_TIP_LOCAL_Y: float = 1.48

enum Stage { IDLE, EMERGE, PLUNGE, LINGER, DONE }

var _boss: Enemy
var _fx: JarlIceFx
var _data: FrostguardJarlPhase2Data
var _prison: PRISON_FX_SCRIPT

var _stage: Stage = Stage.IDLE
var _elapsed: float = 0.0
var _impact_pos: Vector3 = Vector3.ZERO
var _impact_radius: float = 3.1
var _portal_height: float = DEFAULT_PORTAL_HEIGHT
var _sword_scale: Vector3 = DEFAULT_SWORD_SCALE
var _did_impact: bool = false
var _hit_player: bool = false

var _portal_root: Node3D
var _tier_outer: MeshInstance3D
var _tier_mid: MeshInstance3D
var _tier_core: MeshInstance3D
var _tier_mats: Array[ShaderMaterial] = []
var _ground_sigil: MeshInstance3D
var _ground_sigil_mat: ShaderMaterial

var _sword_pivot: Node3D
var _sword_mats: Array[ShaderMaterial] = []
var _impact_spikes_root: Node3D
var _impact_spike_nodes: Array[MeshInstance3D] = []
var _impact_spike_scales: Array[Vector3] = []
var _impact_shock: MeshInstance3D
var _impact_shock_mat: ShaderMaterial
var _sky_light: OmniLight3D

var _sphere := SphereShape3D.new()
var _shape_query := PhysicsShapeQueryParameters3D.new()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	set_physics_process(false)


## Khởi chạy Pháp Trận 3 tầng trên không + Đại Kiếm Băng trồi xuống ngay tại vị trí bị phong ấn.
func launch(
	boss: Enemy,
	fx: JarlIceFx,
	data: FrostguardJarlPhase2Data,
	impact_floor_pos: Vector3,
	prison: PRISON_FX_SCRIPT
) -> void:
	_boss = boss
	_fx = fx
	_data = data if data != null else FrostguardJarlPhase2Data.new()
	_prison = prison
	_impact_pos = impact_floor_pos
	_impact_radius = maxf(_data.seal_sword_impact_radius, 1.0)
	_portal_height = clampf(_data.seal_sword_drop_height, 3.0, 32.0)
	_sword_scale = Vector3(
		maxf(_data.seal_sword_scale.x, 0.2),
		maxf(_data.seal_sword_scale.y, 0.2),
		maxf(_data.seal_sword_scale.z, 0.2)
	)
	_did_impact = false
	_hit_player = false
	_rng.randomize()

	global_position = _impact_pos
	_shape_query.shape = _sphere
	_shape_query.collision_mask = JarlIceFx.LAYER_PLAYER_HURTBOX
	_shape_query.collide_with_areas = true
	_shape_query.collide_with_bodies = false

	_build_magic_circle_and_sword()
	_elapsed = 0.0
	_stage = Stage.EMERGE
	set_physics_process(true)


func get_stage_name() -> StringName:
	match _stage:
		Stage.EMERGE:
			return &"EMERGE"
		Stage.PLUNGE:
			return &"PLUNGE"
		Stage.LINGER:
			return &"LINGER"
		Stage.DONE:
			return &"DONE"
		_:
			return &"IDLE"


func did_impact() -> bool:
	return _did_impact


func did_hit_player() -> bool:
	return _hit_player


func get_portal_height() -> float:
	return _portal_height


func get_applied_sword_scale() -> Vector3:
	return _sword_scale


func get_sword_tip_world_y() -> float:
	if is_instance_valid(_sword_pivot):
		return _sword_pivot.global_position.y - SWORD_TIP_LOCAL_Y * _sword_scale.y
	return _impact_pos.y


func force_cancel() -> void:
	_stage = Stage.DONE
	set_physics_process(false)
	queue_free()


func _physics_process(delta: float) -> void:
	if _stage == Stage.IDLE or _stage == Stage.DONE:
		set_physics_process(false)
		return
	_elapsed += delta

	match _stage:
		Stage.EMERGE:
			_tick_emerge(delta)
		Stage.PLUNGE:
			_tick_plunge(delta)
		Stage.LINGER:
			_tick_linger(delta)


func _tick_emerge(delta: float) -> void:
	var dur := maxf(_data.seal_sword_emerge_duration, 0.35)
	var u := clampf(_elapsed / dur, 0.0, 1.0)
	var open_u := _smoothstep(0.0, 0.22, u)
	var ease_descend := 1.0 - pow(1.0 - clampf((u - 0.08) / 0.92, 0.0, 1.0), 1.65)

	# 3 tầng Pháp Trận Bắc Âu trên đỉnh đầu mở rộng & xoay ngược chiều nhau cực hoành tráng.
	if is_instance_valid(_tier_outer):
		_tier_outer.rotation.y += delta * lerpf(0.45, 1.25, u)
	if is_instance_valid(_tier_mid):
		_tier_mid.rotation.y -= delta * lerpf(0.75, 2.05, u)
	if is_instance_valid(_tier_core):
		_tier_core.rotation.y += delta * lerpf(1.40, 3.60, u)

	for m: ShaderMaterial in _tier_mats:
		m.set_shader_parameter(&"progress", lerpf(0.05, 1.15, open_u))
		m.set_shader_parameter(&"charge", u)
		m.set_shader_parameter(&"fade", open_u)

	if _ground_sigil_mat != null:
		_ground_sigil_mat.set_shader_parameter(&"progress", lerpf(0.15, 1.10, open_u))
		_ground_sigil_mat.set_shader_parameter(&"charge", u)
		_ground_sigil_mat.set_shader_parameter(&"fade", open_u * 0.92)

	# Đại Kiếm Băng từ từ lộ mũi trồi thẳng xuống qua mặt phẳng cổng Pháp Trận (world_clip_max_y = portal_world_y)!
	var tip_len := _get_tip_length()
	var portal_world_y := _impact_pos.y + _portal_height
	var start_y := _portal_height + tip_len + 0.30
	var poised_y := _get_poised_pivot_y()
	if is_instance_valid(_sword_pivot):
		_sword_pivot.position.y = lerpf(start_y, poised_y, ease_descend)
		# Rung nhẹ uy áp ở 15% cuối ngay trước khi bổ phập xuống.
		if u > 0.84:
			var trem := (u - 0.84) / 0.16
			_sword_pivot.position.x = sin(_elapsed * 55.0) * 0.08 * trem
			_sword_pivot.position.z = cos(_elapsed * 48.0) * 0.08 * trem
		else:
			_sword_pivot.position.x = 0.0
			_sword_pivot.position.z = 0.0
	for sm: ShaderMaterial in _sword_mats:
		sm.set_shader_parameter(&"world_clip_max_y", portal_world_y)
		sm.set_shader_parameter(&"glow_boost", lerpf(0.35, 1.45, u))

	if is_instance_valid(_sky_light):
		_sky_light.light_energy = lerpf(2.2, 6.2, u)

	if u >= 1.0:
		# Mở cắt cổng để toàn thân cán + chắn tay Đại Kiếm hiện nguyên vẹn trong cú lao cắm phập!
		for sm: ShaderMaterial in _sword_mats:
			sm.set_shader_parameter(&"world_clip_max_y", 9999.0)
			sm.set_shader_parameter(&"glow_boost", 1.85)
		_stage = Stage.PLUNGE
		_elapsed = 0.0


func _tick_plunge(delta: float) -> void:
	var dur := maxf(_data.seal_sword_plunge_duration, 0.06)
	var u := clampf(_elapsed / dur, 0.0, 1.0)
	var accel_u := pow(u, 2.2)

	if is_instance_valid(_tier_outer):
		_tier_outer.rotation.y += delta * 2.2
	if is_instance_valid(_tier_mid):
		_tier_mid.rotation.y -= delta * 3.4

	var poised_y := _get_poised_pivot_y()
	var embedded_y := _get_embedded_pivot_y()
	if is_instance_valid(_sword_pivot):
		_sword_pivot.position.x = 0.0
		_sword_pivot.position.z = 0.0
		_sword_pivot.position.y = lerpf(poised_y, embedded_y, accel_u)
	# Dịu dần Pháp Trận trên cao trong lúc kiếm lao xuống để khi kiếm cắm đất toàn thân Đại Kiếm nổi khối 100% không bị che.
	for m: ShaderMaterial in _tier_mats:
		m.set_shader_parameter(&"fade", lerpf(1.0, 0.38, accel_u))

	if u >= 1.0:
		_trigger_impact()


func _trigger_impact() -> void:
	_did_impact = true

	# Nếu khối băng phong ấn vẫn còn (Player chưa kịp phá) -> vỡ tung khối băng & mở khóa Frozen trước khi đánh!
	if is_instance_valid(_prison) and _prison.is_actively_sealing():
		_prison.shatter_by_sky_sword()

	# Gây sát thương đơn điểm trong bán kính seal_sword_impact_radius (theo chuẩn HurtboxComponent Player = 1 máu).
	if get_world_3d() != null:
		var space := get_world_3d().direct_space_state
		_sphere.radius = _impact_radius
		_shape_query.transform = Transform3D(Basis.IDENTITY, _impact_pos + Vector3.UP * 1.15)
		for hit: Dictionary in space.intersect_shape(_shape_query, 6):
			var hb := hit["collider"] as HurtboxComponent
			if hb != null and hb.owner is Player:
				_hit_player = true
				var p_node := hb.owner as Node3D
				var push_dir := (p_node.global_position - _impact_pos).slide(Vector3.UP)
				if push_dir.length_squared() < 0.01:
					push_dir = Vector3.BACK
				else:
					push_dir = push_dir.normalized()
				var src: Node = _boss if is_instance_valid(_boss) else null
				var info := DamageInfo.new(_data.seal_sword_damage, DamageInfo.Type.ICE, push_dir * _data.seal_sword_knockback, src)
				info.direction = push_dir
				hb.receive_hit(info)
				break

	# Vụ nổ băng + 14 gai tinh thể + sóng âm + HitStop + ScreenShake cực mạnh (kể cả khi Player đã thoát né ra ngoài!).
	_build_impact_burst_visuals()
	if is_instance_valid(_fx):
		_fx.spawn_shatter_burst(_impact_pos + Vector3.UP * 1.25, 42, 12.8, 1.38)
	var host: Node = get_parent() if get_parent() != null else self
	JarlSlashAftermath.spawn_shockwave_v2(host, _impact_pos + Vector3.UP * 0.11, 0.55, _impact_radius * 2.75, 0.48, Vector3.UP)
	if _data.seal_sword_hitstop > 0.005:
		HitStop.stop(_data.seal_sword_hitstop)
	if _data.seal_sword_screen_shake > 0.01:
		ScreenShake.add_trauma(_data.seal_sword_screen_shake)
	if is_instance_valid(_sky_light):
		_sky_light.position = Vector3(0.0, 2.2, 0.0)
		_sky_light.omni_range = _impact_radius * 5.2
		_sky_light.light_energy = 9.5

	_stage = Stage.LINGER
	_elapsed = 0.0
	impacted.emit(_hit_player)


func _tick_linger(_delta: float) -> void:
	var dur := maxf(_data.seal_sword_linger_duration, 0.25)
	var u := clampf(_elapsed / dur, 0.0, 1.0)

	# 14 gai tinh thể trồi nhanh trong 0.10s đầu sau khi kiếm cắm đất!
	var sp_u := clampf(_elapsed / 0.10, 0.0, 1.0)
	var grow := 1.0 - pow(1.0 - sp_u, 3.0)
	var shrink := 1.0 - _smoothstep(0.68, 1.0, u)
	for i: int in range(_impact_spike_nodes.size()):
		var mi := _impact_spike_nodes[i]
		if is_instance_valid(mi):
			var ts := _impact_spike_scales[i]
			mi.scale = Vector3(ts.x * grow * maxf(shrink, 0.02), ts.y * grow * maxf(shrink, 0.02), ts.z * grow * maxf(shrink, 0.02))

	# Sóng áp suất mở rộng trên mặt đất.
	if is_instance_valid(_impact_shock) and _impact_shock_mat != null:
		var su := clampf(_elapsed / 0.38, 0.0, 1.0)
		_impact_shock_mat.set_shader_parameter(&"charge", su)
		_impact_shock_mat.set_shader_parameter(&"fade", 1.0 - _smoothstep(0.25, 1.0, su))
		_impact_shock.scale = Vector3.ONE * lerpf(0.35, 1.65, 1.0 - pow(1.0 - su, 2.5))

	# Pháp Trận 3 tầng trên không tan nhanh nhường trọn khung hình cho Đại Kiếm cắm phập trên mặt đất!
	var circle_fade := (1.0 - _smoothstep(0.0, 0.42, u)) * 0.38
	for m: ShaderMaterial in _tier_mats:
		m.set_shader_parameter(&"dissolve", _smoothstep(0.0, 0.45, u))
		m.set_shader_parameter(&"fade", circle_fade)
	if _ground_sigil_mat != null:
		_ground_sigil_mat.set_shader_parameter(&"dissolve", _smoothstep(0.15, 0.90, u))
		_ground_sigil_mat.set_shader_parameter(&"fade", 1.0 - _smoothstep(0.35, 0.95, u))

	# Đại Kiếm Băng rạn sáng rồi tan biến mượt từ trên xuống dưới trước khi biến mất hoàn toàn!
	var crack_u := _smoothstep(0.32, 0.72, u)
	var dissolve_u := 1.0 - _smoothstep(0.55, 1.0, u)
	for sm: ShaderMaterial in _sword_mats:
		sm.set_shader_parameter(&"crack_intensity", crack_u)
		sm.set_shader_parameter(&"glow_boost", lerpf(1.4, 2.6, crack_u))
		sm.set_shader_parameter(&"conjure_progress", dissolve_u)

	if is_instance_valid(_sky_light):
		_sky_light.light_energy = lerpf(9.5, 0.0, u)

	if u >= 1.0:
		if is_instance_valid(_fx):
			_fx.spawn_shatter_burst(_impact_pos + Vector3.UP * 2.4, 20, 8.2, 1.0)
		_stage = Stage.DONE
		set_physics_process(false)
		finished.emit()
		queue_free()


func _build_magic_circle_and_sword() -> void:
	var seed_v := _rng.randf_range(0.0, 20.0)
	_portal_root = Node3D.new()
	_portal_root.name = &"NordicMagicCircle3Tier"
	_portal_root.position = Vector3(0.0, _portal_height, 0.0)
	add_child(_portal_root)
	_tier_mats.clear()

	# Tầng 1 (Ngoài cùng): Vòng cổ tự Bắc Âu 9.2m (nằm gọn 100% trong khung hình 16:9 ở camera 38m, không cắt đỉnh màn hình).
	var m_out := _make_circle_mat(0, seed_v + 1.1, 1.32)
	_tier_outer = _make_circle_plane(&"MagicTierOuter", 9.2, 0.0, m_out)
	_portal_root.add_child(_tier_outer)
	_tier_mats.append(m_out)

	# Tầng 2 (Giữa): Ngôi sao 8 cánh xoay ngược chiều 6.5m lơ lửng lệch độ cao tạo chiều sâu 3D.
	var m_mid := _make_circle_mat(1, seed_v + 4.7, 1.38)
	_tier_mid = _make_circle_plane(&"MagicTierMiddle", 6.5, -0.45, m_mid)
	_portal_root.add_child(_tier_mid)
	_tier_mats.append(m_mid)

	# Tầng 3 (Lõi cổng): Cổng không gian tinh vân 4.0m nơi mũi Đại Kiếm xuyên qua.
	var m_core := _make_circle_mat(2, seed_v + 9.2, 1.46)
	_tier_core = _make_circle_plane(&"MagicTierCorePortal", 4.0, -0.85, m_core)
	_portal_root.add_child(_tier_core)
	_tier_mats.append(m_core)

	# Ấn mục tiêu đơn điểm trên mặt sàn khớp chính xác bán kính seal_sword_impact_radius.
	_ground_sigil_mat = _make_circle_mat(3, seed_v + 14.4, 1.38)
	_ground_sigil = _make_circle_plane(&"SinglePointGroundSigil", _impact_radius * 2.15, 0.085, _ground_sigil_mat)
	add_child(_ground_sigil)

	# Đại Kiếm Băng Khổng Lồ (dùng ice_dagger_giant.glb lật 180° hướng mũi thẳng xuống đất).
	_sword_pivot = Node3D.new()
	_sword_pivot.name = &"ColossalSkyGreatsword"
	_sword_pivot.position = Vector3(0.0, _portal_height + _get_tip_length() + 0.30, 0.0)
	add_child(_sword_pivot)

	var sword_inst := GIANT_SWORD_SCENE.instantiate() as Node3D
	sword_inst.rotation_degrees = Vector3(0.0, 22.0, 180.0)
	sword_inst.scale = _sword_scale
	_sword_pivot.add_child(sword_inst)

	_sword_mats.clear()
	for node: Node in sword_inst.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null:
			continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sm := ShaderMaterial.new()
		sm.shader = ICE_WEAPON_SHADER
		sm.set_shader_parameter(&"deep_color", Color(0.010, 0.08, 0.48, 1.0))
		sm.set_shader_parameter(&"core_color", Color(0.06, 0.56, 1.0, 1.0))
		sm.set_shader_parameter(&"edge_color", Color(0.92, 0.99, 1.0, 1.0))
		sm.set_shader_parameter(&"vertex_color_weight", 0.28)
		sm.set_shader_parameter(&"fresnel_power", 2.25)
		sm.set_shader_parameter(&"fresnel_strength", 1.85)
		sm.set_shader_parameter(&"emission_strength", 0.72)
		sm.set_shader_parameter(&"glow_boost", 0.48)
		sm.set_shader_parameter(&"sparkle_strength", 2.10)
		sm.set_shader_parameter(&"aura_pulse", 0.42)
		sm.set_shader_parameter(&"conjure_min_y", -0.68)
		sm.set_shader_parameter(&"conjure_max_y", 1.68)
		sm.set_shader_parameter(&"conjure_progress", 1.0)
		sm.set_shader_parameter(&"world_clip_max_y", _impact_pos.y + _portal_height)
		mi.material_override = sm
		_sword_mats.append(sm)

	_sky_light = OmniLight3D.new()
	_sky_light.light_color = Color(0.22, 0.84, 1.0)
	_sky_light.omni_range = maxf(16.0, _portal_height * 1.9)
	_sky_light.light_energy = 2.4
	_sky_light.shadow_enabled = false
	_sky_light.position = Vector3(0.0, maxf(_portal_height - 1.5, 1.5), 0.0)
	add_child(_sky_light)


func _get_tip_length() -> float:
	return SWORD_TIP_LOCAL_Y * _sword_scale.y


## Tự kẹp quãng trồi mũi kiếm dưới Pháp Trận theo drop_height để độ cao thấp vẫn giữ mũi cách sàn an toàn (>= 2.35m).
func _get_poised_pivot_y() -> float:
	var tip_len := _get_tip_length()
	var max_protrude := maxf(_portal_height - 2.35, 0.65)
	var protrude := clampf(_portal_height * 0.52, 0.65, max_protrude)
	return _portal_height + tip_len - protrude


## Độ cắm sâu tỉ lệ theo chiều dài lưỡi kiếm để kiếm ngắn không chìm mất cán và kiếm dài vẫn cắm gọn chắc chắn.
func _get_embedded_pivot_y() -> float:
	var tip_len := _get_tip_length()
	var embed_depth := clampf(tip_len * 0.16, 0.45, minf(1.55, tip_len * 0.35))
	return tip_len - embed_depth


func _build_impact_burst_visuals() -> void:
	_impact_spikes_root = Node3D.new()
	_impact_spikes_root.name = &"SkySwordImpactSpikes"
	add_child(_impact_spikes_root)
	_impact_spike_nodes.clear()
	_impact_spike_scales.clear()

	var crys_mesh := JarlIceFx.get_crystal_mesh()
	var crys_mat := JarlIceFx.get_crystal_material()
	const SPIKE_COUNT := 14
	for i: int in range(SPIKE_COUNT):
		var ang := float(i) * (TAU / float(SPIKE_COUNT)) + _rng.randf_range(-0.14, 0.14)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var is_outer := (i % 2 == 0)
		var dist := _impact_radius * (0.86 if is_outer else 0.48)
		var h_val := (3.15 if not is_outer else 2.15) * clampf(_impact_radius / 3.1, 0.80, 1.45)
		var r_val := (0.50 if not is_outer else 0.36) * clampf(_impact_radius / 3.1, 0.85, 1.35)
		var tilt_deg := 26.0 if not is_outer else 38.0
		var axis := Vector3(dir.x * sin(deg_to_rad(tilt_deg)), cos(deg_to_rad(tilt_deg)), dir.z * sin(deg_to_rad(tilt_deg))).normalized()
		var up_ref := Vector3.UP if absf(axis.y) < 0.92 else Vector3.FORWARD
		var bx := up_ref.cross(axis).normalized()
		var bz := axis.cross(bx).normalized()

		var mi := MeshInstance3D.new()
		mi.mesh = crys_mesh
		mi.material_override = crys_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = dir * dist
		mi.basis = Basis(bx, axis, bz)
		mi.scale = Vector3(r_val * 0.1, 0.05, r_val * 0.1)
		_impact_spikes_root.add_child(mi)
		_impact_spike_nodes.append(mi)
		_impact_spike_scales.append(Vector3(r_val, h_val, r_val))

	_impact_shock_mat = _make_circle_mat(0, _rng.randf_range(0.0, 20.0), 1.45)
	_impact_shock = _make_circle_plane(&"SkySwordShockRing", _impact_radius * 2.8, 0.12, _impact_shock_mat)
	_impact_shock.scale = Vector3.ONE * 0.35
	add_child(_impact_shock)


func _make_circle_mat(tier_mode: int, seed_v: float, intensity_v: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = CIRCLE_SHADER
	m.set_shader_parameter(&"tier_mode", tier_mode)
	m.set_shader_parameter(&"progress", 0.05)
	m.set_shader_parameter(&"charge", 0.0)
	m.set_shader_parameter(&"dissolve", 0.0)
	m.set_shader_parameter(&"fade", 0.0)
	m.set_shader_parameter(&"intensity", intensity_v)
	m.set_shader_parameter(&"seed", seed_v)
	return m


func _make_circle_plane(node_name: StringName, plane_size: float, y_pos: float, mat: ShaderMaterial) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var pm := PlaneMesh.new()
	pm.size = Vector2(plane_size, plane_size)
	mi.mesh = pm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0.0, y_pos, 0.0)
	return mi


static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / maxf(edge1 - edge0, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
