class_name SoulWind
extends Node3D
## Gió đồng lòng: Khỉ Vương yếu đi thì mọi người đã được cứu hiện ra quanh cáo, trả đầy linh lực. Cáo thổi gió thì tất cả
## cùng thổi: đánh bật lính, quét sạch đạn đang bay, Khỉ Vương trúng gió. Giống lúc cùng đẩy cổng trong "Đêm đóng cổng".
## Lần đầu mà người chơi không thổi thì họ tự thổi trước một cú để người chơi hiểu; các cú sau chỉ đi theo cú thổi của cáo.
## Gốc node ở mặt sàn, giữa sân đấu. Hiệu năng: nghe signal và Timer, không có _process.

signal gathered
signal gusted(with_player: bool)

enum Phase { WAITING, GATHERING, READY, RESTING, DONE }

## Người cuối danh sách là người cầm đèn dẫn đầu, đứng về phía Khỉ Vương
@export var souls: Array[LatecomerSoul] = []
## Luồng gió của từng người, cùng thứ tự với souls
@export var bursts: Array[WindBurstVfx] = []
@export var chime: SoulChime
@export var warmth: OmniLight3D
@export var clock: Timer

@export_group("Hiện ra")
## Máu Khỉ Vương còn bấy nhiêu phần thì mọi người tới
@export_range(0.05, 1.0, 0.01) var call_ratio: float = 0.35
@export_range(1.0, 20.0, 0.1, "suffix:m") var ring_radius: float = 4.2
## Nửa bề rộng, nửa bề dài khoảng sân được đứng, tính từ gốc node
@export var arena_half_size: Vector2 = Vector2(42.0, 20.0)
@export_range(0.02, 1.0, 0.01, "suffix:s") var arrive_interval: float = 0.15
@export_range(0.0, 3.0, 0.05, "suffix:s") var slow_time: float = 0.7
@export_range(0.05, 1.0, 0.05) var slow_scale: float = 0.35
@export_range(0.0, 10.0, 0.1) var warmth_energy: float = 2.4

@export_group("Cùng thổi")
## Đợi người chơi thổi trước, quá thì tự thổi (chỉ lần đầu)
@export_range(0.1, 30.0, 0.1, "suffix:s") var lead_wait: float = 4.0
@export_range(0.1, 60.0, 0.1, "suffix:s") var rest_time: float = 5.0
@export_range(0.0, 60.0, 0.5, "suffix:m") var push_radius: float = 14.0
@export_range(0.0, 60.0, 0.5, "suffix:m/s") var push_speed: float = 16.0
## Khỉ Vương mất bấy nhiêu máu mỗi cú, không bao giờ chết vì cú này: đòn cuối là của người chơi
@export_range(0, 1000, 5) var king_damage: int = 40
@export_range(0, 10) var energy_back: int = 1
@export_range(0.0, 1.0, 0.01) var trauma: float = 0.5
@export_range(0.0, 0.5, 0.01, "suffix:s") var hitstop: float = 0.08
@export_range(0.05, 3.0, 0.05, "suffix:s") var regroup_time: float = 0.6

var _phase: Phase = Phase.WAITING
var _king: GardenKingEncounter
var _player: Player
var _led_once: bool = false


func begin(king: GardenKingEncounter) -> void:
	_king = king
	king.approached.connect(_on_approached)
	king.leader.health.health_changed.connect(_on_king_health_changed)
	king.leader.died.connect(_on_king_died, CONNECT_ONE_SHOT)
	clock.timeout.connect(_on_clock)


func is_ready_to_blow() -> bool:
	return _phase == Phase.READY


func has_gathered() -> bool:
	return _phase in [Phase.READY, Phase.RESTING]


func _on_approached(player: Player) -> void:
	_player = player
	player.wind_blast_cooldown_started.connect(_on_player_blew.unbind(1))


func _on_king_health_changed(current: int, maximum: int) -> void:
	if _phase == Phase.WAITING and is_instance_valid(_player) and current > 0 and current <= maximum * call_ratio:
		_phase = Phase.GATHERING
		_gather.call_deferred()


func _gather() -> void:
	HitStop.slow_motion(slow_time, slow_scale)
	warmth.light_energy = 0.0
	warmth.show()
	_move_warmth()
	create_tween().tween_property(warmth, ^"light_energy", warmth_energy, 1.0)
	for i: int in souls.size():
		if _phase != Phase.GATHERING:
			return
		var spot: Vector3 = _spot(i)
		souls[i].arrive(spot, _outward(spot))
		chime.play_note(i)
		var tween: Tween = create_tween()
		tween.tween_interval(arrive_interval)
		await tween.finished
	if souls[-1].lamp.lit == false:
		await souls[-1].arrived
	if _phase != Phase.GATHERING:
		return
	_player.energy.set_current(_player.energy.get_max())
	chime.play_note(souls.size())
	_phase = Phase.READY
	clock.start(lead_wait)
	gathered.emit()


func _on_player_blew() -> void:
	if _phase == Phase.READY:
		_gust(true)


func _on_clock() -> void:
	if _phase == Phase.READY and not _led_once:
		_gust(false)
	elif _phase == Phase.RESTING:
		_regroup()


func _gust(with_player: bool) -> void:
	_phase = Phase.RESTING
	_led_once = true
	clock.start(rest_time)
	for i: int in souls.size():
		var from: Vector3 = souls[i].global_position
		souls[i].bow_once()
		bursts[i].global_position = from
		bursts[i].look_at(_outward(from), Vector3.UP, true)
		bursts[i].reset_physics_interpolation()
		bursts[i].play()
	chime.play_run(4, souls.size())
	HitStop.stop(hitstop)
	ScreenShake.add_trauma(trauma)
	_king.cancel_projectiles()
	_push_guards()
	var health: HealthComponent = _king.leader.health
	health.take_damage(mini(king_damage, health.current_health - 1))
	_player.energy.set_current(_player.energy.current + energy_back)
	gusted.emit(with_player)


## Lính trên chòi đứng cố định, không trôi theo gió được nên không đẩy
func _push_guards() -> void:
	for guard: Enemy in _king.guards:
		if not is_instance_valid(guard) or guard == _king.leader or guard.is_dead() or not guard.external_forces_enabled:
			continue
		var way: Vector3 = guard.global_position - _player.global_position
		way.y = 0.0
		if guard.wind_receiver != null and way.length() <= push_radius:
			guard.wind_receiver.push((way.normalized() if way.length() > 0.05 else Vector3.FORWARD) * push_speed)


func _regroup() -> void:
	for i: int in souls.size():
		var spot: Vector3 = _spot(i)
		souls[i].move_to(spot, _outward(spot), regroup_time)
	_move_warmth()
	_phase = Phase.READY


func _on_king_died(_enemy: Enemy) -> void:
	_phase = Phase.DONE
	clock.stop()
	var tween: Tween = create_tween()
	tween.tween_property(warmth, ^"light_energy", 0.0, 1.0)
	tween.tween_callback(warmth.hide)


## Vòng tròn quanh cáo, người dẫn đầu đứng về phía Khỉ Vương; sát tường thì ép vào trong sân
func _spot(index: int) -> Vector3:
	var to_king: Vector3 = _king.leader.global_position - _player.global_position
	var front: float = atan2(to_king.x, to_king.z)
	var angle: float = front + TAU * float(index + 1) / float(souls.size())
	var at: Vector3 = to_local(_player.global_position + Vector3(sin(angle), 0.0, cos(angle)) * ring_radius)
	at.x = clampf(at.x, -arena_half_size.x, arena_half_size.x)
	at.z = clampf(at.z, -arena_half_size.y, arena_half_size.y)
	at.y = 0.0
	return to_global(at)


## Điểm để nhìn ra ngoài vòng, lưng quay về phía cáo
func _outward(from: Vector3) -> Vector3:
	var way: Vector3 = from - _player.global_position
	way.y = 0.0
	return from + (way.normalized() if way.length() > 0.05 else Vector3.FORWARD)


func _move_warmth() -> void:
	warmth.global_position = Vector3(_player.global_position.x, global_position.y + 2.2, _player.global_position.z)
	warmth.reset_physics_interpolation()
