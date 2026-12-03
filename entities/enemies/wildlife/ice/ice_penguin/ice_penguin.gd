extends Enemy
## Chim cánh cụt băng: lạch bạch đuổi theo, vào tầm thì lấy đà rồi trượt bụng húc (state BellySlide).
## Clip Idle / Walk / Windup / Slide / Recover lấy từ GLB; Hurt / Death dựng bằng code vì model không có.
## State gọi Walk hay Run đều ra dáng lạch bạch Walk, nhịp bước theo tốc độ thật để chân không trượt trên sàn.

const WALK_CLIP := &"Walk"
const IDLE_CLIP := &"Idle"

@export_group("Locomotion")
## Tốc độ (m/s) ứng với nhịp bước gốc của clip Walk; 0 = lấy max_speed của MovementStats
@export var walk_reference_speed: float = 0.0
## Dưới tốc độ này (m/s) coi là đứng yên và chuyển về Idle
@export var stand_speed: float = 0.15
## Giới hạn nhịp bước khi bị đẩy nhanh (gió, va chạm)
@export var max_walk_scale: float = 2.0

@export_group("Animation")
@export var skin: Node3D
## Độ ngửa thân khi bị đánh (rad) và thời gian clip
@export var hurt_tilt: float = 0.3
@export var hurt_time: float = 0.35
## Độ ngã nghiêng khi chết (rad) và thời gian clip
@export var death_tilt: float = 1.4
@export var death_time: float = 0.6

## State đang muốn dáng di chuyển (Walk / Run) thay vì một clip cố định
var _locomotion: bool = false


func _ready() -> void:
	assert(skin != null, "IcePenguin chưa gán skin")
	_build_animations()
	super()


func _pre_state_update(delta: float) -> void:
	super(delta)
	if _locomotion:
		_update_locomotion()


func play_anim(anim_name: StringName) -> void:
	_locomotion = anim_name == EnemyState.ANIM_WALK or anim_name == EnemyState.ANIM_RUN
	if _locomotion:
		_update_locomotion()
		return
	_anim.speed_scale = 1.0
	super(anim_name)


func play_action(anim_name: StringName, speed: float = 1.0, blend: float = -1.0) -> void:
	_locomotion = false
	_anim.speed_scale = 1.0
	super(anim_name, speed, blend)


## Đứng yên -> Idle; đang đi -> Walk với nhịp tỉ lệ tốc độ ngang thật
func _update_locomotion() -> void:
	var flat := Vector2(velocity.x, velocity.z).length()
	if flat < stand_speed:
		_anim.speed_scale = 1.0
		super.play_anim(IDLE_CLIP)
		return
	var reference := walk_reference_speed if walk_reference_speed > 0.0 else movement.max_speed
	_anim.speed_scale = clampf(flat / maxf(reference, 0.01), 0.0, max_walk_scale)
	super.play_anim(WALK_CLIP)


func _build_animations() -> void:
	var source := skin.find_child("AnimationPlayer", true, false) as AnimationPlayer
	assert(source != null, "Model chim cánh cụt thiếu AnimationPlayer")
	# Đường dẫn track của GLB tính từ gốc skin, dùng chung gốc này cho clip dựng thêm
	_anim.root_node = _anim.get_path_to(skin)
	var library := AnimationLibrary.new()
	for clip_name in source.get_animation_list():
		library.add_animation(clip_name, source.get_animation(clip_name).duplicate() as Animation)
	for looped: StringName in [IDLE_CLIP, WALK_CLIP, &"Slide"]:
		if library.has_animation(looped):
			_make_loop(library.get_animation(looped))
	var body := skin.find_child("Body", true, false) as Node3D
	if body:
		var path := NodePath("%s:rotation" % skin.get_path_to(body))
		var rest := body.rotation
		library.add_animation(&"Hurt", _tilt_clip(path, hurt_time, [rest, rest + Vector3(-hurt_tilt, 0, 0), rest]))
		library.add_animation(&"Death", _tilt_clip(path, death_time, [rest, rest + Vector3(-0.15, 0, 0), rest + Vector3(0, 0, death_tilt)]))
	_anim.add_animation_library(&"", library)


## Khung cuối của clip lặp từ Blender trùng khung đầu, nhưng importer cộng thêm 1 frame vào độ dài:
## cắt độ dài về khoá cuối để vòng lặp không khựng một nhịp
func _make_loop(clip: Animation) -> void:
	clip.loop_mode = Animation.LOOP_LINEAR
	var last_key := 0.0
	for track in clip.get_track_count():
		var keys := clip.track_get_key_count(track)
		if keys > 0:
			last_key = maxf(last_key, clip.track_get_key_time(track, keys - 1))
	if last_key > 0.0:
		clip.length = last_key


## Clip một track xoay, 3 khoá: đầu / giữa (25%) / cuối
func _tilt_clip(path: NodePath, length: float, values: Array[Vector3]) -> Animation:
	var clip := Animation.new()
	clip.length = length
	var track := clip.add_track(Animation.TYPE_VALUE)
	clip.track_set_path(track, path)
	clip.track_insert_key(track, 0.0, values[0])
	clip.track_insert_key(track, length * 0.25, values[1])
	clip.track_insert_key(track, length, values[2])
	return clip
