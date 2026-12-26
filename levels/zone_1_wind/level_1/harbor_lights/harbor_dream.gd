class_name HarborDream
extends Node
## Cả khu hoá ảo mộng vài giây rồi trở lại y như cũ: nắng, ánh nền và cảnh nền xa trôi dần sang bảng màu riêng.
## Chỉ sửa trên bản sao của môi trường và vật liệu nền, tài nguyên gốc dùng chung không bị đụng tới.

@export var sun: DirectionalLight3D
@export var world_environment: WorldEnvironment
## Biển mây, cụm mây, tàn tích ở xa (vật liệu shader, không ăn theo nắng)
@export var backdrop: Array[GeometryInstance3D] = []

@export_group("Màu ảo mộng")
@export var sun_color: Color = Color(0.96, 0.76, 1.0)
@export_range(0.0, 5.0, 0.01) var sun_energy: float = 1.7
@export var ambient_color: Color = Color(0.62, 0.48, 0.86)
@export_range(0.0, 4.0, 0.01) var ambient_energy: float = 1.5
@export_range(0.0, 1.0, 0.005) var bloom: float = 0.06
@export_range(0.0, 2.0, 0.01) var saturation: float = 0.95
## Màn sương phủ trời và tàn tích phía xa cho cùng một màu với biển mây
@export var haze_color: Color = Color(0.78, 0.6, 0.86)
@export_range(0.0, 1.0, 0.01) var haze_density: float = 0.88
@export_range(1.0, 500.0, 1.0, "suffix:m") var haze_begin: float = 35.0
@export_range(1.0, 1000.0, 1.0, "suffix:m") var haze_end: float = 160.0
## Màu của cảnh nền theo tên uniform; vật nào không có uniform đó thì bỏ qua
@export var backdrop_colors: Dictionary[StringName, Color] = {
	&"color_deep": Color(0.42, 0.32, 0.6),
	&"color_mid": Color(0.62, 0.47, 0.76),
	&"color_top": Color(0.88, 0.7, 0.84),
	&"color_sun": Color(1.0, 0.86, 0.78),
	&"color_horizon": Color(0.76, 0.58, 0.82),
	&"shadow_color": Color(0.38, 0.3, 0.56),
	&"mid_color": Color(0.68, 0.53, 0.8),
	&"lit_color": Color(0.74, 0.6, 0.82),
	&"rim_color": Color(1.0, 0.86, 0.8),
	&"sun_rim_color": Color(1.0, 0.86, 0.8),
	&"cloud_mist_color": Color(0.84, 0.68, 0.85),
	&"horizon_color": Color(0.76, 0.58, 0.82),
	&"horizon_mist_color": Color(0.76, 0.58, 0.82),
}

var _tween: Tween
var _backdrop_materials: Array[Material] = []


func is_playing() -> bool:
	return _tween != null and _tween.is_running()


## Chuyển màu trong enter_time, giữ hold_time, trả lại trong leave_time
func play(enter_time: float, hold_time: float, leave_time: float) -> void:
	if is_playing():
		return
	var original: Environment = world_environment.environment
	var dream: Environment = original.duplicate() as Environment
	if not dream.fog_enabled:
		dream.fog_enabled = true
		dream.fog_mode = Environment.FOG_MODE_DEPTH
		dream.fog_density = 0.0
	world_environment.environment = dream

	# Mỗi dòng: vật, thuộc tính, giá trị thường ngày, giá trị ảo mộng
	var changes: Array[Array] = [
		[sun, ^"light_color", sun.light_color, sun_color],
		[sun, ^"light_energy", sun.light_energy, sun_energy],
		[dream, ^"ambient_light_color", dream.ambient_light_color, ambient_color],
		[dream, ^"ambient_light_energy", dream.ambient_light_energy, ambient_energy],
		[dream, ^"fog_density", dream.fog_density, haze_density],
		[dream, ^"fog_light_color", dream.fog_light_color, haze_color],
		[dream, ^"fog_sky_affect", dream.fog_sky_affect, 1.0],
		[dream, ^"fog_depth_begin", dream.fog_depth_begin, haze_begin],
		[dream, ^"fog_depth_end", dream.fog_depth_end, haze_end],
		[dream, ^"glow_bloom", dream.glow_bloom, bloom],
		[dream, ^"adjustment_saturation", dream.adjustment_saturation, saturation],
	]
	for paint: ShaderMaterial in _repaint_backdrop():
		for uniform: StringName in backdrop_colors:
			var color: Variant = paint.get_shader_parameter(uniform)
			if color is Color:
				changes.append([paint, NodePath("shader_parameter/" + uniform), color, backdrop_colors[uniform]])

	_tween = create_tween().set_trans(Tween.TRANS_SINE)
	_blend(changes, 3, enter_time)
	_tween.tween_interval(hold_time)
	_blend(changes, 2, leave_time)
	_tween.tween_callback(_restore.bind(original))


## Thay vật liệu nền bằng bản sao để đổi màu; vật dùng chung vật liệu thì dùng chung bản sao
func _repaint_backdrop() -> Array[ShaderMaterial]:
	var copies: Dictionary[Material, ShaderMaterial] = {}
	_backdrop_materials.clear()
	for item: GeometryInstance3D in backdrop:
		_backdrop_materials.append(item.material_override)
		var source: Material = item.material_override
		if source == null and item is MeshInstance3D:
			source = (item as MeshInstance3D).get_active_material(0)
		if not source is ShaderMaterial:
			continue
		if not copies.has(source):
			copies[source] = source.duplicate() as ShaderMaterial
		item.material_override = copies[source]
	var paints: Array[ShaderMaterial] = []
	paints.assign(copies.values())
	return paints


func _blend(changes: Array[Array], column: int, time: float) -> void:
	for i: int in changes.size():
		var tween: Tween = _tween if i == 0 else _tween.parallel()
		tween.tween_property(changes[i][0], changes[i][1], changes[i][column], time)


func _restore(original: Environment) -> void:
	world_environment.environment = original
	for i: int in backdrop.size():
		backdrop[i].material_override = _backdrop_materials[i]
