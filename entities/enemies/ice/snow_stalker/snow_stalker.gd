class_name SnowStalker
extends "res://entities/enemies/_base/enemy.gd"
## Thú săn tuyết sâu: dùng signal area_entered/exited nghe vùng DeepSnow (layer 11) để tăng tốc trong tuyết,
## đối lập với Player bị chậm khi đi vào tuyết sâu.

signal snow_state_changed(in_snow: bool)

const StalkerDataScript := preload("res://entities/enemies/ice/snow_stalker/snow_stalker_data.gd")
const DeepSnowScript := preload("res://objects/ice_puzzle/deep_snow/deep_snow.gd")

var stalker_data: Variant

var _snow_zones: int = 0

@onready var _snow_detector: Area3D = $SnowDetector


func _ready() -> void:
	stalker_data = data as StalkerDataScript
	assert(stalker_data != null, "%s: EnemyData phải là SnowStalkerData" % name)
	super()
	_snow_detector.area_entered.connect(_on_snow_area_entered)
	_snow_detector.area_exited.connect(_on_snow_area_exited)
	_apply_snow_speed()


func is_in_snow() -> bool:
	return _snow_zones > 0


func _on_snow_area_entered(area: Area3D) -> void:
	if area.get_script() != DeepSnowScript:
		return
	var was_in_snow: bool = _snow_zones > 0
	_snow_zones += 1
	_apply_snow_speed()
	if not was_in_snow:
		snow_state_changed.emit(true)


func _on_snow_area_exited(area: Area3D) -> void:
	if area.get_script() != DeepSnowScript:
		return
	var was_in_snow: bool = _snow_zones > 0
	_snow_zones = maxi(_snow_zones - 1, 0)
	_apply_snow_speed()
	if was_in_snow and _snow_zones == 0:
		snow_state_changed.emit(false)


func _apply_snow_speed() -> void:
	if stalker_data == null:
		return
	move_speed_scale = float(
		stalker_data.get(&"snow_speed_mult") if _snow_zones > 0 else stalker_data.get(&"normal_speed_mult")
	)
