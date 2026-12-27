extends SceneTree
## Chép clip từ source/enemy_1_clips.glb ra enemy_1_animations.tres (AnimationPlayer của quái có root_node = Model), bỏ khoá
## thừa và thêm track bật / tắt lớp sáng ở mắt và lưỡi liềm. Chạy lại sau mỗi lần chạy build_enemy_1.py:
##   godot --headless --path . -s res://assets/models/enemies/enemy_1/source/extract_enemy_1_animations.gd

const SOURCE := "res://assets/models/enemies/enemy_1/source/enemy_1_clips.glb"
const TARGET := "res://entities/enemies/palace/enemy_1/enemy_1_animations.tres"
const PREFIX := "Visual/Rig/"
const FPS := 60.0
const ROOT_BONE := "Hips"
const LOOPS: Array[StringName] = [&"Idle", &"Walk", &"Run"]
const GLOW_NAMES: Array[String] = ["EyesGlow", "BladeGlow"]
## Bỏ khoá nào mà nội suy từ hai khoá bên cạnh lệch ít hơn chừng này (rad / m): mắt không thấy khác
const ANGLE_ERROR := 0.007
const POSITION_ERROR := 0.0015
## Lúc sáng theo clip: [thời điểm, bật]. 0.45 = DashSlashData.track_time (khoá hướng), 0.16 = hết khung gây sát thương
const GLOW_KEYS: Dictionary = {
	&"DashSlash_Windup": [[0.0, false], [0.45, true]],
	&"DashSlash_Dash": [[0.0, true]],
	&"DashSlash_Slash": [[0.0, true], [0.16, false]],
}


func _init() -> void:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(ProjectSettings.globalize_path(SOURCE), state) != OK:
		push_error("Không đọc được %s, chạy build_enemy_1.py trước" % SOURCE)
		quit(1)
		return
	# Giữ cả track đứng yên: thiếu thì khớp kẹt lại ở dáng của clip trước
	var model := document.generate_scene(state, FPS, false, false)
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var library := AnimationLibrary.new()
	for clip: StringName in player.get_animation_list():
		var source := player.get_animation(clip)
		var animation := Animation.new()
		animation.length = source.length
		animation.step = 1.0 / FPS
		animation.loop_mode = Animation.LOOP_LINEAR if clip in LOOPS else Animation.LOOP_NONE
		for track: int in source.get_track_count():
			if _is_needed(source, track):
				_copy_track(source, track, animation)
		for glow: String in GLOW_NAMES:
			_add_glow_track(animation, String(model.get_path_to(model.find_child(glow, true, false))), GLOW_KEYS.get(clip, [[0.0, false]]))
		library.add_animation(clip, animation)
		print("CLIP %s %.3f s, %d track" % [clip, animation.length, animation.get_track_count()])
	var uid := ResourceLoader.get_resource_uid(TARGET)
	var error := ResourceSaver.save(library, TARGET)
	if error == OK and uid != ResourceUID.INVALID_ID:
		ResourceSaver.set_uid(TARGET, uid)
	print("EXTRACT %s" % error_string(error))
	model.free()
	quit()


## Xương chỉ xoay; riêng gốc còn dời chỗ. Track vị trí / tỉ lệ của xương khác luôn bằng dáng nghỉ nên bỏ.
func _is_needed(source: Animation, track: int) -> bool:
	match source.track_get_type(track):
		Animation.TYPE_ROTATION_3D:
			return true
		Animation.TYPE_POSITION_3D:
			return source.track_get_path(track).get_concatenated_subnames() == ROOT_BONE
	return false


func _copy_track(source: Animation, track: int, target: Animation) -> void:
	var type := source.track_get_type(track)
	var times := PackedFloat32Array()
	var values: Array = []
	for key: int in source.track_get_key_count(track):
		times.append(source.track_get_key_time(track, key))
		values.append(source.track_get_key_value(track, key))
	var added := target.add_track(type)
	target.track_set_path(added, NodePath(PREFIX + String(source.track_get_path(track))))
	for key: int in _needed_keys(times, values):
		target.track_insert_key(added, times[key], values[key])


## Chia đôi ở khoá lệch nhất cho tới khi đoạn thẳng nối hai đầu đủ sát mọi khoá ở giữa (Douglas-Peucker)
func _needed_keys(times: PackedFloat32Array, values: Array) -> Array[int]:
	var last := times.size() - 1
	var keep: Array[int] = [0]
	if last > 0 and _span(times, values, 0, last, keep) == 0 and _error(values[0], values[last]) < 1.0:
		return [0]
	if last > 0:
		keep.append(last)
	keep.sort()
	return keep


func _span(times: PackedFloat32Array, values: Array, from: int, to: int, keep: Array[int]) -> int:
	var worst := 1.0
	var split := -1
	for key: int in range(from + 1, to):
		var weight := (times[key] - times[from]) / (times[to] - times[from])
		var error := _error(_blend(values[from], values[to], weight), values[key])
		if error > worst:
			worst = error
			split = key
	if split < 0:
		return 0
	keep.append(split)
	return 1 + _span(times, values, from, split, keep) + _span(times, values, split, to, keep)


func _blend(a: Variant, b: Variant, weight: float) -> Variant:
	return (a as Quaternion).slerp(b, weight) if a is Quaternion else (a as Vector3).lerp(b, weight)


## Độ lệch chia cho mức cho phép: trên 1 là thấy được
func _error(a: Variant, b: Variant) -> float:
	if a is Quaternion:
		return (a as Quaternion).angle_to(b) / ANGLE_ERROR
	return (a as Vector3).distance_to(b) / POSITION_ERROR


func _add_glow_track(animation: Animation, path: String, keys: Array) -> void:
	var track := animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(track, NodePath(PREFIX + path + ":visible"))
	animation.track_set_interpolation_type(track, Animation.INTERPOLATION_NEAREST)
	# Liên tục chứ không rời rạc: đòn bị cắt ngang thì clip kế tiếp vẫn tắt được lớp sáng
	animation.value_track_set_update_mode(track, Animation.UPDATE_CONTINUOUS)
	for key: Array in keys:
		animation.track_insert_key(track, key[0], key[1])
