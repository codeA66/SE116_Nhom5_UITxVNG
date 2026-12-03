class_name AvalancheYeti
extends WildEnemy
## Yeti tuyết lở (quái thường): tầm trung thì nhảy đập (LeapAttack), xa thì bốc cục băng ném (ProjectileAttack).
## Clip lấy từ GLB (Idle, Walk, LeapSlam, IceThrow, Roar...); Hurt / Death dựng bằng code vì model không có.
## State gọi Walk hay Run đều ra dáng Walk, nhịp bước theo tốc độ thật để chân không trượt trên sàn.

const WALK_CLIP := &"Walk"
const IDLE_CLIP := &"Idle"

@export_group("Locomotion")
## Tốc độ (m/s) ứng với nhịp bước gốc của clip Walk; 0 = lấy max_speed của MovementStats
@export var walk_reference_speed: float = 0.0
## Dưới tốc độ này (m/s) coi là đứng yên và chuyển về Idle
@export var stand_speed: float = 0.15
## Giới hạn nhịp bước khi bị đẩy nhanh
@export var max_walk_scale: float = 2.0

@export_group("Animation")
@export var skin: Node3D
## Tên node gốc rig trong GLB, dùng để nghiêng cả thân cho Hurt / Death
@export var rig_root_name: StringName = &"Yeti"
@export var hurt_tilt: float = 0.25
@export var hurt_time: float = 0.4
@export var death_tilt: float = 1.45
@export var death_time: float = 0.8
## Nâng gốc rig lúc ngã (m): xoay quanh gót chân làm lưng / bờm lún xuống sàn nếu không nâng
@export var death_lift: float = 1.17

var _locomotion: bool = false


func _ready() -> void:
	assert(skin != null, "AvalancheYeti chưa gán skin")
	_build_animations()
	super()


func _pre_state_update(delta: float) -> void:
	super(delta)
	if _locomotion:
		_update_locomotion()


func play_anim(clip: StringName) -> void:
	_locomotion = clip == EnemyState.ANIM_WALK or clip == EnemyState.ANIM_RUN
	if _locomotion:
		_update_locomotion()
		return
	super(clip)


func play_action(clip: StringName, speed: float = 1.0, blend: float = -1.0) -> void:
	_locomotion = false
	super(clip, speed, blend)


## Thân nặng: không bị đẩy lùi, không trượt vũng băng của chính mình
func resists_knockback() -> bool:
	return true


func _update_locomotion() -> void:
	var flat: float = Vector2(velocity.x, velocity.z).length()
	if flat < stand_speed:
		super.play_anim(IDLE_CLIP)
		_anim.speed_scale = 1.0
		return
	var reference: float = walk_reference_speed if walk_reference_speed > 0.0 else movement.max_speed
	super.play_anim(WALK_CLIP)
	# Gán sau super: WildEnemy.play_anim đặt lại speed_scale
	_anim.speed_scale = clampf(flat / maxf(reference, 0.01), 0.0, max_walk_scale)


func _build_animations() -> void:
	var source: AnimationPlayer = skin.find_child("AnimationPlayer", true, false) as AnimationPlayer
	assert(source != null, "Model yeti thiếu AnimationPlayer")
	# Đường dẫn track của GLB tính từ gốc skin, dùng chung gốc này cho clip dựng thêm
	_anim.root_node = _anim.get_path_to(skin)
	var library: AnimationLibrary = AnimationLibrary.new()
	for clip_name: StringName in source.get_animation_list():
		library.add_animation(clip_name, source.get_animation(clip_name).duplicate() as Animation)
	for looped: StringName in [IDLE_CLIP, WALK_CLIP]:
		if library.has_animation(looped):
			_make_loop(library.get_animation(looped))
	var rig: Node3D = skin.find_child(String(rig_root_name), true, false) as Node3D
	if rig:
		# Tư thế đứng lấy từ khung đầu Idle: rest của GLB khác dáng đứng nên lấy rest thì vừa trúng đòn đã lún chân
		var rig_path: NodePath = skin.get_path_to(rig)
		var stand: Vector3 = rig.position
		var rest: Vector3 = rig.rotation
		var idle: Animation = library.get_animation(IDLE_CLIP) if library.has_animation(IDLE_CLIP) else null
		if idle:
			var pos_track: int = idle.find_track(rig_path, Animation.TYPE_POSITION_3D)
			if pos_track != -1:
				stand = idle.position_track_interpolate(pos_track, 0.0)
			var rot_track: int = idle.find_track(rig_path, Animation.TYPE_ROTATION_3D)
			if rot_track != -1:
				rest = idle.rotation_track_interpolate(rot_track, 0.0).get_euler()
		var path: NodePath = NodePath("%s:rotation" % rig_path)
		library.add_animation(&"Hurt", _tilt_clip(path, hurt_time, [rest, rest + Vector3(-hurt_tilt, 0, 0), rest]))
		var death: Animation = _tilt_clip(path, death_time, [rest, rest + Vector3(-0.15, 0, 0), rest + Vector3(death_tilt, 0, 0)])
		var lift: int = death.add_track(Animation.TYPE_VALUE)
		death.track_set_path(lift, NodePath("%s:position" % rig_path))
		death.track_insert_key(lift, 0.0, stand)
		death.track_insert_key(lift, death_time * 0.25, stand)
		death.track_insert_key(lift, death_time, stand + Vector3.UP * death_lift)
		if idle:
			_freeze_limbs(death, idle, rig_path)
		library.add_animation(&"Death", death)
	_anim.add_animation_library(&"", library)


## Giữ tay chân ở dáng khung đầu Idle suốt clip: không thì dáng ngã tuỳ đòn trước đó và độ nâng death_lift lúc đủ lúc lún
func _freeze_limbs(clip: Animation, idle: Animation, skip: NodePath) -> void:
	for track: int in idle.get_track_count():
		var path: NodePath = idle.track_get_path(track)
		if path == skip:
			continue
		var kind: Animation.TrackType = idle.track_get_type(track)
		var value: Variant
		match kind:
			Animation.TYPE_POSITION_3D: value = idle.position_track_interpolate(track, 0.0)
			Animation.TYPE_ROTATION_3D: value = idle.rotation_track_interpolate(track, 0.0)
			Animation.TYPE_SCALE_3D: value = idle.scale_track_interpolate(track, 0.0)
			_: continue
		var copy: int = clip.add_track(kind)
		clip.track_set_path(copy, path)
		clip.track_insert_key(copy, 0.0, value)


## Importer cộng thêm 1 frame vào độ dài clip lặp: cắt về khoá cuối để vòng lặp không khựng
func _make_loop(clip: Animation) -> void:
	clip.loop_mode = Animation.LOOP_LINEAR
	var last_key: float = 0.0
	for track: int in clip.get_track_count():
		var keys: int = clip.track_get_key_count(track)
		if keys > 0:
			last_key = maxf(last_key, clip.track_get_key_time(track, keys - 1))
	if last_key > 0.0:
		clip.length = last_key


func _tilt_clip(path: NodePath, length: float, values: Array[Vector3]) -> Animation:
	var clip: Animation = Animation.new()
	clip.length = length
	var track: int = clip.add_track(Animation.TYPE_VALUE)
	clip.track_set_path(track, path)
	clip.track_insert_key(track, 0.0, values[0])
	clip.track_insert_key(track, length * 0.25, values[1])
	clip.track_insert_key(track, length, values[2])
	return clip
