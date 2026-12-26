class_name FoxVisual
extends Node3D
## Phần hình của TwoFox: vật liệu toon, đổi màu lông, chọn clip. State chỉ gọi play_*, không biết tên clip trong model.

const TOON_SHADER: Shader = preload("res://assets/shaders/character/foxy_toon.gdshader")
const FLAT_SHADER: Shader = preload("res://assets/shaders/character/foxy_flat.gdshader")
const LIBRARY: StringName = &"two_fox"

@export var fox_model: Node3D
@export var has_sword: bool = true
@export var sword_name: StringName = &"Sword"
@export var outline_color: Color = Color(0.17, 0.08, 0.05)
## Tên vật liệu trong model -> màu mới. Để trống = giữ màu gốc
@export var recolors: Dictionary[StringName, Color] = {}

@export_group("Clips")
@export var loop_clips: Array[StringName] = [&"Idle", &"Idle_Sword", &"Run", &"Run_Sword", &"Fall"]
## Clip dùng thay khi cầm kiếm
@export var sword_clips: Dictionary[StringName, StringName] = {&"Idle": &"Idle_Sword", &"Run": &"Run_Sword"}
@export var strike_clips: Array[StringName] = [&"Attack_1", &"Attack_2", &"Attack_3"]
## Lúc lưỡi kiếm quét trong từng clip: dùng chung với Player để vệt chém khớp tay như game chính
@export var clip_markers: AnimationMarkerSet = preload("res://resources/player/foxy_animation_markers.tres")
@export var brace_clip: StringName = &"PickUp"
## Dừng clip ghì ở chỗ khom thấp nhất (tỉ lệ độ dài clip)
@export_range(0.0, 1.0) var brace_pose: float = 0.45
@export var hang_clip: StringName = &"Fall"
@export var hurt_clip: StringName = &"Hurt"
@export var downed_clip: StringName = &"Death"
@export var roll_clip: StringName = &"Dodge_Roll"
@export_range(0.0, 1.0) var roll_pose: float = 0.25
@export var run_reference_speed: float = 2.4
@export var run_rate_range: Vector2 = Vector2(0.85, 1.65)
@export var blend_time: float = 0.08

var _anim: AnimationPlayer
var _rest: Transform3D
var _pivot: Vector3 = Vector3(0.0, 0.75, 0.0)
var _roll_time: float = -1.0
var _roll_length: float = 0.0
var _loop: StringName


func _ready() -> void:
	_rest = fox_model.transform
	_anim = fox_model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_install_clips()
	_apply_materials()
	var sword := fox_model.find_child(String(sword_name), true, false) as Node3D
	if sword:
		sword.visible = has_sword


func play_loop(clip: StringName) -> void:
	_loop = clip
	_play(sword_clips.get(clip, clip) if has_sword else clip)


func play_brace() -> void:
	_hold_pose(brace_clip, brace_pose)


func play_swing() -> void:
	_hold_pose(roll_clip, roll_pose)


func play_hang() -> void:
	_loop = &""
	_play(hang_clip, 1.6)


func play_hurt() -> void:
	_loop = &""
	_play(hurt_clip, 1.0, true)


func play_downed() -> void:
	_loop = &""
	_play(downed_clip, 1.0, true)


func play_strike(index: int, speed: float) -> void:
	_loop = &""
	_play(strike_clips[index % strike_clips.size()], speed, true, 0.0)


## Mốc trong clip chém thứ index (giây của clip, chưa chia tốc độ), -1 = clip không có mốc đó
func get_strike_marker(index: int, marker: StringName) -> float:
	var clip := _anim.get_animation("%s/%s" % [LIBRARY, strike_clips[index % strike_clips.size()]])
	return clip.get_marker_time(marker) if clip.has_marker(marker) else -1.0


func play_roll(length: float) -> void:
	_hold_pose(roll_clip, roll_pose)
	_roll_time = 0.0
	_roll_length = maxf(length, 0.01)


func stop_roll() -> void:
	_roll_time = -1.0
	fox_model.transform = _rest


func reset_pose() -> void:
	stop_roll()
	play_loop(&"Idle")


## TwoFox gọi mỗi khung vật lý: nhịp chân theo tốc độ thật, vòng lộn khi lăn
func update_motion(delta: float, speed: float) -> void:
	if _loop == &"Run":
		_anim.speed_scale = clampf(speed / run_reference_speed, run_rate_range.x, run_rate_range.y)
	if _roll_time < 0.0:
		return
	_roll_time += delta
	var spin := Basis(Vector3.RIGHT, TAU * minf(_roll_time / _roll_length, 1.0))
	fox_model.transform = Transform3D(spin, _pivot - spin * _pivot) * _rest


func _play(clip: StringName, speed: float = 1.0, restart: bool = false, blend: float = -1.0) -> void:
	_anim.speed_scale = 1.0
	var full := StringName("%s/%s" % [LIBRARY, clip])
	if not restart and _anim.current_animation == full and _anim.is_playing():
		return
	_anim.play(full, blend_time if blend < 0.0 else blend, speed)
	if restart:
		_anim.seek(0.0, true)


func _hold_pose(clip: StringName, ratio: float) -> void:
	_loop = &""
	_anim.speed_scale = 1.0
	var full := StringName("%s/%s" % [LIBRARY, clip])
	_anim.play(full, blend_time, 0.0)
	_anim.seek(_anim.get_animation(full).length * ratio, false)


func _install_clips() -> void:
	# Nhân bản: clip trong .glb dùng chung với Player, sửa lặp vòng ở đây không được lan sang đó
	var library := AnimationLibrary.new()
	for clip: StringName in _anim.get_animation_list():
		var animation := _anim.get_animation(clip).duplicate() as Animation
		animation.loop_mode = Animation.LOOP_LINEAR if clip in loop_clips else Animation.LOOP_NONE
		library.add_animation(clip, animation)
	_add_markers(library)
	_anim.add_animation_library(LIBRARY, library)
	_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS


## Bộ mốc còn có clip chỉ Player mới có (cầm cung): bỏ qua, không phải dữ liệu lệch
func _add_markers(library: AnimationLibrary) -> void:
	for entry: AnimationMarker in clip_markers.markers:
		if library.has_animation(entry.clip) and not library.get_animation(entry.clip).has_marker(entry.marker):
			library.get_animation(entry.clip).add_marker(entry.marker, entry.time)


func _apply_materials() -> void:
	for node: Node in fox_model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		for surface in mesh_instance.mesh.get_surface_count():
			var source := mesh_instance.get_active_material(surface) as BaseMaterial3D
			if source:
				mesh_instance.set_surface_override_material(surface, _make_material(source))


func _make_material(source: BaseMaterial3D) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	var source_name := source.resource_name
	if source_name.contains("Outline") or source_name.contains("Highlight"):
		material.shader = FLAT_SHADER
		material.set_shader_parameter(&"color", outline_color if source_name.contains("Outline") else Color.WHITE)
		return material
	material.shader = TOON_SHADER
	material.set_shader_parameter(&"albedo", recolors.get(StringName(source_name), source.albedo_color))
	return material
