extends SceneTree
## Chép clip từ source/wisp_caster_clips.glb ra wisp_caster_animations.tres (AnimationPlayer của quái có root_node = Model)
## và bỏ khoá thừa. Chạy lại sau mỗi lần chạy build_wisp_caster.py:
##   godot --headless --path . -s res://assets/models/enemies/wisp_caster/source/extract_wisp_caster_animations.gd

const SOURCE := "res://assets/models/enemies/wisp_caster/source/wisp_caster_clips.glb"
const TARGET := "res://entities/enemies/palace/wisp_caster/wisp_caster_animations.tres"
const PREFIX := "Visual/WispCasterModel/"
const FPS := 60.0
## Xương được dời chỗ; các xương khác chỉ xoay
const MOVING_BONES: Array[String] = ["Hips", "Book"]
const LOOPS: Array[StringName] = [&"Idle", &"Walk", &"Run"]
## Bỏ khoá nào mà nội suy từ hai khoá bên cạnh lệch ít hơn chừng này (rad / m): mắt không thấy khác
const ANGLE_ERROR := 0.007
const POSITION_ERROR := 0.0015


func _init() -> void:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(ProjectSettings.globalize_path(SOURCE), state) != OK:
		push_error("Không đọc được %s, chạy build_wisp_caster.py trước" % SOURCE)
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
		library.add_animation(clip, animation)
		print("CLIP %s %.3f s, %d track" % [clip, animation.length, animation.get_track_count()])
	var uid := ResourceLoader.get_resource_uid(TARGET)
	var error := ResourceSaver.save(library, TARGET)
	if error == OK and uid != ResourceUID.INVALID_ID:
		ResourceSaver.set_uid(TARGET, uid)
	print("EXTRACT %s" % error_string(error))
	model.free()
	quit()


## Track vị trí / tỉ lệ của xương khác luôn bằng dáng nghỉ nên bỏ.
func _is_needed(source: Animation, track: int) -> bool:
	match source.track_get_type(track):
		Animation.TYPE_ROTATION_3D:
			return true
		Animation.TYPE_POSITION_3D:
			return source.track_get_path(track).get_concatenated_subnames() in MOVING_BONES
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
