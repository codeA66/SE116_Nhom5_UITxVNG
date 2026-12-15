class_name PyralonP3ArenaFx
extends CanvasLayer
## Điều phối chung hiệu ứng môi trường Phase 3 giữa đấu trường chính và phòng thử Lab:
## - Đốt cháy rực logo đôi cánh trên sàn (blaze_intensity trên ForgedArenaFloor).
## - Bật vệt lửa viền màn hình chảy cuộn giữ vùng giữa trong suốt để dễ né chiêu.

const SCREEN_FIRE_SHADER := preload("res://entities/bosses/fire/pyralon/phase_three/vfx/pyralon_p3_screen_fire.gdshader")
const WING_INLAY_SHADER := preload("res://levels/zone_2_fire/level_3/pyralon_arena/presentation/pyralon_wing_inlay.gdshader")
const WING_MASK: Texture2D = preload("res://assets/models/map_fire/fire_kit/pyralon_arena/textures/pyralon_wing_mask.png")

var _rect: ColorRect
var _screen_mat: ShaderMaterial
var _wing_mat: ShaderMaterial
var _active: bool = false
var _blaze_value: float = 0.0
var _screen_value: float = 0.0
var _tween: Tween


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	set_physics_process(false)
	_build_overlay()


func _build_overlay() -> void:
	_screen_mat = ShaderMaterial.new()
	_screen_mat.shader = SCREEN_FIRE_SHADER
	_screen_mat.set_shader_parameter(&"intensity", 0.0)

	_rect = ColorRect.new()
	_rect.name = &"PhaseThreeFireBorders"
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.color = Color.WHITE
	_rect.material = _screen_mat
	_rect.visible = false
	add_child(_rect)


func bind_wing_material(wing_mat: ShaderMaterial) -> void:
	_wing_mat = wing_mat
	if _wing_mat != null:
		_wing_mat.set_shader_parameter(&"blaze_intensity", _blaze_value)


func bind_arena_model(model: Node) -> ShaderMaterial:
	if model == null:
		return null
	var floor_mesh := model.find_child("ForgedArenaFloor", true, false) as MeshInstance3D
	if floor_mesh == null:
		return null
	var existing := floor_mesh.material_override as ShaderMaterial
	if existing != null and existing.shader == WING_INLAY_SHADER:
		bind_wing_material(existing)
		return existing
	var baked := floor_mesh.get_active_material(0) as StandardMaterial3D
	if baked == null or baked.albedo_texture == null:
		return null
	var wing_mat := ShaderMaterial.new()
	wing_mat.shader = WING_INLAY_SHADER
	wing_mat.set_shader_parameter(&"floor_texture", baked.albedo_texture)
	wing_mat.set_shader_parameter(&"wing_mask", WING_MASK)
	floor_mesh.material_override = wing_mat
	bind_wing_material(wing_mat)
	return wing_mat


func set_active(active: bool, instant: bool = false) -> void:
	_active = active
	if _tween != null:
		_tween.kill()
		_tween = null
	var target_val := 1.0 if active else 0.0
	if instant:
		_apply_progress(target_val)
		return
	if active and is_instance_valid(_rect):
		_rect.visible = true
	_tween = create_tween().set_ignore_time_scale()
	_tween.tween_method(_apply_progress, _screen_value, target_val, 0.45 if active else 0.65)


func is_active() -> bool:
	return _active


func get_blaze_intensity() -> float:
	return _blaze_value


func get_screen_intensity() -> float:
	return _screen_value


func _apply_progress(value: float) -> void:
	_blaze_value = clampf(value, 0.0, 1.0)
	_screen_value = _blaze_value
	if _wing_mat != null:
		_wing_mat.set_shader_parameter(&"blaze_intensity", _blaze_value)
	if _screen_mat != null:
		_screen_mat.set_shader_parameter(&"intensity", _screen_value)
	if is_instance_valid(_rect):
		_rect.visible = _screen_value > 0.004
