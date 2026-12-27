class_name MemoryDawn
extends Node
## Đêm sang bình minh: đổi dần màu trời, ánh sáng môi trường, sương và ánh trăng. Chỉ chạy khi được gọi.

@export var moon: DirectionalLight3D
@export_range(0.1, 30.0, 0.1, "suffix:s") var rise_time: float = 5.0

@export_group("Trời sáng")
@export var sky_top: Color = Color(0.13, 0.17, 0.33)
@export var sky_horizon: Color = Color(0.62, 0.4, 0.42)
@export var ambient: Color = Color(0.62, 0.6, 0.76)
@export_range(0.0, 4.0, 0.01) var ambient_energy: float = 0.55
@export var sunlight: Color = Color(1.0, 0.83, 0.68)
@export_range(0.0, 8.0, 0.05) var sun_energy: float = 0.95


## environment phải là bản riêng của cảnh, không phải tài nguyên dùng chung
func rise(environment: Environment) -> void:
	var tween: Tween = create_tween().set_parallel()
	tween.tween_property(environment, ^"ambient_light_color", ambient, rise_time)
	tween.tween_property(environment, ^"ambient_light_energy", ambient_energy, rise_time)
	tween.tween_property(environment, ^"fog_light_color", sky_horizon, rise_time)
	var sky: ProceduralSkyMaterial = null
	if environment.sky != null:
		sky = environment.sky.sky_material as ProceduralSkyMaterial
	if sky != null:
		tween.tween_property(sky, ^"sky_top_color", sky_top, rise_time)
		tween.tween_property(sky, ^"sky_horizon_color", sky_horizon, rise_time)
		tween.tween_property(sky, ^"ground_horizon_color", sky_horizon, rise_time)
	if moon != null:
		tween.tween_property(moon, ^"light_color", sunlight, rise_time)
		tween.tween_property(moon, ^"light_energy", sun_energy, rise_time)
