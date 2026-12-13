extends Node3D
## Gió chạy theo lối đi trong đền, độc lập với vị trí của Foxy.

const Segment = preload("res://objects/hub/wind_guide/wind_guide_segment.gd")
const CLEARED: StringName = &"zone.wind.cleared"
const MET: StringName = &"hub.story.jade_rabbit_met"

@export_group("Liên kết")
@export var intro: CameraCutscene
@export var rabbit: Npc
@export_group("Nhịp gió")
@export_range(0.1, 30.0) var interval_min: float = 5.0
@export_range(0.1, 30.0) var interval_max: float = 8.0
@export_range(0.2, 5.0) var speed: float = 0.6
@export_range(0.0, 3.0) var shot_delay: float = 1.2
@export_range(0.1, 4.0) var orbit_duration: float = 2.0
@export_group("Hình ảnh")
@export_range(6, 10) var leaf_count: int = 9
@export_range(1, 2) var streak_count: int = 2
@export_range(0.0, 1.0) var opacity: float = 0.94
@export_range(1.0, 5.0) var shot_scale: float = 4.0
@export var tint: Color = Color(0.48, 1.0, 0.94)

var _particles: Array[MeshInstance3D] = []
var _time: float
var _duration: float
var _cinematic: bool
var _show_hint: bool
var _talking: bool
var _orbit: Tween
var _gust: Tween

@onready var _segments: Array[Segment] = [$StairSegment, $CourtyardSegment, $GateSegment]
@onready var _timer: Timer = $GustTimer


func _ready() -> void:
	set_process(false)
	if GameState.has_flag(CLEARED):
		return
	for segment: Segment in _segments:
		_duration += segment.duration
	_build_pool()
	GameState.progress_changed.connect(_check_progress)
	rabbit.conversation_started.connect(_on_talk)
	rabbit.conversation_ended.connect(_on_leave)
	_timer.timeout.connect(_play)
	if intro.is_pending():
		intro.shot_reached.connect(_on_shot, CONNECT_ONE_SHOT)
		intro.finished.connect(_on_return, CONNECT_ONE_SHOT)
	else:
		_play()


func _process(delta: float) -> void:
	_time += delta * (1.0 if _cinematic else speed)
	var trail: float = 0.14 if _cinematic else 0.22
	var length: float = _duration * (1.0 - trail)
	for i: int in _particles.size():
		var particle: MeshInstance3D = _particles[i]
		var t: float = _time - _duration * trail * float(i) / (_particles.size() - 1)
		particle.visible = t > 0.0 and t < length
		if not particle.visible:
			continue
		var fade: float = smoothstep(0.0, 0.12, minf(t, length - t))
		var streak: bool = i < streak_count
		var size: float = (shot_scale if _cinematic else 1.35) * fade
		var local: float = t / (1.0 - trail)
		var spread: float = 1.0
		for segment: Segment in _segments:
			if local <= segment.duration:
				segment.place(particle, local / segment.duration, i * 2.4 + t * 4.5, spread, streak, size)
				break
			local -= segment.duration
			spread = segment.end_spread
	if _time >= _duration:
		set_process(false)


func _build_pool() -> void:
	# Phiến lá gấp dọc gân, dùng chung mesh và vật liệu suốt lượt chơi.
	var leaf: ImmediateMesh = ImmediateMesh.new()
	leaf.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	leaf.surface_add_vertex(Vector3(0, 0, -0.30))
	leaf.surface_add_vertex(Vector3(-0.12, 0, 0.04))
	leaf.surface_add_vertex(Vector3(0, 0.07, -0.03))
	leaf.surface_add_vertex(Vector3(0, 0, 0.26))
	leaf.surface_add_vertex(Vector3(0.12, 0, 0.04))
	leaf.surface_add_vertex(Vector3(0, 0, -0.30))
	leaf.surface_end()
	var streak: SphereMesh = SphereMesh.new()
	streak.radial_segments = 8
	streak.rings = 4
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.disable_fog = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(tint, opacity)
	material.emission_enabled = true
	material.emission = tint
	material.emission_energy_multiplier = 2.1
	for i: int in leaf_count + streak_count:
		var particle: MeshInstance3D = MeshInstance3D.new()
		# Hai nhánh khác kiểu (SphereMesh, ImmediateMesh): ép về Mesh để toán tử ba ngôi hợp kiểu
		particle.mesh = (streak as Mesh) if i < streak_count else (leaf as Mesh)
		particle.material_override = material
		particle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		particle.hide()
		add_child(particle)
		_particles.append(particle)


func _on_shot() -> void:
	if GameState.has_flag(CLEARED):
		return
	intro.custom_hold_control = true
	_orbit = create_tween()
	_orbit.tween_interval(shot_delay)
	_orbit.tween_callback(_play.bind(true))
	_orbit.tween_method(_pan, 0.0, 1.0, orbit_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_gust = create_tween()
	_gust.tween_interval(intro.data.hold_time)
	_gust.tween_callback(_play.bind(false))


func _pan(weight: float) -> void:
	if intro.is_holding():
		intro.camera.global_transform = intro.get_shot_transform(intro.data.hold_orbit_degrees * weight)
		intro.camera.fov = lerpf(intro.data.shot_fov, intro.data.push_in_fov, weight)


func _on_return() -> void:
	if _orbit:
		_orbit.kill()
	if _gust:
		_gust.kill()
	if _timer.is_stopped():
		_play()


func _play(cinematic: bool = false) -> void:
	if GameState.has_flag(CLEARED) or _talking:
		return
	_cinematic = cinematic
	_time = 0.0
	set_process(true)
	if not cinematic:
		_timer.start(maxf(_duration / speed, randf_range(minf(interval_min, interval_max), maxf(interval_min, interval_max))))


func _on_talk(_player: Player) -> void:
	_talking = true
	_show_hint = not GameState.has_flag(MET)
	_timer.stop()


func _on_leave(_player: Player) -> void:
	_talking = false
	if GameState.has_flag(CLEARED):
		return
	if _show_hint and GameState.has_flag(MET):
		_play()
	else:
		_timer.start(interval_min)


func _check_progress() -> void:
	if GameState.has_flag(CLEARED):
		_timer.stop()
		set_process(false)
		hide()
