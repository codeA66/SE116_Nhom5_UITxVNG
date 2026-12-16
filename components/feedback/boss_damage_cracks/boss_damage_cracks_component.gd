class_name BossDamageCracksComponent
extends Node
## Hiển thị mạch nứt phát sáng tăng dần khi boss mất máu, tách riêng từng phase và không đụng material gốc.

const CRACK_SHADER: Shader = preload("res://assets/shaders/character/boss_damage_cracks.gdshader")
const DEFAULT_CRACK_TEXTURE: Texture2D = preload("res://assets/vfx/shared/textures/boss_damage_cracks_map.png")
const DEFAULT_EXCLUDED: PackedStringArray = [
	"eye", "pupil", "iris", "vfx", "fx", "aura", "trail",
	"glow", "spark", "flamevfx", "flamering", "flametrail", "ember",
	"smoke", "ring", "decal", "shadow", "halo", "streak", "dust",
	"mote", "vortex", "vortices", "disc", "crown", "telegraph"
]

@export var profile: BossDamageCrackProfile
@export var model_root: Node3D
@export var health: HealthComponent

var _enemy: Enemy
var _material: ShaderMaterial
var _meshes: Array[GeometryInstance3D] = []
var _excluded_meshes: Array[GeometryInstance3D] = []
var _phase_index: int = 0
var _ceiling_hp: int = 1
var _floor_hp: int = 0
var _suppressed: bool = false
var _crack_progress: float = 0.0
var _pulse_amount: float = 0.0
var _active_color: Color = Color.WHITE
var _bound: bool = false


func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	_enemy = get_parent() as Enemy

	_material = ShaderMaterial.new()
	_material.shader = CRACK_SHADER
	_material.set_shader_parameter(&"crack_map", DEFAULT_CRACK_TEXTURE)
	add_to_group(ShaderWarmup.SOURCE_GROUP)

	# Chờ Enemy hoàn tất @onready và _ready() trước khi gắn hook & đọc health/model.
	call_deferred(&"_initialize_state")


func get_shader_warmup_sources() -> Array:
	return [_material] if _material != null else []


func set_phase_index(phase_idx: int, reset_ceiling: bool = true) -> void:
	_ensure_bound()
	_phase_index = maxi(phase_idx, 0)
	_suppressed = false
	if reset_ceiling and health != null:
		var max_hp: int = maxi(health.max_health, 1)
		_ceiling_hp = maxi(health.current_health, 1) if health.current_health > 0 else max_hp
		_ceiling_hp = maxi(_ceiling_hp, max_hp)
		_floor_hp = 0
	refresh_meshes()
	_apply_style()
	_recompute_from_health()


func set_phase_range(phase_idx: int, ceiling_hp: int, floor_hp: int = 0) -> void:
	_ensure_bound()
	_phase_index = maxi(phase_idx, 0)
	_suppressed = false
	_floor_hp = maxi(floor_hp, 0)
	_ceiling_hp = maxi(ceiling_hp, _floor_hp + 1)
	refresh_meshes()
	_apply_style()
	_recompute_from_health()


func set_suppressed(suppressed: bool) -> void:
	if _suppressed == suppressed:
		return
	_suppressed = suppressed
	_push_overlay_refresh()


func refresh_meshes() -> void:
	_ensure_bound()
	_meshes.clear()
	_excluded_meshes.clear()
	if model_root == null or not is_instance_valid(model_root):
		return
	var keywords: PackedStringArray = profile.excluded_mesh_keywords if (profile != null and not profile.excluded_mesh_keywords.is_empty()) else DEFAULT_EXCLUDED
	for node: Node in model_root.find_children("*", "GeometryInstance3D", true, false):
		var gi := node as GeometryInstance3D
		if gi == null:
			continue
		if _is_excluded_mesh(gi.name, keywords):
			_excluded_meshes.append(gi)
		else:
			_meshes.append(gi)
	_push_overlay_refresh()


func get_crack_progress() -> float:
	return _crack_progress


func get_pulse_amount() -> float:
	return _pulse_amount


func get_active_color() -> Color:
	return _active_color


func _ensure_bound() -> void:
	if _enemy == null:
		_enemy = get_parent() as Enemy
	if model_root == null and _enemy != null:
		model_root = _enemy.model
	if health == null and _enemy != null:
		health = _enemy.health
	if health != null and not health.health_changed.is_connected(_on_health_changed):
		health.health_changed.connect(_on_health_changed)
	if not _bound and _enemy != null and _enemy.is_node_ready() and _enemy.has_method(&"set_persistent_overlay_hook"):
		_bound = true
		_enemy.set_persistent_overlay_hook(_apply_persistent_overlay)


func _initialize_state() -> void:
	_ensure_bound()
	if _ceiling_hp <= 1 and health != null:
		_ceiling_hp = maxi(health.max_health, 1)
	refresh_meshes()
	_apply_style()
	_recompute_from_health()


func _on_health_changed(_current: int, _maximum: int) -> void:
	_recompute_from_health()


func _recompute_from_health() -> void:
	if health == null:
		return
	var span: float = float(maxi(_ceiling_hp - _floor_hp, 1))
	var current_in_phase: float = clampf(float(health.current_health - _floor_hp), 0.0, span)
	var hp_ratio: float = clampf(current_in_phase / span, 0.0, 1.0)
	var loss_ratio: float = clampf(1.0 - hp_ratio, 0.0, 1.0)

	var style := _current_style()
	var start_loss: float = style.start_loss_ratio if style != null else 0.20
	var crit_hp: float = style.critical_hp_ratio if style != null else 0.25
	var pulse_str: float = style.pulse_strength if style != null else 0.45
	var min_p: float = clampf(style.min_crack_progress, 0.0, 1.0) if style != null else 0.0
	var max_p: float = clampf(style.max_crack_progress, 0.0, 1.0) if style != null else 1.0
	if max_p < min_p:
		var tmp: float = min_p
		min_p = max_p
		max_p = tmp

	if health.is_dead():
		_crack_progress = 0.0
		_pulse_amount = 0.0
	elif style != null and style.progress_curve != null:
		var sampled: float = clampf(style.progress_curve.sample(loss_ratio), 0.0, 1.0)
		_crack_progress = 0.0 if (sampled <= 0.001 and min_p <= 0.001) else lerpf(min_p, max_p, sampled)
	elif style != null and style.invert_with_health:
		_crack_progress = lerpf(min_p, max_p, hp_ratio)
	elif loss_ratio <= start_loss:
		_crack_progress = 0.0
	else:
		var raw_t: float = clampf((loss_ratio - start_loss) / maxf(1.0 - start_loss, 0.001), 0.0, 1.0)
		var exponent: float = maxf(style.progression_exponent if style != null else 2.6, 0.25)
		var curved_t: float = pow(raw_t, exponent)
		_crack_progress = lerpf(min_p, max_p, curved_t)

	if _crack_progress > 0.001 and not health.is_dead() and hp_ratio <= crit_hp:
		var crit_t: float = 1.0 - clampf(hp_ratio / maxf(crit_hp, 0.001), 0.0, 1.0)
		_pulse_amount = pulse_str * clampf(0.35 + 0.65 * crit_t, 0.0, 1.0)
	else:
		_pulse_amount = 0.0

	if _material != null:
		_material.set_shader_parameter(&"crack_progress", _crack_progress)
		_material.set_shader_parameter(&"pulse_amount", _pulse_amount)
	_push_overlay_refresh()


func _apply_style() -> void:
	if _material == null:
		return
	var crack_tex: Texture2D = DEFAULT_CRACK_TEXTURE
	var custom_mask_tex: Texture2D = null
	var mode: int = BossDamageCrackProfile.MappingMode.TRIPLANAR_LOCAL
	var use_uv2: bool = false
	var mask_grayscale: bool = false
	var alpha_cutoff: float = 0.0

	if profile != null:
		if profile.crack_texture != null:
			crack_tex = profile.crack_texture
		custom_mask_tex = profile.custom_uv_mask
		mode = int(profile.mapping_mode)
		# Nếu chọn chế độ mask Blender nhưng chưa gắn ảnh mask, tự lùi về Triplanar để vẫn hiện vết nứt.
		if mode == BossDamageCrackProfile.MappingMode.CUSTOM_UV_MASK and custom_mask_tex == null:
			mode = BossDamageCrackProfile.MappingMode.TRIPLANAR_LOCAL
		use_uv2 = profile.use_uv2_for_custom_mask
		mask_grayscale = profile.custom_mask_is_grayscale
		alpha_cutoff = profile.vertex_alpha_cutoff

	_material.set_shader_parameter(&"crack_map", crack_tex)
	_material.set_shader_parameter(&"custom_mask", custom_mask_tex)
	_material.set_shader_parameter(&"mapping_mode", mode)
	_material.set_shader_parameter(&"use_uv2", use_uv2)
	_material.set_shader_parameter(&"custom_mask_is_grayscale", mask_grayscale)
	_material.set_shader_parameter(&"vertex_alpha_cutoff", alpha_cutoff)

	var style := _current_style()
	if style == null:
		return
	_active_color = style.crack_color
	_material.set_shader_parameter(&"crack_color", style.crack_color)
	_material.set_shader_parameter(&"crack_core_color", style.crack_core_color)
	_material.set_shader_parameter(&"glow_strength", style.glow_strength)
	_material.set_shader_parameter(&"core_intensity", style.core_intensity)
	_material.set_shader_parameter(&"halo_intensity", style.halo_intensity)
	_material.set_shader_parameter(&"crack_scale", style.crack_scale)
	_material.set_shader_parameter(&"crack_width", style.crack_width)
	_material.set_shader_parameter(&"pulse_speed", style.pulse_speed)
	_material.set_shader_parameter(&"scorch_darkness", style.scorch_darkness)


func _current_style() -> BossDamageCrackPhaseStyle:
	if profile == null or profile.phase_styles.is_empty():
		return null
	var idx: int = clampi(_phase_index, 0, profile.phase_styles.size() - 1)
	return profile.phase_styles[idx]


func _is_excluded_mesh(mesh_name: String, keywords: PackedStringArray) -> bool:
	for kw: String in keywords:
		if not kw.is_empty() and mesh_name.containsn(kw):
			return true
	return false


func _push_overlay_refresh() -> void:
	if _enemy != null and _enemy.has_method(&"refresh_persistent_overlay"):
		_enemy.refresh_persistent_overlay()
	else:
		_apply_persistent_overlay(null)


func _apply_persistent_overlay(fallback_outline: Material) -> void:
	if _meshes.is_empty() and _excluded_meshes.is_empty():
		return
	var show_cracks: bool = not _suppressed and _crack_progress > 0.001 and _material != null
	var main_mat: Material = _material if show_cracks else fallback_outline
	for gi: GeometryInstance3D in _meshes:
		if is_instance_valid(gi):
			gi.material_overlay = main_mat
	for ex: GeometryInstance3D in _excluded_meshes:
		if is_instance_valid(ex):
			ex.material_overlay = fallback_outline
