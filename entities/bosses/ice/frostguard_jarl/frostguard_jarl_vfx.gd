class_name FrostguardJarlVfx
extends Node3D
## Quản lý shader băng phép, 4 thế vũ khí băng gắn socket tay và pose xương tùy biến cho Frostguard Jarl.

signal body_dissolve_changed(active: bool)
signal weapon_conjured(mode: WeaponMode)
signal weapon_shattered(mode: WeaponMode)

enum WeaponMode {
	NONE,
	ICE_DAGGER_1H,
	ICE_DUAL_DAGGERS,
	ICE_SHIELD,
	ICE_AXE,
	ICE_GIANT_DAGGER,
}

const ICE_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/shaders/ice_crystal_weapon.gdshader")
const DISSOLVE_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/phase2/blink/jarl_phase2_dissolve.gdshader")
const GIANT_BLADE_ENERGY_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/phase2/giant_arc/jarl_p2_giant_blade_energy.gdshader")
const DAGGER_SCENE := preload("res://assets/models/bosses/ice/weapons/ice_dagger_makeshift.glb")
const GIANT_DAGGER_SCENE := preload("res://assets/models/bosses/ice/weapons/ice_dagger_giant.glb")
const SHIELD_SCENE := preload("res://assets/models/bosses/ice/weapons/ice_shield_aegis.glb")
const AXE_SCENE := preload("res://assets/models/bosses/ice/weapons/ice_axe_makeshift.glb")
const PHASE2_ADDONS_SCENE := preload("res://assets/models/bosses/ice/frostguard_jarl_phase2_addons.glb")

const RIGHT_HAND_BONE := &"handslot.r"
const LEFT_HAND_BONE := &"handslot.l"
const BODY_CRYSTAL_MESH := &"Frostguard_IceCrystals"
const NO_SHADOW_MESHES: Array[StringName] = [&"Frostguard_Runes", &"Frostguard_Eyes"]
const PHASE2_REPLACED_CLOTH_MESHES: Array[StringName] = [&"Frostguard_Cloth", &"Frostguard_Runes"]
const PHASE2_ARMOR_MESH_ROLES := {
	&"Frostguard_ArmorSteel": &"plate",
	&"Frostguard_ArmorGold": &"trim",
	&"Frostguard_Leather": &"strap",
	&"Frostguard_IceCrystals": &"body_crystal",
}
const PHASE2_ADDON_SPECS := {
	&"P2_Head_Horns": {&"bone": &"head", &"role": &"crystal"},
	&"P2_Chest_BackCrest": {&"bone": &"chest", &"role": &"crystal"},
	&"P2_Chest_FrostStar": {&"bone": &"chest", &"role": &"trim"},
	&"P2_Chest_Halo": {&"bone": &"chest", &"role": &"halo"},
	# Gắn cụm tinh thể vai trái vào chest để dựng xéo cân xứng với cụm vai phải trong mọi tư thế (Idle/Flex/Run).
	&"P2_UpperArmL_Crystals": {&"bone": &"chest", &"role": &"crystal"},
	&"P2_LowerArmL_Spurs": {&"bone": &"lowerarm.l", &"role": &"crystal"},
	&"P2_LowerArmR_Spurs": {&"bone": &"lowerarm.r", &"role": &"crystal"},
	# Dùng vật liệu giáp băng sapphire chính cho vảy hông để hòa khối sâu và đồng bộ với giáp ngực/vai.
	&"P2_Hips_IceScales": {&"bone": &"hips", &"role": &"plate"},
	&"P2_Hips_TabardWing": {&"bone": &"hips", &"role": &"tabard_wing"},
	&"P2_Hips_TabardCore": {&"bone": &"hips", &"role": &"tabard_core"},
	&"P2_Hips_TabardTrim": {&"bone": &"hips", &"role": &"trim"},
	&"P2_Hips_TabardRune": {&"bone": &"hips", &"role": &"rune"},
}

@export_group("Ice Material")
@export var body_crystal_emission: float = 0.52
@export var weapon_emission: float = 0.48
@export var shield_emission: float = 0.44
@export var shield_sparkle_strength: float = 1.45
@export var shield_aura_pulse: float = 0.28
@export var conjure_duration: float = 0.28

@export_group("Weapon Socket Offsets")
@export var dagger_right_pos: Vector3 = Vector3(-0.03, 0.13, -0.02)
@export var dagger_right_rot_deg: Vector3 = Vector3(0.0, 0.0, 0.0)
@export var dagger_left_pos: Vector3 = Vector3(0.03, 0.13, -0.02)
@export var dagger_left_rot_deg: Vector3 = Vector3(0.0, 0.0, 0.0)
@export var dagger_scale: float = 1.04
@export var giant_dagger_right_pos: Vector3 = Vector3(0.0, 0.0, 0.0)
@export var giant_dagger_right_rot_deg: Vector3 = Vector3(0.0, 0.0, 0.0)

@export var shield_left_pos: Vector3 = Vector3(0.32, 0.06, 0.28)
@export var shield_left_rot_deg: Vector3 = Vector3(0.0, 0.0, -90.0)
@export var shield_scale: float = 0.94

@export var axe_right_pos: Vector3 = Vector3(0.0, 0.12, 0.0)
@export var axe_right_rot_deg: Vector3 = Vector3(0.0, 90.0, 0.0)
@export var axe_scale: float = 1.00

var _skeleton: Skeleton3D
var _rig_root: Node3D
var _pose_modifier: SkeletonModifier3D
var _right_socket: BoneAttachment3D
var _left_socket: BoneAttachment3D
var _dagger_right: Node3D
var _dagger_left: Node3D
var _giant_dagger_right: Node3D
var _giant_blade_r: Node3D
var _giant_guard_r: Node3D
var _giant_dagger_material: ShaderMaterial
var _shield_left: Node3D
var _axe_right: Node3D
var _weapon_material: ShaderMaterial
var _shield_material: ShaderMaterial
var _shield_aura_root: Node3D
var _shield_light: OmniLight3D
var _shield_sparkles: CPUParticles3D
var _shield_halo: MeshInstance3D
var _conjure_tween: Tween
var _current_mode: WeaponMode = WeaponMode.NONE
var _shield_visual_multiplier: float = 1.48
var _axe_scale_mult: float = 1.0
var _right_dagger_hidden_for_throw: bool = false
var _bone_pose_offsets_deg: Dictionary[StringName, Vector3] = {}
var _bone_pose_overrides: Dictionary[StringName, Quaternion] = {}
var _bone_idx_cache: Dictionary[StringName, int] = {}

# Trạng thái & tài nguyên giáp băng 100% Phase 2 (sừng Viking + vòng hào quang + vảy hông + khố hoàng gia mới).
var _phase2_active: bool = false
var _phase1_armor_meshes: Dictionary[StringName, MeshInstance3D] = {}
var _phase1_armor_orig_mats: Dictionary[StringName, Material] = {}
var _phase1_cloth_meshes: Array[MeshInstance3D] = []
var _p2_bone_attachments: Dictionary[StringName, BoneAttachment3D] = {}
var _p2_addon_meshes: Dictionary[StringName, MeshInstance3D] = {}
var _p2_halo_mesh: MeshInstance3D
var _p2_halo_base_y: float = 0.0
var _p2_aura_sparkles: CPUParticles3D
var _p2_rim_light: OmniLight3D
var _p2_ice_plate_mat: ShaderMaterial
var _p2_ice_trim_mat: ShaderMaterial
var _p2_ice_strap_mat: ShaderMaterial
var _p2_ice_crystal_mat: ShaderMaterial
var _p2_ice_body_crystal_mat: ShaderMaterial
var _p2_halo_mat: ShaderMaterial
var _p2_tabard_wing_mat: StandardMaterial3D
var _p2_tabard_core_mat: StandardMaterial3D
var _p2_rune_mat: StandardMaterial3D
var _p2_halo_spin_speed_deg: float = 28.0
var _p2_halo_boost_mult: float = 3.6
var _p2_sparkle_strength: float = 1.85
var _p2_emission_strength: float = 0.68
var _p2_anim_time: float = 0.0
var _p2_halo_boost_left: float = 0.0
var _p2_halo_tremor_left: float = 0.0
var _p2_aura_fx: JarlPhase2AuraFx
var _eye_flare_l: MeshInstance3D
var _eye_flare_r: MeshInstance3D
var _eye_flare_left: float = 0.0
var _eye_flare_duration: float = 0.28
var _lock_hips_xz: bool = false
var _hips_bone_idx: int = -2

# Trạng thái tan băng Voronoi đầu-tới-chân, dư ảnh pha lê & VFX dịch chuyển Phase 2.
var _dissolve_active: bool = false
var _dissolve_saved_mats: Dictionary[MeshInstance3D, Material] = {}
var _dissolve_armor_mat: ShaderMaterial
var _dissolve_fur_mat: ShaderMaterial
var _dissolve_tabard_mat: ShaderMaterial
var _dissolve_eye_mat: ShaderMaterial
var _p2_afterimage_pool: JarlPhase2AfterimagePool
var _p2_blink_fx: JarlPhase2BlinkFx

# Tái kết tinh song song với pha windup chiêu Phase 2 (độc lập với FSM để không khựng hay lặp clip).
var _parallel_reform_active: bool = false
var _parallel_reform_elapsed: float = 0.0
var _parallel_reform_duration: float = 0.40
var _parallel_reform_owner: Node3D
var _parallel_reform_seal_radius: float = 3.25
var _parallel_reform_shake: float = 0.18

# Trạng thái đại đao băng Phase 2 (scale mở rộng, hướng lưỡi khóa ngang & vỏ năng lượng Lam Cobalt tuôn trào).
var _right_dagger_scale_mult: float = 1.0
var _right_dagger_aim_active: bool = false
var _right_dagger_aim_world: Vector3 = Vector3.RIGHT
var _giant_energy_root: Node3D
var _giant_energy_shell_mat: ShaderMaterial
var _giant_energy_ribbon_mat: ShaderMaterial
var _giant_energy_sparks: CPUParticles3D
var _giant_energy_light: OmniLight3D
var _giant_energy_level: float = 0.0

static var _amber_eye_flare_mat: StandardMaterial3D


func _ready() -> void:
	set_process(false)
	set_physics_process(false)


func _process(delta: float) -> void:
	if not _phase2_active and _eye_flare_left <= 0.0 and not _parallel_reform_active and not _right_dagger_aim_active:
		set_process(false)
		return
	if _parallel_reform_active:
		_tick_parallel_reform(delta)
	if _right_dagger_aim_active:
		_apply_right_dagger_world_aim()
	if _eye_flare_left > 0.0:
		_eye_flare_left = maxf(_eye_flare_left - delta, 0.0)
		var u_eye := 1.0 - (_eye_flare_left / maxf(_eye_flare_duration, 0.05))
		# Nháy nhọn sáng gắt ở giữa rồi thu tắt sạch ngay sau cú nổ 2.50s (giữ nguyên mắt vàng hổ phách).
		var pulse_e := sin(clampf(u_eye, 0.0, 1.0) * PI)
		var sc_x := lerpf(0.25, 1.25, pulse_e)
		var sc_y := lerpf(0.18, 1.05, pulse_e * pulse_e)
		var show_eye := _eye_flare_left > 0.001
		if is_instance_valid(_eye_flare_l):
			_eye_flare_l.visible = show_eye
			_eye_flare_l.scale = Vector3(sc_x, sc_y, 1.0)
		if is_instance_valid(_eye_flare_r):
			_eye_flare_r.visible = show_eye
			_eye_flare_r.scale = Vector3(sc_x, sc_y, 1.0)
	if not _phase2_active:
		if _eye_flare_left <= 0.0 and not _parallel_reform_active and not _right_dagger_aim_active:
			set_process(false)
		return
	_p2_anim_time += delta
	var speed_mult := 1.0
	var boost_glow := 0.0
	if _p2_halo_boost_left > 0.0:
		_p2_halo_boost_left = maxf(_p2_halo_boost_left - delta, 0.0)
		var bu := clampf(_p2_halo_boost_left / 0.55, 0.0, 1.0)
		speed_mult = lerpf(1.0, _p2_halo_boost_mult, bu)
		boost_glow = bu * 2.15
	var tremor_x := 0.0
	if _p2_halo_tremor_left > 0.0:
		_p2_halo_tremor_left = maxf(_p2_halo_tremor_left - delta, 0.0)
		var tu := clampf(_p2_halo_tremor_left / 0.22, 0.0, 1.0)
		tremor_x = sin(_p2_anim_time * 62.0) * 0.055 * tu
		boost_glow = maxf(boost_glow, tu * 1.4)
	if is_instance_valid(_p2_halo_mesh):
		_p2_halo_mesh.rotation.z += deg_to_rad(_p2_halo_spin_speed_deg * speed_mult) * delta
		_p2_halo_mesh.position.x = tremor_x
		_p2_halo_mesh.position.y = _p2_halo_base_y + sin(_p2_anim_time * 2.15) * 0.055
	if _p2_halo_mat != null:
		_p2_halo_mat.set_shader_parameter(&"glow_boost", boost_glow)


## Khởi tạo shader băng trên giáp, phụ kiện Phase 2 gắn xương và gắn sẵn vũ khí vào 2 socket tay.
func setup(rig_root: Node3D) -> void:
	if rig_root == null:
		return
	_rig_root = rig_root
	_skeleton = rig_root.find_child("Skeleton3D", true, false) as Skeleton3D
	if _skeleton == null:
		push_warning("FrostguardJarlVfx: không tìm thấy Skeleton3D trong %s" % rig_root.name)
		return
	if _pose_modifier == null:
		var mod := _BonePoseModifier.new()
		mod.name = "ProceduralPoseModifier"
		mod.vfx_owner = self
		_skeleton.add_child(mod)
		_pose_modifier = mod
	_configure_body_meshes()
	_ensure_sockets()
	_ensure_weapon_instances()
	_ensure_phase2_assets_and_addons()
	set_weapon_mode(_current_mode, false)
	set_phase2_ice_armor(_phase2_active)


## Đồng bộ thông số hiển thị giáp băng, vòng hào quang & dấu ấn Phase 2 từ FrostguardJarlPhase2Data (.tres).
func configure_phase2_visuals(data: FrostguardJarlPhase2Data) -> void:
	if data == null:
		return
	_p2_halo_spin_speed_deg = data.halo_spin_speed_deg
	_p2_halo_boost_mult = maxf(data.reactive_halo_boost_mult, 1.0)
	_p2_sparkle_strength = maxf(data.ice_armor_sparkle_strength, 0.0)
	_p2_emission_strength = maxf(data.ice_armor_emission_strength, 0.0)
	_apply_phase2_material_tuning()
	if is_instance_valid(_p2_aura_fx):
		_p2_aura_fx.configure(data)


## Bật/tắt tức thì toàn bộ giáp băng 100% lấp lánh + phụ kiện hoàng gia + vòng chân/bước chân/hơi thở băng Phase 2.
func set_phase2_ice_armor(enabled: bool) -> void:
	_phase2_active = enabled
	_p2_halo_boost_left = 0.0
	_p2_halo_tremor_left = 0.0
	if _skeleton == null:
		return
	_ensure_phase2_assets_and_addons()

	for mesh_name: StringName in _phase1_armor_meshes:
		var mi: MeshInstance3D = _phase1_armor_meshes[mesh_name]
		if not is_instance_valid(mi):
			continue
		if enabled:
			mi.material_override = _get_phase2_material_for_role(PHASE2_ARMOR_MESH_ROLES.get(mesh_name, &"plate"))
		else:
			mi.material_override = _phase1_armor_orig_mats.get(mesh_name, null)

	for cloth_mi: MeshInstance3D in _phase1_cloth_meshes:
		if is_instance_valid(cloth_mi):
			cloth_mi.visible = not enabled

	for addon_mi: MeshInstance3D in _p2_addon_meshes.values():
		if is_instance_valid(addon_mi):
			addon_mi.visible = enabled

	if is_instance_valid(_p2_aura_sparkles):
		_p2_aura_sparkles.visible = enabled
		_p2_aura_sparkles.emitting = enabled
	if is_instance_valid(_p2_rim_light):
		_p2_rim_light.visible = enabled
	if is_instance_valid(_p2_aura_fx):
		_p2_aura_fx.set_active(enabled)
	if _p2_halo_mat != null:
		_p2_halo_mat.set_shader_parameter(&"glow_boost", 0.0)

	# Chỉ bật _process xoay vòng hào quang khi đang ở Phase 2 hoặc đang chạy hiệu ứng chủ động.
	set_process(enabled or _eye_flare_left > 0.0 or _parallel_reform_active or _right_dagger_aim_active)


## Lóe 2 vệt sao ngang màu vàng hổ phách ngay trước mắt gấu ở khoảnh khắc gồng cơ biến hình Phase 2.
func play_amber_eye_flare(duration: float = 0.28) -> void:
	if duration <= 0.01:
		clear_amber_eye_flare()
		return
	_ensure_phase2_assets_and_addons()
	_eye_flare_duration = maxf(duration, 0.08)
	_eye_flare_left = _eye_flare_duration
	if is_instance_valid(_eye_flare_l):
		_eye_flare_l.visible = true
	if is_instance_valid(_eye_flare_r):
		_eye_flare_r.visible = true
	set_process(true)


func clear_amber_eye_flare() -> void:
	_eye_flare_left = 0.0
	if is_instance_valid(_eye_flare_l):
		_eye_flare_l.visible = false
	if is_instance_valid(_eye_flare_r):
		_eye_flare_r.visible = false
	set_process(_phase2_active or _parallel_reform_active or _right_dagger_aim_active)


## Reactive Halo: tăng tốc xoay, bừng sáng vòng hào quang & phóng vòng xung cổ tự khi Jarl tung chiêu ở Phase 2.
func pulse_phase2_halo_attack() -> void:
	if not _phase2_active:
		return
	_p2_halo_boost_left = 0.55
	if is_instance_valid(_p2_aura_fx) and is_instance_valid(_p2_halo_mesh):
		_p2_aura_fx.trigger_reactive_pulse(_p2_halo_mesh.global_transform)


## Reactive Halo: nháy rung pha lê ngắn khi Jarl trúng đòn ở Phase 2.
func trigger_phase2_halo_hit_tremor() -> void:
	if not _phase2_active:
		return
	_p2_halo_tremor_left = 0.22


func get_phase2_aura_fx() -> JarlPhase2AuraFx:
	return _p2_aura_fx


func is_phase2_ice_armor_active() -> bool:
	return _phase2_active


func get_phase2_addon_meshes() -> Dictionary[StringName, MeshInstance3D]:
	return _p2_addon_meshes


func get_phase2_halo_mesh() -> MeshInstance3D:
	return _p2_halo_mesh


## Khóa dịch chuyển mặt phẳng XZ của xương hips (giữ nguyên độ nhún trục Y) khi chạy clip Dodge_*
## để di chuyển thật bằng CharacterBody3D.move_and_slide() không bị lệch hitbox hay xuyên tường.
func set_lock_hips_xz(locked: bool) -> void:
	_lock_hips_xz = locked


## Ẩn/hiện tạm các lớp hiệu ứng thường trực Phase 2 (vòng chân, hạt sao, hơi thở, đèn rim) khi gấu tan biến.
func set_phase2_ambient_fx_visible(vis: bool) -> void:
	@warning_ignore("shadowed_variable_base_class")
	var show := vis and _phase2_active
	if is_instance_valid(_p2_aura_sparkles):
		_p2_aura_sparkles.visible = show
		_p2_aura_sparkles.emitting = show
	if is_instance_valid(_p2_rim_light):
		_p2_rim_light.visible = show
	if is_instance_valid(_p2_aura_fx):
		_p2_aura_fx.set_active(show)


## Quét hiệu ứng tan băng Voronoi theo chiều cao World Y trên toàn bộ thân gấu & 12 phụ kiện Phase 2.
## progress = 0.0 (khối đặc nguyên vẹn) -> 1.0 (tan biến hoàn toàn từ đỉnh sừng xuống bàn chân).
func set_body_dissolve(progress: float, boss_origin_y: float) -> void:
	if _skeleton == null:
		return
	var p := clampf(progress, 0.0, 1.0)
	_ensure_dissolve_materials()
	if not _dissolve_active:
		_dissolve_active = true
		_dissolve_saved_mats.clear()
		_apply_dissolve_to_all_meshes()
		body_dissolve_changed.emit(true)
	for mat: ShaderMaterial in [_dissolve_armor_mat, _dissolve_fur_mat, _dissolve_tabard_mat, _dissolve_eye_mat]:
		if mat != null:
			mat.set_shader_parameter(&"dissolve_progress", p)
			mat.set_shader_parameter(&"boss_origin_y", boss_origin_y)


## Gỡ shader tan băng & khôi phục chính xác toàn bộ vật liệu gốc (giáp băng Phase 2, lông, mắt, khố).
func clear_body_dissolve() -> void:
	if not _dissolve_active:
		return
	_dissolve_active = false
	for mi: MeshInstance3D in _dissolve_saved_mats:
		if is_instance_valid(mi):
			mi.material_override = _dissolve_saved_mats[mi]
	_dissolve_saved_mats.clear()
	body_dissolve_changed.emit(false)


## Chụp tức thời tư thế hiện tại thành tượng dư ảnh pha lê băng bằng Object Pool (< 0.03ms CPU, không stall GPU).
func spawn_crystal_afterimage(duration: float = 0.44, hdr_boost: float = 1.85) -> void:
	if _rig_root == null or _skeleton == null:
		return
	_ensure_phase2_blink_nodes()
	if not is_instance_valid(_p2_afterimage_pool):
		return
	var halo_rz := _p2_halo_mesh.rotation.z if is_instance_valid(_p2_halo_mesh) else 0.0
	var halo_py := _p2_halo_mesh.position.y if is_instance_valid(_p2_halo_mesh) else 0.0
	_p2_afterimage_pool.spawn_snapshot(_rig_root, _skeleton, duration, hdr_boost, halo_rz, halo_py, _phase2_active)


func get_phase2_blink_fx() -> JarlPhase2BlinkFx:
	_ensure_phase2_blink_nodes()
	return _p2_blink_fx


func get_afterimage_pool() -> JarlPhase2AfterimagePool:
	_ensure_phase2_blink_nodes()
	return _p2_afterimage_pool


func clear_phase2_blink_fx() -> void:
	_lock_hips_xz = false
	_parallel_reform_active = false
	_parallel_reform_owner = null
	clear_body_dissolve()
	if is_instance_valid(_p2_afterimage_pool):
		_p2_afterimage_pool.clear_all()
	if is_instance_valid(_p2_blink_fx):
		_p2_blink_fx.force_cancel()


## Chạy pha tái kết tinh ngược từ chân lên đỉnh sừng SONG SONG với bất kỳ chiêu tấn công Phase 2 nào đang windup.
func begin_parallel_reform(
	owner_node: Node3D,
	reform_duration: float,
	seal_radius: float,
	screen_shake: float,
	shard_count: int = 22
) -> void:
	if _skeleton == null or not is_instance_valid(owner_node):
		return
	_ensure_phase2_blink_nodes()
	_parallel_reform_owner = owner_node
	_parallel_reform_duration = maxf(reform_duration, 0.12)
	_parallel_reform_elapsed = 0.0
	_parallel_reform_seal_radius = maxf(seal_radius, 1.5)
	_parallel_reform_shake = maxf(screen_shake, 0.0)
	_parallel_reform_active = true
	set_lock_hips_xz(false)
	set_body_dissolve(1.0, owner_node.global_position.y)
	if is_instance_valid(_p2_blink_fx):
		_p2_blink_fx.begin_reform_crystallize(owner_node.global_position, _parallel_reform_duration, shard_count)
	set_process(true)


func is_parallel_reforming() -> bool:
	return _parallel_reform_active


func _tick_parallel_reform(delta: float) -> void:
	if not is_instance_valid(_parallel_reform_owner):
		_parallel_reform_active = false
		clear_body_dissolve()
		return
	_parallel_reform_elapsed += delta
	var u := clampf(_parallel_reform_elapsed / _parallel_reform_duration, 0.0, 1.0)
	var dissolve_p := 1.0 - pow(u, 0.88)
	set_body_dissolve(dissolve_p, _parallel_reform_owner.global_position.y)
	if u >= 1.0:
		_parallel_reform_active = false
		clear_body_dissolve()
		set_phase2_ambient_fx_visible(true)
		pulse_phase2_halo_attack()
		if is_instance_valid(_p2_blink_fx):
			_p2_blink_fx.play_reform_complete_fx(
				_parallel_reform_owner.global_position,
				_parallel_reform_seal_radius,
				_parallel_reform_shake
			)
		_parallel_reform_owner = null


## Phóng to/thu nhỏ phần lưỡi & chắn tay của Đại Kiếm (thiết kế gốc Phase 1) trong khi GIỮ CỐ ĐỊNH cán Dagger_Handle = 1.0x vừa khít bàn tay gấu ở mọi mức scale trong .tres!
func set_right_dagger_scale_mult(mult: float) -> void:
	_right_dagger_scale_mult = maxf(mult, 0.35)
	if is_instance_valid(_giant_blade_r):
		var s_len := _right_dagger_scale_mult
		# Chiều dài lưỡi phóng to trọn theo .tres; bề rộng/độ dày tăng thanh thoát hơn & cụm tinh thể chắn tay tăng vừa phải để không nuốt tay gấu.
		var s_w := maxf(1.0 + (s_len - 1.0) * 0.56, 0.45)
		var s_t := maxf(1.0 + (s_len - 1.0) * 0.48, 0.45)
		_giant_blade_r.scale = Vector3(s_w, s_len, s_t)
		if is_instance_valid(_giant_guard_r):
			var g_x := clampf(1.0 + (s_len - 1.0) * 0.34, 0.50, 2.85)
			var g_yz := clampf(1.0 + (s_len - 1.0) * 0.28, 0.50, 2.45)
			_giant_guard_r.scale = Vector3(g_x, g_yz, g_yz)
	elif is_instance_valid(_dagger_right):
		_dagger_right.scale = Vector3.ONE * (dagger_scale * _right_dagger_scale_mult)


## Khóa hướng trục lưỡi (+Y local) của kiếm/đại kiếm tay phải theo đúng hướng phẳng thế giới quanh đúng tâm cán cầm (0,0,0) trong bàn tay.
func set_right_dagger_world_aim_dir(dir_world: Vector3) -> void:
	if dir_world.length_squared() < 0.0004:
		return
	_right_dagger_aim_world = dir_world.normalized()
	_right_dagger_aim_active = true
	_apply_right_dagger_world_aim()
	set_process(true)


func clear_right_dagger_world_aim() -> void:
	_right_dagger_aim_active = false
	if is_instance_valid(_giant_dagger_right):
		_giant_dagger_right.rotation_degrees = giant_dagger_right_rot_deg
	if is_instance_valid(_dagger_right):
		_dagger_right.rotation_degrees = dagger_right_rot_deg
	set_process(_phase2_active or _eye_flare_left > 0.0 or _parallel_reform_active)


func _apply_right_dagger_world_aim() -> void:
	var blade_y := _right_dagger_aim_world.normalized()
	if blade_y.is_zero_approx():
		return
	var up_ref := Vector3.UP if absf(blade_y.y) < 0.94 else Vector3.FORWARD
	# Đặt cạnh sắc (local X) nằm ngang theo phương chém & mặt phẳng lưỡi (+Z) hướng lên camera 38m (det = +1).
	var blade_x := blade_y.cross(up_ref).normalized()
	var blade_z := blade_x.cross(blade_y).normalized()
	var target_basis := Basis(blade_x, blade_y, blade_z).orthonormalized()
	if is_instance_valid(_giant_dagger_right) and _giant_dagger_right.visible:
		# Root đại kiếm LUÔN scale 1.0 để cán Dagger_Handle khớp khít lòng bàn tay gấu; chỉ BladePivot bên trong phóng to.
		_giant_dagger_right.global_basis = target_basis
	elif is_instance_valid(_dagger_right) and _dagger_right.visible:
		var sc := dagger_scale * _right_dagger_scale_mult
		_dagger_right.global_basis = target_basis * Basis.from_scale(Vector3.ONE * sc)


## Bật/tắt & điều tiết luồng năng lượng Lam Cobalt tuôn trào (và co hút vào lõi kiếm khi condense_progress > 0).
func set_giant_dagger_energy(charge_level: float, pulse_flash: float = 0.0, condense_progress: float = 0.0) -> void:
	var c := clampf(charge_level, 0.0, 1.0)
	var p := clampf(pulse_flash, 0.0, 2.0)
	var cond := clampf(condense_progress, 0.0, 1.0)
	_giant_energy_level = c
	_ensure_giant_dagger_energy_nodes()
	var sword_vis := (is_instance_valid(_giant_dagger_right) and _giant_dagger_right.visible) or (is_instance_valid(_dagger_right) and _dagger_right.visible)
	var active := (c > 0.01 or p > 0.01) and sword_vis
	if is_instance_valid(_giant_energy_root):
		_giant_energy_root.visible = active
	if _giant_energy_shell_mat != null:
		_giant_energy_shell_mat.set_shader_parameter(&"charge_level", c)
		_giant_energy_shell_mat.set_shader_parameter(&"pulse_flash", p)
		_giant_energy_shell_mat.set_shader_parameter(&"condense_progress", cond)
	if _giant_energy_ribbon_mat != null:
		_giant_energy_ribbon_mat.set_shader_parameter(&"charge_level", c)
		_giant_energy_ribbon_mat.set_shader_parameter(&"pulse_flash", p)
		_giant_energy_ribbon_mat.set_shader_parameter(&"condense_progress", cond)
	if is_instance_valid(_giant_energy_sparks):
		_giant_energy_sparks.emitting = active and c >= 0.30 and cond < 0.72
	if is_instance_valid(_giant_energy_light):
		_giant_energy_light.visible = active
		_giant_energy_light.light_energy = c * 1.65 + p * 0.90 + cond * 1.15
		_giant_energy_light.omni_range = 4.2 + c * 4.8
	# Đồng bộ lấp lánh bên trong lõi tinh thể đại kiếm Phase 1-style (không cháy trắng bệt).
	var target_mat: ShaderMaterial = _giant_dagger_material if (is_instance_valid(_giant_dagger_right) and _giant_dagger_right.visible) else _weapon_material
	if target_mat != null:
		if active:
			target_mat.set_shader_parameter(&"deep_color", Color(0.015, 0.08, 0.44, 1.0))
			target_mat.set_shader_parameter(&"core_color", Color(0.08, 0.58, 1.0, 1.0))
			target_mat.set_shader_parameter(&"sparkle_strength", 1.35 + c * 1.05 + cond * 0.95)
			target_mat.set_shader_parameter(&"aura_pulse", 0.24 + c * 0.44 + cond * 0.55)
			target_mat.set_shader_parameter(&"shimmer_speed", 2.4 + c * 2.8 + cond * 2.2)
			target_mat.set_shader_parameter(&"shimmer_amount", 0.24 + c * 0.20 + cond * 0.14)
			target_mat.set_shader_parameter(&"glow_boost", 0.22 + c * 0.58 + p * 0.52 + cond * 0.85)
		else:
			target_mat.set_shader_parameter(&"deep_color", Color(0.015, 0.11, 0.38, 1.0))
			target_mat.set_shader_parameter(&"core_color", Color(0.09, 0.56, 1.0, 1.0))
			target_mat.set_shader_parameter(&"sparkle_strength", 1.15 if target_mat == _giant_dagger_material else 0.0)
			target_mat.set_shader_parameter(&"aura_pulse", 0.22 if target_mat == _giant_dagger_material else 0.0)
			target_mat.set_shader_parameter(&"shimmer_speed", 1.8)
			target_mat.set_shader_parameter(&"shimmer_amount", 0.20)
			target_mat.set_shader_parameter(&"glow_boost", 0.0)


## Trả về tọa độ thế giới dọc lưỡi kiếm tay phải theo tỉ lệ frac ∈ [0.0 (chân lưỡi sát chắn tay) -> 1.0 (mũi kiếm)].
func get_right_sword_world_point(frac: float = 0.55) -> Vector3:
	var f := clampf(frac, 0.0, 1.0)
	if is_instance_valid(_giant_dagger_right) and _giant_dagger_right.visible and is_instance_valid(_giant_blade_r):
		return _giant_blade_r.to_global(Vector3(0.0, lerpf(0.08, 1.36, f), 0.0))
	if is_instance_valid(_dagger_right) and _dagger_right.visible:
		return _dagger_right.to_global(Vector3(0.0, lerpf(0.10, 1.56, f), 0.0))
	return get_right_hand_world_pos()


func get_right_dagger_world_point(local_y: float = 0.85) -> Vector3:
	if is_instance_valid(_giant_dagger_right) and _giant_dagger_right.visible:
		return get_right_sword_world_point(clampf(local_y / 1.56, 0.0, 1.0))
	if is_instance_valid(_dagger_right) and _dagger_right.visible:
		return _dagger_right.to_global(Vector3(0.0, local_y, 0.0))
	return get_right_hand_world_pos()


## Trả về vector đơn vị hướng dọc lưỡi kiếm tay phải trong không gian thế giới.
func get_right_dagger_world_axis() -> Vector3:
	if is_instance_valid(_giant_dagger_right) and _giant_dagger_right.visible:
		var s_axis := _giant_dagger_right.global_basis.y.normalized()
		if not s_axis.is_zero_approx():
			return s_axis
	if is_instance_valid(_dagger_right) and _dagger_right.visible:
		var axis := _dagger_right.global_basis.y.normalized()
		if not axis.is_zero_approx():
			return axis
	return Vector3.RIGHT


func get_right_sword_blade_node() -> Node3D:
	if is_instance_valid(_giant_blade_r):
		return _giant_blade_r
	return _dagger_right


## Nổ vỡ tan đại kiếm khổng lồ quy mô lớn (rải 4 điểm dọc suốt chiều dài lưỡi kiếm, thuần hình ảnh 0 sát thương).
func shatter_giant_dagger(ice_fx: JarlIceFx = null, shard_count: int = 44, spread_speed: float = 6.8) -> void:
	var burst_pts: Array[Vector3] = []
	var has_blade := (is_instance_valid(_giant_dagger_right) and _giant_dagger_right.visible) or (is_instance_valid(_dagger_right) and _dagger_right.visible)
	if has_blade:
		for frac: float in [0.10, 0.38, 0.68, 0.96]:
			burst_pts.append(get_right_sword_world_point(frac))
	clear_right_dagger_world_aim()
	set_giant_dagger_energy(0.0, 0.0, 0.0)
	set_right_dagger_scale_mult(1.0)
	set_weapon_mode(WeaponMode.NONE, false)
	if ice_fx != null and not burst_pts.is_empty():
		var per_pt := maxi(int(round(float(shard_count) / float(burst_pts.size()))), 8)
		for idx: int in range(burst_pts.size()):
			var pos: Vector3 = burst_pts[idx]
			var sc := 1.15 + float(idx) * 0.12
			ice_fx.spawn_shatter_burst(pos, per_pt, spread_speed, sc)
			if idx == 1 or idx == 3:
				ice_fx.spawn_shatter_flourish(pos, 1.45, 0.78)
		var mid_pos: Vector3 = burst_pts[1].lerp(burst_pts[2], 0.5)
		ice_fx.spawn_shockwave_ring(Vector3(mid_pos.x, 0.0, mid_pos.z), 0.55, 5.2, 0.36)


func set_shield_visual_multiplier(mult: float) -> void:
	_shield_visual_multiplier = maxf(mult, 0.4)
	if _shield_left != null:
		_shield_left.scale = Vector3.ONE * (shield_scale * _shield_visual_multiplier)


## Phóng to/thu nhỏ nhẹ rìu băng 2H (dùng cho nhịp to nhẹ ~1.22x ở đòn Lướt Bổ Rìu Phase 2, tự reset về 1.0x khi đổi vũ khí).
func set_axe_scale_mult(mult: float) -> void:
	_axe_scale_mult = maxf(mult, 0.4)
	if is_instance_valid(_axe_right):
		_axe_right.scale = Vector3.ONE * (axe_scale * _axe_scale_mult)


func get_axe_scale_mult() -> float:
	return _axe_scale_mult


## Đổi vũ khí băng đang hiển thị (dùng cho preview hoặc các state moveset).
func set_weapon_mode(mode: WeaponMode, animate_conjure: bool = false, custom_duration: float = -1.0) -> void:
	_current_mode = mode
	_right_dagger_hidden_for_throw = false
	_right_dagger_aim_active = false
	_right_dagger_scale_mult = 1.0
	_axe_scale_mult = 1.0
	if _dagger_right == null:
		return
	_dagger_right.rotation_degrees = dagger_right_rot_deg
	_dagger_right.scale = Vector3.ONE * dagger_scale
	if is_instance_valid(_axe_right):
		_axe_right.scale = Vector3.ONE * axe_scale
	if is_instance_valid(_giant_dagger_right):
		_giant_dagger_right.rotation_degrees = giant_dagger_right_rot_deg
		_giant_dagger_right.scale = Vector3.ONE
	if is_instance_valid(_giant_blade_r):
		_giant_blade_r.scale = Vector3.ONE
	if is_instance_valid(_giant_guard_r):
		_giant_guard_r.scale = Vector3.ONE
	set_giant_dagger_energy(0.0, 0.0, 0.0)
	_refresh_weapon_visibility()
	if _shield_left != null:
		_shield_left.scale = Vector3.ONE * (shield_scale * _shield_visual_multiplier)
	if _weapon_material == null:
		return
	if _conjure_tween != null and _conjure_tween.is_valid():
		_conjure_tween.kill()
	_set_all_weapon_param(&"glow_boost", 0.0)
	_set_all_weapon_param(&"crack_intensity", 0.0)
	_set_all_weapon_param(&"crack_heat", 0.0)
	_update_shield_aura_intensity(0.0)
	match mode:
		WeaponMode.ICE_AXE:
			_weapon_material.set_shader_parameter(&"conjure_min_y", -0.75)
			_weapon_material.set_shader_parameter(&"conjure_max_y", 2.25)
		WeaponMode.ICE_SHIELD:
			if _shield_material != null:
				_shield_material.set_shader_parameter(&"conjure_min_y", -1.62)
				_shield_material.set_shader_parameter(&"conjure_max_y", 1.62)
		WeaponMode.ICE_GIANT_DAGGER:
			if _giant_dagger_material != null:
				_giant_dagger_material.set_shader_parameter(&"conjure_min_y", -0.62)
				_giant_dagger_material.set_shader_parameter(&"conjure_max_y", 1.62)
		_:
			_weapon_material.set_shader_parameter(&"conjure_min_y", -0.62)
			_weapon_material.set_shader_parameter(&"conjure_max_y", 1.60)
			if _giant_dagger_material != null:
				_giant_dagger_material.set_shader_parameter(&"conjure_min_y", -0.62)
				_giant_dagger_material.set_shader_parameter(&"conjure_max_y", 1.62)
	if mode == WeaponMode.NONE:
		_set_all_weapon_param(&"conjure_progress", 0.0)
		return
	var dur: float = custom_duration if custom_duration >= 0.0 else conjure_duration
	if animate_conjure and dur > 0.01:
		_set_all_weapon_param(&"conjure_progress", 0.0)
		_conjure_tween = create_tween()
		_conjure_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		_conjure_tween.tween_method(_set_conjure_progress, 0.0, 1.0, dur)
	else:
		_set_all_weapon_param(&"conjure_progress", 1.0)


## Kết tinh vũ khí từ các mảnh băng xoáy tụ trong tay khi gồng anticipation.
func begin_conjure(mode: WeaponMode, duration: float, ice_fx: JarlIceFx = null, shard_count: int = 16) -> void:
	set_weapon_mode(mode, true, duration)
	if mode != WeaponMode.NONE:
		weapon_conjured.emit(mode)
	if ice_fx == null:
		return
	if mode == WeaponMode.ICE_SHIELD:
		ice_fx.spawn_conjure_swirl(_left_socket, duration, shard_count)
	elif mode == WeaponMode.ICE_DUAL_DAGGERS:
		@warning_ignore("integer_division")
		ice_fx.spawn_conjure_swirl(_right_socket, duration, maxi(shard_count / 2, 4))
		@warning_ignore("integer_division")
		ice_fx.spawn_conjure_swirl(_left_socket, duration, maxi(shard_count / 2, 4))
	elif mode != WeaponMode.NONE:
		ice_fx.spawn_conjure_swirl(_right_socket, duration, shard_count)


## Làm vỡ tan vũ khí đang cầm thành các mảnh băng văng khắp xung quanh rồi thu về NONE.
func shatter_weapon(ice_fx: JarlIceFx = null, shard_count: int = 16, spread_speed: float = 5.2) -> void:
	var burst_positions: Array[Vector3] = []
	if _current_mode == WeaponMode.ICE_GIANT_DAGGER:
		if is_instance_valid(_giant_dagger_right) and _giant_dagger_right.visible:
			burst_positions.append(get_right_sword_world_point(0.5))
	elif _current_mode == WeaponMode.ICE_DAGGER_1H and _dagger_right != null and _dagger_right.visible:
		burst_positions.append(_dagger_right.global_position)
	elif _current_mode == WeaponMode.ICE_DUAL_DAGGERS:
		if _dagger_right != null and _dagger_right.visible:
			burst_positions.append(_dagger_right.global_position)
		if _dagger_left != null and _dagger_left.visible:
			burst_positions.append(_dagger_left.global_position)
	elif _current_mode == WeaponMode.ICE_SHIELD and _shield_left != null and _shield_left.visible:
		burst_positions.append(_shield_left.global_position)
	elif _current_mode == WeaponMode.ICE_AXE and _axe_right != null and _axe_right.visible:
		burst_positions.append(_axe_right.global_position)

	var shattered_mode := _current_mode
	set_weapon_mode(WeaponMode.NONE, false)
	if not burst_positions.is_empty() and shattered_mode != WeaponMode.NONE:
		weapon_shattered.emit(shattered_mode)
	if ice_fx != null:
		for pos: Vector3 in burst_positions:
			ice_fx.spawn_shatter_burst(pos, shard_count, spread_speed, 1.0)
			ice_fx.spawn_shatter_flourish(pos, 0.95, 0.58)


func set_right_dagger_in_hand_visible(vis: bool) -> void:
	_right_dagger_hidden_for_throw = not vis
	_refresh_weapon_visibility()


func set_weapon_glow_boost(boost: float) -> void:
	var b := maxf(boost, 0.0)
	_set_all_weapon_param(&"glow_boost", b)
	_update_shield_aura_intensity(b)


func set_weapon_crack(intensity: float, heat: float = 0.0) -> void:
	_set_all_weapon_param(&"crack_intensity", clampf(intensity, 0.0, 1.0))
	_set_all_weapon_param(&"crack_heat", clampf(heat, 0.0, 1.0))


func set_bone_pose_offsets(offsets_deg: Dictionary[StringName, Vector3]) -> void:
	_bone_pose_offsets_deg = offsets_deg.duplicate()


func clear_bone_pose_offsets() -> void:
	_bone_pose_offsets_deg.clear()


## Chụp rotation hiện tại của một nhóm xương (vd tay trái đang giữ khiên) để khóa cố định khi kết hợp clip chạy.
func capture_bone_pose_rotations(bone_names: Array[StringName]) -> Dictionary[StringName, Quaternion]:
	var out: Dictionary[StringName, Quaternion] = {}
	if _skeleton == null:
		return out
	for bone_name: StringName in bone_names:
		var idx: int = _bone_idx_cache.get(bone_name, -2)
		if idx == -2:
			idx = _skeleton.find_bone(bone_name)
			_bone_idx_cache[bone_name] = idx
		if idx >= 0:
			out[bone_name] = _skeleton.get_bone_pose_rotation(idx)
	return out


func set_bone_pose_overrides(rotations: Dictionary[StringName, Quaternion]) -> void:
	_bone_pose_overrides = rotations.duplicate()


func clear_bone_pose_overrides() -> void:
	_bone_pose_overrides.clear()


func get_right_hand_world_pos() -> Vector3:
	return _right_socket.global_position if is_instance_valid(_right_socket) else global_position


func get_right_hand_socket() -> Node3D:
	return _right_socket


func get_left_hand_world_pos() -> Vector3:
	return _left_socket.global_position if is_instance_valid(_left_socket) else global_position


func get_shield_world_pos() -> Vector3:
	if is_instance_valid(_shield_left) and _shield_left.visible:
		return _shield_left.global_position
	return get_left_hand_world_pos()


## Trả về tọa độ thế giới vùng đầu lưỡi rìu 2H để đặt tâm lóe sáng / cộng hưởng đúng điểm chạm.
func get_axe_head_world_pos() -> Vector3:
	if is_instance_valid(_axe_right) and _axe_right.visible:
		return _axe_right.to_global(Vector3(0.0, 1.50, 0.55))
	return get_right_hand_world_pos()


func get_weapon_mode() -> WeaponMode:
	return _current_mode


func get_skeleton() -> Skeleton3D:
	return _skeleton


func _refresh_weapon_visibility() -> void:
	if _dagger_right == null:
		return
	var show_giant: bool = (_current_mode == WeaponMode.ICE_GIANT_DAGGER) and not _right_dagger_hidden_for_throw
	var show_shield: bool = (_current_mode == WeaponMode.ICE_SHIELD)
	# Giữ nguyên thiết kế dao băng Phase 1 cho mọi đòn 1H/Dual; riêng đòn Đại Kiếm Chém Ngang dùng bản tách handle 1.0x khớp tay.
	_dagger_right.visible = (_current_mode == WeaponMode.ICE_DAGGER_1H or _current_mode == WeaponMode.ICE_DUAL_DAGGERS) and not _right_dagger_hidden_for_throw
	_dagger_left.visible = (_current_mode == WeaponMode.ICE_DUAL_DAGGERS)
	if is_instance_valid(_giant_dagger_right):
		_giant_dagger_right.visible = show_giant
	_shield_left.visible = show_shield
	_axe_right.visible = (_current_mode == WeaponMode.ICE_AXE)
	if is_instance_valid(_shield_aura_root):
		_shield_aura_root.visible = show_shield
	if is_instance_valid(_shield_sparkles):
		_shield_sparkles.emitting = show_shield
	if is_instance_valid(_shield_light):
		_shield_light.visible = show_shield


func _apply_procedural_pose_to_skeleton(skel: Skeleton3D) -> void:
	if skel == null:
		return
	if _lock_hips_xz:
		if _hips_bone_idx == -2:
			_hips_bone_idx = skel.find_bone(&"hips")
		if _hips_bone_idx >= 0:
			var hp: Vector3 = skel.get_bone_pose_position(_hips_bone_idx)
			skel.set_bone_pose_position(_hips_bone_idx, Vector3(0.0, hp.y, 0.0))
	if _bone_pose_overrides.is_empty() and _bone_pose_offsets_deg.is_empty():
		return
	for bone_name: StringName in _bone_pose_overrides:
		var idx: int = _bone_idx_cache.get(bone_name, -2)
		if idx == -2:
			idx = skel.find_bone(bone_name)
			_bone_idx_cache[bone_name] = idx
		if idx >= 0:
			skel.set_bone_pose_rotation(idx, _bone_pose_overrides[bone_name])
	for bone_name: StringName in _bone_pose_offsets_deg:
		var idx: int = _bone_idx_cache.get(bone_name, -2)
		if idx == -2:
			idx = skel.find_bone(bone_name)
			_bone_idx_cache[bone_name] = idx
		if idx < 0:
			continue
		var euler_deg: Vector3 = _bone_pose_offsets_deg[bone_name]
		var delta_rot: Quaternion = Quaternion.from_euler(Vector3(
			deg_to_rad(euler_deg.x),
			deg_to_rad(euler_deg.y),
			deg_to_rad(euler_deg.z)
		))
		var cur_rot: Quaternion = skel.get_bone_pose_rotation(idx)
		skel.set_bone_pose_rotation(idx, cur_rot * delta_rot)


class _BonePoseModifier extends SkeletonModifier3D:
	var vfx_owner: FrostguardJarlVfx

	func _process_modification() -> void:
		if is_instance_valid(vfx_owner):
			vfx_owner._apply_procedural_pose_to_skeleton(get_skeleton())


func _configure_body_meshes() -> void:
	var body_ice_mat := _create_ice_material(body_crystal_emission, 2.4, 4.4)
	var vcol_mat_cache: Dictionary[Material, StandardMaterial3D] = {}
	_phase1_armor_meshes.clear()
	_phase1_armor_orig_mats.clear()
	_phase1_cloth_meshes.clear()
	for child: Node in _skeleton.get_children():
		var mesh_inst := child as MeshInstance3D
		if mesh_inst == null:
			continue
		var m_name := StringName(mesh_inst.name)
		if PHASE2_REPLACED_CLOTH_MESHES.has(m_name):
			_phase1_cloth_meshes.append(mesh_inst)
		if m_name == BODY_CRYSTAL_MESH:
			mesh_inst.material_override = body_ice_mat
			_phase1_armor_meshes[m_name] = mesh_inst
			_phase1_armor_orig_mats[m_name] = body_ice_mat
			continue
		if NO_SHADOW_MESHES.has(m_name):
			mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if m_name == &"Frostguard_Eyes" and mesh_inst.mesh != null and mesh_inst.mesh.get_surface_count() > 0:
				var eye_src := mesh_inst.mesh.surface_get_material(0) as StandardMaterial3D
				if eye_src != null:
					var eye_mat := eye_src.duplicate() as StandardMaterial3D
					eye_mat.albedo_color = Color(1.0, 0.62, 0.08, 1.0)
					eye_mat.emission_enabled = true
					eye_mat.emission = Color(1.0, 0.48, 0.04, 1.0)
					eye_mat.emission_energy_multiplier = 2.0
					mesh_inst.material_override = eye_mat
		if mesh_inst.mesh != null and mesh_inst.mesh.get_surface_count() > 0:
			var arrs := mesh_inst.mesh.surface_get_arrays(0)
			if arrs.size() > Mesh.ARRAY_COLOR and arrs[Mesh.ARRAY_COLOR] != null:
				var src_mat := mesh_inst.mesh.surface_get_material(0) as StandardMaterial3D
				if src_mat != null:
					var fixed_mat: StandardMaterial3D = vcol_mat_cache.get(src_mat, null)
					if fixed_mat == null:
						fixed_mat = src_mat.duplicate() as StandardMaterial3D
						fixed_mat.vertex_color_use_as_albedo = true
						fixed_mat.vertex_color_is_srgb = true
						vcol_mat_cache[src_mat] = fixed_mat
					mesh_inst.material_override = fixed_mat
		if PHASE2_ARMOR_MESH_ROLES.has(m_name):
			_phase1_armor_meshes[m_name] = mesh_inst
			_phase1_armor_orig_mats[m_name] = mesh_inst.material_override


func _ensure_phase2_assets_and_addons() -> void:
	if _skeleton == null or _rig_root == null:
		return
	_ensure_phase2_materials()
	if not _p2_addon_meshes.is_empty():
		return

	var addon_scene := PHASE2_ADDONS_SCENE.instantiate() as Node3D
	if addon_scene == null:
		return
	var skel_to_rig := _compute_relative_transform(_skeleton, _rig_root)

	for child: Node in addon_scene.find_children("*", "MeshInstance3D", true, false):
		var src_mi := child as MeshInstance3D
		if src_mi == null or src_mi.mesh == null:
			continue
		var mesh_name := StringName(src_mi.name)
		if not PHASE2_ADDON_SPECS.has(mesh_name):
			continue
		var spec: Dictionary = PHASE2_ADDON_SPECS[mesh_name]
		var bone_name: StringName = spec[&"bone"]
		var role: StringName = spec[&"role"]
		var bone_idx: int = _skeleton.find_bone(bone_name)
		if bone_idx < 0:
			continue

		var attach := _get_or_create_p2_bone_attachment(bone_name)
		var bone_rest_in_rig: Transform3D = skel_to_rig * _skeleton.get_bone_global_rest(bone_idx)
		var src_xform_in_root: Transform3D = _compute_relative_transform(src_mi, addon_scene)
		var local_xform: Transform3D = bone_rest_in_rig.affine_inverse() * src_xform_in_root

		var dst_mi := MeshInstance3D.new()
		dst_mi.name = String(mesh_name)
		dst_mi.mesh = src_mi.mesh
		dst_mi.material_override = _get_phase2_material_for_role(role)
		dst_mi.visible = false
		if role == &"rune" or role == &"halo":
			dst_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		if mesh_name == &"P2_Chest_Halo":
			# Bọc trục pivot theo đúng mặt phẳng vòng hào quang (local Z vuông góc vòng, local Y hướng thẳng lên) để xoay & bồng bềnh chuẩn tuyệt đối.
			var halo_pivot := Node3D.new()
			halo_pivot.name = "Phase2HaloPivot"
			halo_pivot.transform = local_xform
			attach.add_child(halo_pivot)
			dst_mi.transform = Transform3D.IDENTITY
			halo_pivot.add_child(dst_mi)
			_p2_halo_mesh = dst_mi
			_p2_halo_base_y = 0.0
		else:
			dst_mi.transform = local_xform
			attach.add_child(dst_mi)
		_p2_addon_meshes[mesh_name] = dst_mi

	addon_scene.free()

	# Gắn lớp hạt sao kim cương nhẹ bay quanh lớp giáp băng & ánh rim lạnh khi đang ở Phase 2.
	var chest_idx := _skeleton.find_bone(&"chest")
	if chest_idx >= 0 and _p2_aura_sparkles == null:
		var chest_attach := _get_or_create_p2_bone_attachment(&"chest")
		var chest_rest_in_rig: Transform3D = skel_to_rig * _skeleton.get_bone_global_rest(chest_idx)
		var aura_pivot := Node3D.new()
		aura_pivot.name = "Phase2IceArmorAura"
		aura_pivot.transform = chest_rest_in_rig.affine_inverse() * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.25, 0.0))
		chest_attach.add_child(aura_pivot)

		_p2_aura_sparkles = CPUParticles3D.new()
		_p2_aura_sparkles.name = "Phase2ArmorSparkles"
		_p2_aura_sparkles.amount = 16
		_p2_aura_sparkles.lifetime = 1.25
		var qm := QuadMesh.new()
		qm.size = Vector2(0.26, 0.26)
		_p2_aura_sparkles.mesh = qm
		_p2_aura_sparkles.material_override = JarlShieldMeshes.get_sparkle_material()
		_p2_aura_sparkles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_p2_aura_sparkles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_p2_aura_sparkles.emission_box_extents = Vector3(1.15, 1.45, 0.85)
		_p2_aura_sparkles.direction = Vector3.UP
		_p2_aura_sparkles.spread = 48.0
		_p2_aura_sparkles.initial_velocity_min = 0.35
		_p2_aura_sparkles.initial_velocity_max = 1.05
		_p2_aura_sparkles.gravity = Vector3(0.0, 0.35, 0.0)
		_p2_aura_sparkles.scale_amount_min = 0.45
		_p2_aura_sparkles.scale_amount_max = 1.25
		_p2_aura_sparkles.visible = false
		_p2_aura_sparkles.emitting = false
		aura_pivot.add_child(_p2_aura_sparkles)

		_p2_rim_light = OmniLight3D.new()
		_p2_rim_light.name = "Phase2GlacialRimLight"
		_p2_rim_light.light_color = Color(0.32, 0.88, 1.0)
		_p2_rim_light.omni_range = 7.2
		_p2_rim_light.light_energy = 1.25
		_p2_rim_light.shadow_enabled = false
		_p2_rim_light.position = Vector3(0.0, 0.45, 0.35)
		_p2_rim_light.visible = false
		aura_pivot.add_child(_p2_rim_light)

	# Gắn 2 vệt sao lóe mắt vàng hổ phách (tọa độ đo chính xác từ Frostguard_Eyes) và bộ dấu ấn chân/bước chân/hơi thở Phase 2.
	var head_idx := _skeleton.find_bone(&"head")
	if head_idx >= 0:
		var head_attach := _get_or_create_p2_bone_attachment(&"head")
		var head_rest_in_rig: Transform3D = skel_to_rig * _skeleton.get_bone_global_rest(head_idx)
		if _eye_flare_l == null:
			_ensure_amber_eye_flare_material()
			var eye_q := QuadMesh.new()
			eye_q.size = Vector2(0.86, 0.34)
			for side_info: Array in [[&"AmberEyeFlareL", Vector3(0.208, 3.685, 0.548)], [&"AmberEyeFlareR", Vector3(-0.202, 3.685, 0.548)]]:
				var ep := Node3D.new()
				ep.name = String(side_info[0]) + "Pivot"
				ep.transform = head_rest_in_rig.affine_inverse() * Transform3D(Basis.IDENTITY, side_info[1] as Vector3)
				head_attach.add_child(ep)
				var em := MeshInstance3D.new()
				em.name = String(side_info[0])
				em.mesh = eye_q
				em.material_override = _amber_eye_flare_mat
				em.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				em.visible = false
				ep.add_child(em)
				if side_info[0] == &"AmberEyeFlareL":
					_eye_flare_l = em
				else:
					_eye_flare_r = em
		if _p2_aura_fx == null:
			_p2_aura_fx = JarlPhase2AuraFx.new()
			_p2_aura_fx.name = "JarlPhase2AuraFx"
			add_child(_p2_aura_fx)
			var owner_body := get_parent() as Node3D
			_p2_aura_fx.setup(owner_body if owner_body != null else self, head_attach, head_rest_in_rig)


static func _ensure_amber_eye_flare_material() -> void:
	if _amber_eye_flare_mat != null:
		return
	# Tạo họa tiết vệt sao ngang 4 cánh vàng hổ phách sắc nét (giữ đúng màu mắt Phase 2, không sang mắt trắng Phase 3).
	var img := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	for py: int in range(32):
		for px: int in range(64):
			var nx := (float(px) + 0.5) / 32.0 - 1.0
			var ny := (float(py) + 0.5) / 16.0 - 1.0
			var h_beam := exp(-absf(ny) * 10.5) * maxf(1.0 - absf(nx), 0.0)
			var v_beam := exp(-absf(nx) * 14.0) * maxf(1.0 - absf(ny), 0.0) * 0.72
			var core := exp(-(nx * nx * 16.0 + ny * ny * 16.0))
			var v := clampf(h_beam * 0.9 + v_beam + core * 1.15, 0.0, 1.0)
			var col := Color(1.0, 0.56, 0.06, 1.0).lerp(Color(1.0, 0.96, 0.72, 1.0), clampf(core + h_beam * 0.45, 0.0, 1.0))
			img.set_pixel(px, py, Color(col.r, col.g, col.b, v))
	var tex := ImageTexture.create_from_image(img)
	_amber_eye_flare_mat = StandardMaterial3D.new()
	_amber_eye_flare_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_amber_eye_flare_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_amber_eye_flare_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_amber_eye_flare_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_amber_eye_flare_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_amber_eye_flare_mat.billboard_keep_scale = true
	_amber_eye_flare_mat.albedo_texture = tex
	_amber_eye_flare_mat.albedo_color = Color(1.45, 1.05, 0.45, 1.0)


func _ensure_phase2_materials() -> void:
	if _p2_ice_plate_mat != null:
		return
	# Giáp chính (thay toàn bộ Frostguard_ArmorSteel): vertex_color_weight = 0 để xóa sạch màu thép đen Phase 1 thành 100% băng sapphire lấp lánh.
	_p2_ice_plate_mat = _create_ice_material(_p2_emission_strength, 0.0, 4.4)
	_p2_ice_plate_mat.set_shader_parameter(&"vertex_color_weight", 0.0)
	_p2_ice_plate_mat.set_shader_parameter(&"deep_color", Color(0.04, 0.24, 0.68, 1.0))
	_p2_ice_plate_mat.set_shader_parameter(&"core_color", Color(0.20, 0.74, 1.0, 1.0))
	_p2_ice_plate_mat.set_shader_parameter(&"edge_color", Color(0.92, 0.99, 1.0, 1.0))
	_p2_ice_plate_mat.set_shader_parameter(&"fresnel_power", 2.15)
	_p2_ice_plate_mat.set_shader_parameter(&"fresnel_strength", 1.95)
	_p2_ice_plate_mat.set_shader_parameter(&"roughness_value", 0.07)
	_p2_ice_plate_mat.set_shader_parameter(&"metallic_value", 0.12)
	_p2_ice_plate_mat.set_shader_parameter(&"shimmer_amount", 0.30)
	_p2_ice_plate_mat.set_shader_parameter(&"shimmer_speed", 2.1)
	_p2_ice_plate_mat.set_shader_parameter(&"aura_pulse", 0.28)

	# Viền giáp & ngôi sao băng ngực & thanh nẹp/nhũ băng khố: băng kim cương trắng-bạc sáng nổi bật.
	_p2_ice_trim_mat = _create_ice_material(_p2_emission_strength * 1.25, 0.0, 4.4)
	_p2_ice_trim_mat.set_shader_parameter(&"vertex_color_weight", 0.0)
	_p2_ice_trim_mat.set_shader_parameter(&"deep_color", Color(0.24, 0.64, 0.96, 1.0))
	_p2_ice_trim_mat.set_shader_parameter(&"core_color", Color(0.66, 0.93, 1.0, 1.0))
	_p2_ice_trim_mat.set_shader_parameter(&"edge_color", Color(1.0, 1.0, 1.0, 1.0))
	_p2_ice_trim_mat.set_shader_parameter(&"fresnel_power", 1.95)
	_p2_ice_trim_mat.set_shader_parameter(&"fresnel_strength", 2.15)
	_p2_ice_trim_mat.set_shader_parameter(&"roughness_value", 0.05)
	_p2_ice_trim_mat.set_shader_parameter(&"metallic_value", 0.18)
	_p2_ice_trim_mat.set_shader_parameter(&"shimmer_amount", 0.34)
	_p2_ice_trim_mat.set_shader_parameter(&"shimmer_speed", 2.4)
	_p2_ice_trim_mat.set_shader_parameter(&"aura_pulse", 0.36)

	# Dây đai X ngực & thắt lưng (thay Frostguard_Leather): tinh thể băng sapphire thẫm (100% băng, tương phản rõ trên lông trắng).
	_p2_ice_strap_mat = _create_ice_material(_p2_emission_strength * 0.85, 0.0, 4.4)
	_p2_ice_strap_mat.set_shader_parameter(&"vertex_color_weight", 0.0)
	_p2_ice_strap_mat.set_shader_parameter(&"deep_color", Color(0.02, 0.14, 0.48, 1.0))
	_p2_ice_strap_mat.set_shader_parameter(&"core_color", Color(0.10, 0.48, 0.94, 1.0))
	_p2_ice_strap_mat.set_shader_parameter(&"edge_color", Color(0.84, 0.97, 1.0, 1.0))
	_p2_ice_strap_mat.set_shader_parameter(&"fresnel_power", 2.3)
	_p2_ice_strap_mat.set_shader_parameter(&"fresnel_strength", 1.75)
	_p2_ice_strap_mat.set_shader_parameter(&"roughness_value", 0.09)
	_p2_ice_strap_mat.set_shader_parameter(&"metallic_value", 0.10)
	_p2_ice_strap_mat.set_shader_parameter(&"shimmer_amount", 0.24)
	_p2_ice_strap_mat.set_shader_parameter(&"shimmer_speed", 1.9)
	_p2_ice_strap_mat.set_shader_parameter(&"aura_pulse", 0.22)

	# Sừng Viking, sống lưng tinh thể, cụm vai trái, gai cẳng tay & vảy hông: giữ sắc độ vát cạnh vertex-color để cắt khối cực sắc.
	_p2_ice_crystal_mat = _create_ice_material(_p2_emission_strength * 1.18, 0.0, 4.5)
	_p2_ice_crystal_mat.set_shader_parameter(&"vertex_color_weight", 0.65)
	_p2_ice_crystal_mat.set_shader_parameter(&"deep_color", Color(0.03, 0.20, 0.64, 1.0))
	_p2_ice_crystal_mat.set_shader_parameter(&"core_color", Color(0.18, 0.76, 1.0, 1.0))
	_p2_ice_crystal_mat.set_shader_parameter(&"edge_color", Color(0.95, 1.0, 1.0, 1.0))
	_p2_ice_crystal_mat.set_shader_parameter(&"fresnel_power", 2.05)
	_p2_ice_crystal_mat.set_shader_parameter(&"fresnel_strength", 2.15)
	_p2_ice_crystal_mat.set_shader_parameter(&"roughness_value", 0.05)
	_p2_ice_crystal_mat.set_shader_parameter(&"metallic_value", 0.12)
	_p2_ice_crystal_mat.set_shader_parameter(&"shimmer_amount", 0.34)
	_p2_ice_crystal_mat.set_shader_parameter(&"shimmer_speed", 2.4)
	_p2_ice_crystal_mat.set_shader_parameter(&"aura_pulse", 0.34)

	# Cụm tinh thể vai phải gốc (Frostguard_IceCrystals) nâng cấp sáng lấp lánh đồng bộ với vai trái mới.
	_p2_ice_body_crystal_mat = _p2_ice_crystal_mat.duplicate() as ShaderMaterial
	_p2_ice_body_crystal_mat.set_shader_parameter(&"vertex_color_weight", 0.35)
	_p2_ice_body_crystal_mat.set_shader_parameter(&"conjure_min_y", 2.2)
	_p2_ice_body_crystal_mat.set_shader_parameter(&"conjure_max_y", 4.5)

	# Vòng hào quang băng nổi sau lưng (Option C): rực sáng lấp lánh huyền ảo.
	_p2_halo_mat = _create_ice_material(_p2_emission_strength * 1.55, -1.5, 1.5)
	_p2_halo_mat.set_shader_parameter(&"vertex_color_weight", 0.45)
	_p2_halo_mat.set_shader_parameter(&"deep_color", Color(0.16, 0.68, 1.0, 1.0))
	_p2_halo_mat.set_shader_parameter(&"core_color", Color(0.54, 0.94, 1.0, 1.0))
	_p2_halo_mat.set_shader_parameter(&"edge_color", Color(1.0, 1.0, 1.0, 1.0))
	_p2_halo_mat.set_shader_parameter(&"fresnel_power", 1.75)
	_p2_halo_mat.set_shader_parameter(&"fresnel_strength", 2.35)
	_p2_halo_mat.set_shader_parameter(&"roughness_value", 0.04)
	_p2_halo_mat.set_shader_parameter(&"shimmer_amount", 0.38)
	_p2_halo_mat.set_shader_parameter(&"shimmer_speed", 2.8)
	_p2_halo_mat.set_shader_parameter(&"aura_pulse", 0.48)

	# Khố hoàng gia 2 lớp Option A (xanh sapphire viền ngoài + xanh đêm midnight-navy lõi trong + cổ tự Algiz-Frost-Star phát sáng).
	_p2_tabard_wing_mat = StandardMaterial3D.new()
	_p2_tabard_wing_mat.albedo_color = Color(0.08, 0.28, 0.68, 1.0)
	_p2_tabard_wing_mat.roughness = 0.40
	_p2_tabard_wing_mat.metallic = 0.16
	_p2_tabard_wing_mat.rim_enabled = true
	_p2_tabard_wing_mat.rim = 0.55
	_p2_tabard_wing_mat.rim_tint = 0.85
	_p2_tabard_wing_mat.emission_enabled = true
	_p2_tabard_wing_mat.emission = Color(0.06, 0.26, 0.62, 1.0)
	_p2_tabard_wing_mat.emission_energy_multiplier = 0.34

	_p2_tabard_core_mat = StandardMaterial3D.new()
	_p2_tabard_core_mat.albedo_color = Color(0.025, 0.08, 0.26, 1.0)
	_p2_tabard_core_mat.roughness = 0.52
	_p2_tabard_core_mat.metallic = 0.08
	_p2_tabard_core_mat.rim_enabled = true
	_p2_tabard_core_mat.rim = 0.35
	_p2_tabard_core_mat.rim_tint = 0.82

	_p2_rune_mat = StandardMaterial3D.new()
	_p2_rune_mat.albedo_color = Color(0.86, 0.99, 1.0, 1.0)
	_p2_rune_mat.roughness = 0.10
	_p2_rune_mat.emission_enabled = true
	_p2_rune_mat.emission = Color(0.38, 0.94, 1.0, 1.0)
	_p2_rune_mat.emission_energy_multiplier = 2.85

	_apply_phase2_material_tuning()


func _apply_phase2_material_tuning() -> void:
	if _p2_ice_plate_mat != null:
		_p2_ice_plate_mat.set_shader_parameter(&"sparkle_strength", _p2_sparkle_strength)
		_p2_ice_plate_mat.set_shader_parameter(&"emission_strength", _p2_emission_strength)
	if _p2_ice_trim_mat != null:
		_p2_ice_trim_mat.set_shader_parameter(&"sparkle_strength", _p2_sparkle_strength * 1.25)
		_p2_ice_trim_mat.set_shader_parameter(&"emission_strength", _p2_emission_strength * 1.25)
	if _p2_ice_strap_mat != null:
		_p2_ice_strap_mat.set_shader_parameter(&"sparkle_strength", _p2_sparkle_strength * 0.92)
		_p2_ice_strap_mat.set_shader_parameter(&"emission_strength", _p2_emission_strength * 0.85)
	if _p2_ice_crystal_mat != null:
		_p2_ice_crystal_mat.set_shader_parameter(&"sparkle_strength", _p2_sparkle_strength * 1.20)
		_p2_ice_crystal_mat.set_shader_parameter(&"emission_strength", _p2_emission_strength * 1.18)
	if _p2_ice_body_crystal_mat != null:
		_p2_ice_body_crystal_mat.set_shader_parameter(&"sparkle_strength", _p2_sparkle_strength * 1.20)
		_p2_ice_body_crystal_mat.set_shader_parameter(&"emission_strength", _p2_emission_strength * 1.18)
	if _p2_halo_mat != null:
		_p2_halo_mat.set_shader_parameter(&"sparkle_strength", _p2_sparkle_strength * 1.35)
		_p2_halo_mat.set_shader_parameter(&"emission_strength", _p2_emission_strength * 1.55)


func _get_phase2_material_for_role(role: StringName) -> Material:
	match role:
		&"trim":
			return _p2_ice_trim_mat
		&"strap":
			return _p2_ice_strap_mat
		&"crystal":
			return _p2_ice_crystal_mat
		&"body_crystal":
			return _p2_ice_body_crystal_mat
		&"halo":
			return _p2_halo_mat
		&"tabard_wing":
			return _p2_tabard_wing_mat
		&"tabard_core":
			return _p2_tabard_core_mat
		&"rune":
			return _p2_rune_mat
		_:
			return _p2_ice_plate_mat


func _get_or_create_p2_bone_attachment(bone_name: StringName) -> BoneAttachment3D:
	if _p2_bone_attachments.has(bone_name):
		return _p2_bone_attachments[bone_name]
	var attach := BoneAttachment3D.new()
	attach.name = "Phase2Attach_%s" % String(bone_name).replace(".", "_")
	attach.bone_name = bone_name
	_skeleton.add_child(attach)
	_p2_bone_attachments[bone_name] = attach
	return attach


static func _compute_relative_transform(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		var n3 := cur as Node3D
		if n3 != null:
			xf = n3.transform * xf
		cur = cur.get_parent()
	return xf


func _ensure_sockets() -> void:
	if _right_socket == null:
		_right_socket = BoneAttachment3D.new()
		_right_socket.name = "IceWeaponSocketR"
		_right_socket.bone_name = RIGHT_HAND_BONE
		_skeleton.add_child(_right_socket)
	if _left_socket == null:
		_left_socket = BoneAttachment3D.new()
		_left_socket.name = "IceWeaponSocketL"
		_left_socket.bone_name = LEFT_HAND_BONE
		_skeleton.add_child(_left_socket)


func _ensure_weapon_instances() -> void:
	if _weapon_material == null:
		_weapon_material = _create_ice_material(weapon_emission, -0.62, 1.60)
		_weapon_material.set_shader_parameter(&"vertex_color_weight", 0.72)
	if _giant_dagger_material == null:
		# Chất liệu băng lấp lánh đồng bộ thiết kế Phase 1 cho đòn Đại Kiếm Chém Ngang (giữ nguyên mặt vát vertex-color).
		_giant_dagger_material = _create_ice_material(weapon_emission * 1.12, -0.62, 1.62)
		_giant_dagger_material.set_shader_parameter(&"vertex_color_weight", 0.74)
		_giant_dagger_material.set_shader_parameter(&"deep_color", Color(0.015, 0.10, 0.42, 1.0))
		_giant_dagger_material.set_shader_parameter(&"core_color", Color(0.10, 0.58, 1.0, 1.0))
		_giant_dagger_material.set_shader_parameter(&"edge_color", Color(0.90, 0.99, 1.0, 1.0))
		_giant_dagger_material.set_shader_parameter(&"fresnel_power", 2.25)
		_giant_dagger_material.set_shader_parameter(&"fresnel_strength", 1.75)
		_giant_dagger_material.set_shader_parameter(&"roughness_value", 0.06)
		_giant_dagger_material.set_shader_parameter(&"metallic_value", 0.10)
		_giant_dagger_material.set_shader_parameter(&"sparkle_strength", 1.15)
		_giant_dagger_material.set_shader_parameter(&"aura_pulse", 0.22)
		_giant_dagger_material.set_shader_parameter(&"shimmer_amount", 0.22)
	if _shield_material == null:
		_shield_material = _create_ice_material(shield_emission, -1.62, 1.62)
		_shield_material.set_shader_parameter(&"vertex_color_weight", 0.78)
		_shield_material.set_shader_parameter(&"fresnel_power", 2.35)
		_shield_material.set_shader_parameter(&"fresnel_strength", 1.85)
		_shield_material.set_shader_parameter(&"shimmer_amount", 0.28)
		_shield_material.set_shader_parameter(&"sparkle_strength", shield_sparkle_strength)
		_shield_material.set_shader_parameter(&"aura_pulse", shield_aura_pulse)
	if _dagger_right == null:
		_dagger_right = _spawn_weapon(DAGGER_SCENE, _right_socket, "IceDaggerR", dagger_right_pos, dagger_right_rot_deg, dagger_scale, _weapon_material)
	if _dagger_left == null:
		_dagger_left = _spawn_weapon(DAGGER_SCENE, _left_socket, "IceDaggerL", dagger_left_pos, dagger_left_rot_deg, dagger_scale, _weapon_material)
	if _giant_dagger_right == null:
		_giant_dagger_right = _spawn_weapon(GIANT_DAGGER_SCENE, _right_socket, "IceDaggerGiantR", giant_dagger_right_pos, giant_dagger_right_rot_deg, 1.0, _giant_dagger_material)
		_giant_blade_r = _giant_dagger_right.find_child("Dagger_Blade", true, false) as Node3D
		_giant_guard_r = _giant_dagger_right.find_child("Dagger_Guard", true, false) as Node3D
	if _shield_left == null:
		_shield_left = _spawn_weapon(SHIELD_SCENE, _left_socket, "IceShieldL", shield_left_pos, shield_left_rot_deg, shield_scale * _shield_visual_multiplier, _shield_material)
		_attach_shield_sparkle_aura(_shield_left)
	if _axe_right == null:
		_axe_right = _spawn_weapon(AXE_SCENE, _right_socket, "IceAxeR", axe_right_pos, axe_right_rot_deg, axe_scale, _weapon_material)


func _spawn_weapon(scene: PackedScene, parent: Node3D, node_name: String, local_pos: Vector3, local_rot_deg: Vector3, uniform_scale: float, mat_override: ShaderMaterial) -> Node3D:
	var inst := scene.instantiate() as Node3D
	inst.name = node_name
	inst.position = local_pos
	inst.rotation_degrees = local_rot_deg
	inst.scale = Vector3.ONE * uniform_scale
	inst.visible = false
	for node: Node in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi != null:
			mi.material_override = mat_override
	parent.add_child(inst)
	return inst


## Gắn hào quang tỏa sáng nhẹ & hạt tinh thể sao 4 cánh lấp lánh bám trước mặt khiên (tắt hoàn toàn khi thu khiên).
func _attach_shield_sparkle_aura(shield_node: Node3D) -> void:
	_shield_aura_root = Node3D.new()
	_shield_aura_root.name = "ShieldSparkleAura"
	_shield_aura_root.visible = false
	shield_node.add_child(_shield_aura_root)

	_shield_halo = MeshInstance3D.new()
	_shield_halo.mesh = JarlShieldMeshes.get_shield_halo_mesh()
	_shield_halo.material_override = JarlShieldMeshes.get_shield_halo_material()
	_shield_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shield_halo.position = Vector3(0.0, 0.02, 0.24)
	_shield_aura_root.add_child(_shield_halo)

	_shield_sparkles = CPUParticles3D.new()
	_shield_sparkles.amount = 18
	_shield_sparkles.lifetime = 0.85
	var qm := QuadMesh.new()
	qm.size = Vector2(0.24, 0.24)
	_shield_sparkles.mesh = qm
	_shield_sparkles.material_override = JarlShieldMeshes.get_sparkle_material()
	_shield_sparkles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shield_sparkles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_shield_sparkles.emission_box_extents = Vector3(0.72, 1.02, 0.22)
	_shield_sparkles.position = Vector3(0.0, 0.02, 0.28)
	_shield_sparkles.direction = Vector3(0.0, 0.35, 1.0)
	_shield_sparkles.spread = 85.0
	_shield_sparkles.initial_velocity_min = 0.25
	_shield_sparkles.initial_velocity_max = 0.95
	_shield_sparkles.gravity = Vector3(0.0, 0.45, 0.0)
	_shield_sparkles.scale_amount_min = 0.45
	_shield_sparkles.scale_amount_max = 1.25
	_shield_sparkles.emitting = false
	_shield_aura_root.add_child(_shield_sparkles)

	_shield_light = OmniLight3D.new()
	_shield_light.light_color = Color(0.36, 0.88, 1.0)
	_shield_light.omni_range = 4.8
	_shield_light.light_energy = 1.45
	_shield_light.shadow_enabled = false
	_shield_light.position = Vector3(0.0, 0.05, 0.65)
	_shield_light.visible = false
	_shield_aura_root.add_child(_shield_light)


func _update_shield_aura_intensity(boost: float) -> void:
	if is_instance_valid(_shield_light):
		_shield_light.light_energy = 1.45 + boost * 1.15
		_shield_light.omni_range = 4.8 + boost * 0.9
	if is_instance_valid(_shield_halo):
		var sc := 1.0 + clampf(boost * 0.14, 0.0, 0.65)
		_shield_halo.scale = Vector3(sc, sc, 1.0)


func _set_all_weapon_param(param: StringName, val: Variant) -> void:
	if _weapon_material != null:
		_weapon_material.set_shader_parameter(param, val)
	if _giant_dagger_material != null:
		_giant_dagger_material.set_shader_parameter(param, val)
	if _shield_material != null:
		_shield_material.set_shader_parameter(param, val)


func _create_ice_material(emission: float, min_y: float, max_y: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = ICE_SHADER
	mat.set_shader_parameter(&"emission_strength", emission)
	mat.set_shader_parameter(&"conjure_min_y", min_y)
	mat.set_shader_parameter(&"conjure_max_y", max_y)
	mat.set_shader_parameter(&"conjure_progress", 1.0)
	return mat


func _set_conjure_progress(value: float) -> void:
	_set_all_weapon_param(&"conjure_progress", value)


func _ensure_phase2_blink_nodes() -> void:
	if _p2_afterimage_pool == null:
		_p2_afterimage_pool = JarlPhase2AfterimagePool.new()
		_p2_afterimage_pool.name = "JarlPhase2AfterimagePool"
		add_child(_p2_afterimage_pool)
		_p2_afterimage_pool.setup(_rig_root.scale if is_instance_valid(_rig_root) else Vector3(1.02, 1.02, 1.02))
	if _p2_blink_fx == null:
		_p2_blink_fx = JarlPhase2BlinkFx.new()
		_p2_blink_fx.name = "JarlPhase2BlinkFx"
		add_child(_p2_blink_fx)


func _ensure_giant_dagger_energy_nodes() -> void:
	var host_blade: Node3D = _giant_blade_r if is_instance_valid(_giant_blade_r) else _dagger_right
	if _giant_energy_root != null or not is_instance_valid(host_blade):
		return
	_giant_energy_root = Node3D.new()
	_giant_energy_root.name = &"GiantDaggerEnergyAura"
	_giant_energy_root.visible = false
	host_blade.add_child(_giant_energy_root)

	_giant_energy_shell_mat = ShaderMaterial.new()
	_giant_energy_shell_mat.shader = GIANT_BLADE_ENERGY_SHADER
	_giant_energy_shell_mat.set_shader_parameter(&"layer_role", 0.0)
	_giant_energy_shell_mat.set_shader_parameter(&"charge_level", 0.0)
	_giant_energy_shell_mat.set_shader_parameter(&"pulse_flash", 0.0)
	_giant_energy_shell_mat.set_shader_parameter(&"condense_progress", 0.0)

	var y_top := 1.38 if is_instance_valid(_giant_blade_r) else 1.60
	var y_bot := 0.04 if is_instance_valid(_giant_blade_r) else -0.04
	var shell_mi := MeshInstance3D.new()
	shell_mi.name = &"BladeEnergyShell"
	shell_mi.mesh = _build_blade_energy_shell_mesh(0.25, 0.14, 0.03, y_bot, y_top, 10)
	shell_mi.material_override = _giant_energy_shell_mat
	shell_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_giant_energy_root.add_child(shell_mi)

	_giant_energy_ribbon_mat = ShaderMaterial.new()
	_giant_energy_ribbon_mat.shader = GIANT_BLADE_ENERGY_SHADER
	_giant_energy_ribbon_mat.set_shader_parameter(&"layer_role", 1.0)
	_giant_energy_ribbon_mat.set_shader_parameter(&"charge_level", 0.0)
	_giant_energy_ribbon_mat.set_shader_parameter(&"pulse_flash", 0.0)
	_giant_energy_ribbon_mat.set_shader_parameter(&"condense_progress", 0.0)

	var ribbon_mi := MeshInstance3D.new()
	ribbon_mi.name = &"BladeEnergySpiralRibbon"
	ribbon_mi.mesh = _build_blade_energy_shell_mesh(0.42, 0.25, 0.06, y_bot - 0.02, y_top + 0.06, 12)
	ribbon_mi.material_override = _giant_energy_ribbon_mat
	ribbon_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_giant_energy_root.add_child(ribbon_mi)

	_giant_energy_sparks = CPUParticles3D.new()
	_giant_energy_sparks.name = &"BladeEnergySparks"
	_giant_energy_sparks.amount = 18
	_giant_energy_sparks.lifetime = 0.55
	var sq := QuadMesh.new()
	sq.size = Vector2(0.18, 0.18)
	_giant_energy_sparks.mesh = sq
	_giant_energy_sparks.material_override = JarlShieldMeshes.get_sparkle_material()
	_giant_energy_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_giant_energy_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_giant_energy_sparks.emission_box_extents = Vector3(0.28, (y_top - y_bot) * 0.45, 0.18)
	_giant_energy_sparks.position = Vector3(0.0, (y_top + y_bot) * 0.5, 0.0)
	_giant_energy_sparks.direction = Vector3(0.0, 1.0, 0.0)
	_giant_energy_sparks.spread = 32.0
	_giant_energy_sparks.initial_velocity_min = 0.9
	_giant_energy_sparks.initial_velocity_max = 2.4
	_giant_energy_sparks.gravity = Vector3.ZERO
	_giant_energy_sparks.scale_amount_min = 0.45
	_giant_energy_sparks.scale_amount_max = 1.25
	_giant_energy_sparks.emitting = false
	_giant_energy_root.add_child(_giant_energy_sparks)

	_giant_energy_light = OmniLight3D.new()
	_giant_energy_light.name = &"BladeEnergyLight"
	_giant_energy_light.light_color = Color(0.22, 0.80, 1.0)
	_giant_energy_light.omni_range = 6.5
	_giant_energy_light.light_energy = 0.0
	_giant_energy_light.shadow_enabled = false
	_giant_energy_light.position = Vector3(0.0, (y_top + y_bot) * 0.5, 0.0)
	_giant_energy_light.visible = false
	_giant_energy_root.add_child(_giant_energy_light)


## Dựng vỏ năng lượng vát nhọn ôm dọc thân lưỡi dao băng (local Y từ y_min -> y_max, UV.y = 0..1 chuôi -> mũi).
static func _build_blade_energy_shell_mesh(
	rx_base: float,
	rz_base: float,
	r_tip: float,
	y_min: float,
	y_max: float,
	radial_segs: int
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const RINGS: int = 8
	for r_i: int in range(RINGS):
		var v0 := float(r_i) / float(RINGS)
		var v1 := float(r_i + 1) / float(RINGS)
		var y0 := lerpf(y_min, y_max, v0)
		var y1 := lerpf(y_min, y_max, v1)
		# Phình nhẹ giữa lưỡi rồi vuốt sắc nhọn về mũi dao cho ôm khít hình dáng ice_dagger_makeshift.
		var prof0 := sin(clampf(v0 * 0.92 + 0.08, 0.0, 1.0) * PI * 0.85)
		var prof1 := sin(clampf(v1 * 0.92 + 0.08, 0.0, 1.0) * PI * 0.85)
		var sx0 := lerpf(r_tip, rx_base, pow(prof0, 0.65))
		var sz0 := lerpf(r_tip, rz_base, pow(prof0, 0.65))
		var sx1 := lerpf(r_tip, rx_base, pow(prof1, 0.65))
		var sz1 := lerpf(r_tip, rz_base, pow(prof1, 0.65))
		for s: int in range(radial_segs):
			var u0 := float(s) / float(radial_segs)
			var u1 := float(s + 1) / float(radial_segs)
			var a0 := u0 * TAU
			var a1 := u1 * TAU
			var p00 := Vector3(cos(a0) * sx0, y0, sin(a0) * sz0)
			var p10 := Vector3(cos(a1) * sx0, y0, sin(a1) * sz0)
			var p11 := Vector3(cos(a1) * sx1, y1, sin(a1) * sz1)
			var p01 := Vector3(cos(a0) * sx1, y1, sin(a0) * sz1)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
	st.generate_normals()
	return st.commit()


func _ensure_dissolve_materials() -> void:
	if _dissolve_armor_mat != null:
		return
	_dissolve_armor_mat = ShaderMaterial.new()
	_dissolve_armor_mat.shader = DISSOLVE_SHADER
	_dissolve_armor_mat.set_shader_parameter(&"material_mode", 0)
	_dissolve_armor_mat.set_shader_parameter(&"sparkle_strength", _p2_sparkle_strength)
	_dissolve_armor_mat.set_shader_parameter(&"emission_strength", _p2_emission_strength)

	_dissolve_fur_mat = ShaderMaterial.new()
	_dissolve_fur_mat.shader = DISSOLVE_SHADER
	_dissolve_fur_mat.set_shader_parameter(&"material_mode", 1)
	_dissolve_fur_mat.set_shader_parameter(&"albedo_tint", Color(0.95, 0.97, 1.0, 1.0))
	_dissolve_fur_mat.set_shader_parameter(&"sparkle_strength", 1.25)

	_dissolve_tabard_mat = ShaderMaterial.new()
	_dissolve_tabard_mat.shader = DISSOLVE_SHADER
	_dissolve_tabard_mat.set_shader_parameter(&"material_mode", 2)
	_dissolve_tabard_mat.set_shader_parameter(&"albedo_tint", Color(0.06, 0.24, 0.62, 1.0))
	_dissolve_tabard_mat.set_shader_parameter(&"sparkle_strength", 1.45)

	_dissolve_eye_mat = ShaderMaterial.new()
	_dissolve_eye_mat.shader = DISSOLVE_SHADER
	_dissolve_eye_mat.set_shader_parameter(&"material_mode", 2)
	_dissolve_eye_mat.set_shader_parameter(&"albedo_tint", Color(1.0, 0.62, 0.08, 1.0))
	_dissolve_eye_mat.set_shader_parameter(&"emission_strength", 1.85)


func _apply_dissolve_to_all_meshes() -> void:
	for child: Node in _skeleton.get_children():
		var mi := child as MeshInstance3D
		if mi == null or not mi.visible:
			continue
		var m_name := StringName(mi.name)
		_dissolve_saved_mats[mi] = mi.material_override
		if m_name == &"Frostguard_Eyes":
			mi.material_override = _dissolve_eye_mat
		elif PHASE2_ARMOR_MESH_ROLES.has(m_name):
			mi.material_override = _dissolve_armor_mat
		elif mi.mesh != null and mi.mesh.get_surface_count() > 0:
			var arrs := mi.mesh.surface_get_arrays(0)
			if arrs.size() > Mesh.ARRAY_COLOR and arrs[Mesh.ARRAY_COLOR] != null:
				mi.material_override = _dissolve_fur_mat
			else:
				mi.material_override = _dissolve_tabard_mat
		else:
			mi.material_override = _dissolve_armor_mat

	for addon_name: StringName in _p2_addon_meshes:
		var addon_mi: MeshInstance3D = _p2_addon_meshes[addon_name]
		if not is_instance_valid(addon_mi) or not addon_mi.visible:
			continue
		_dissolve_saved_mats[addon_mi] = addon_mi.material_override
		var spec: Dictionary = PHASE2_ADDON_SPECS.get(addon_name, {})
		var role: StringName = spec.get(&"role", &"crystal")
		if role == &"tabard_wing" or role == &"tabard_core" or role == &"rune":
			addon_mi.material_override = _dissolve_tabard_mat
		else:
			addon_mi.material_override = _dissolve_armor_mat
