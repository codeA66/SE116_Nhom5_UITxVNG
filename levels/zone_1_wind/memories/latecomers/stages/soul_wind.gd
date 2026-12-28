class_name SoulWind
extends Node3D
## Gió đồng lòng: Khỉ Vương yếu đi thì năm người đã được cứu và người làm vườn hiện ra sau lưng cáo, cùng nhìn về Khỉ Vương,
## trả đầy linh lực. Khỉ Vương khựng lại vì nhận ra người từng nuôi mình. Sau đó họ thu thành sáu ngọn đèn bay theo cáo.
## Cáo thổi gió thì cả sáu lao ra hai bên cùng thổi: đánh bật lính, quét sạch đạn đang bay, Khỉ Vương trúng gió.
## Lần đầu mà người chơi không thổi thì họ tự thổi trước một cú để người chơi hiểu; các cú sau chỉ đi theo cú thổi của cáo.
## Gốc node ở mặt sàn, giữa sân đấu. Hiệu năng: nghe signal và Timer, không có _process.

signal gathered
signal gusted(with_player: bool)

enum Phase { WAITING, GATHERING, READY, RESTING, DONE }

## Người cuối danh sách là người làm vườn, đứng lên trước nhất
@export var souls: Array[LatecomerSoul] = []
## Luồng gió của từng người, cùng thứ tự với souls
@export var bursts: Array[WindBurstVfx] = []
@export var chime: SoulChime
@export var warmth: OmniLight3D
@export var clock: Timer
@export var lights: SoulLights
@export var hint: BlowHint

@export_group("Hiện ra")
## Máu Khỉ Vương còn bấy nhiêu phần thì mọi người tới
@export_range(0.05, 1.0, 0.01) var call_ratio: float = 0.35
## Chỗ của từng người so với cáo, cùng thứ tự với souls: x = sang phải, y = lùi về sau (m)
@export var formation: Array[Vector2] = [
	Vector2(-1.7, 0.5), Vector2(3.0, 0.9), Vector2(-0.7, 1.9), Vector2(-3.2, 1.4), Vector2(1.2, 2.2), Vector2(1.6, -0.8),
]
@export_range(0.1, 10.0, 0.05) var formation_scale: float = 1.0
## Nửa bề rộng, nửa bề dài khoảng sân được đứng, tính từ gốc node
@export var arena_half_size: Vector2 = Vector2(42.0, 20.0)
@export_range(0.02, 1.0, 0.01, "suffix:s") var arrive_interval: float = 0.15
## Đứng cho thấy mặt bấy lâu rồi mới thu thành đèn
@export_range(0.0, 10.0, 0.1, "suffix:s") var stay_time: float = 1.4
@export_range(0.0, 3.0, 0.05, "suffix:s") var slow_time: float = 0.7
@export_range(0.05, 1.0, 0.05) var slow_scale: float = 0.35
@export_range(0.0, 10.0, 0.1) var warmth_energy: float = 1.6
## Vũng sáng dưới chân giữa trận: nhỏ để không che đạn và đòn của khỉ
@export_range(0.0, 1.0, 0.05) var pool_size: float = 0.4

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

var _phase: Phase = Phase.WAITING
var _king: GardenKingEncounter
var _player: Player
var _led_once: bool = false
var _fold: Tween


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
	_light_warmth()
	var way: Vector3 = _way_to_king()
	var center: Vector3 = _player.global_position
	for i: int in souls.size():
		if _phase != Phase.GATHERING:
			return
		var spot: Vector3 = _spot(i, center, way)
		souls[i].arrive(spot, spot + way, pool_size)
		chime.play_note(i)
		if i == souls.size() - 1:
			_king.leader.recognize(spot)
		var tween: Tween = create_tween()
		tween.tween_interval(arrive_interval)
		await tween.finished
	if not souls[-1].lamp.lit:
		await souls[-1].arrived
	if _phase != Phase.GATHERING:
		return
	_player.energy.set_current(_player.energy.get_max())
	chime.play_note(souls.size())
	_phase = Phase.READY
	clock.start(lead_wait)
	hint.offer()
	lights.light_all()
	_fold = create_tween()
	_fold.tween_interval(maxf(stay_time, 0.01))
	_fold.tween_callback(_fold_into_lights)
	gathered.emit()


## Trả sân trống cho trận đánh: người thu lại thành đèn bay theo cáo
func _fold_into_lights() -> void:
	for soul: LatecomerSoul in souls:
		soul.fold()
	lights.gather(_player)
	_dim_warmth()


func _on_player_blew() -> void:
	if _phase == Phase.READY:
		_gust(true)


func _on_clock() -> void:
	if _phase == Phase.READY and not _led_once:
		_gust(false)
	elif _phase == Phase.RESTING:
		_phase = Phase.READY
		lights.light_all()
		chime.play_note(souls.size())


func _gust(with_player: bool) -> void:
	_phase = Phase.RESTING
	_led_once = true
	clock.start(rest_time)
	if _fold:
		_fold.kill()
	_dim_warmth()
	lights.gather(_player)
	lights.refill(rest_time)
	if with_player:
		hint.withdraw()
	# Cú thổi báo trước khi cáo quay mặt theo chuột: đợi hết khung hình mới biết đang thổi về đâu
	_surge.call_deferred(with_player)
	chime.play_run(4, souls.size())
	HitStop.stop(hitstop)
	ScreenShake.add_trauma(trauma)
	_king.cancel_projectiles()
	_push_guards()
	var health: HealthComponent = _king.leader.health
	health.take_damage(mini(king_damage, health.current_health - 1))
	_player.energy.set_current(_player.energy.current + energy_back)
	gusted.emit(with_player)


## Cả sáu lao ra hai bên cáo, cùng thổi về một hướng với cáo
func _surge(with_player: bool) -> void:
	if _phase == Phase.DONE:
		return
	var way: Vector3 = _player.get_facing_direction() if with_player else _way_to_king()
	way.y = 0.0
	way = way.normalized() if way.length() > 0.05 else Vector3.FORWARD
	var center: Vector3 = _player.global_position
	for i: int in souls.size():
		var spot: Vector3 = _spot(i, center, way)
		souls[i].surge(Vector3(center.x, spot.y, center.z), spot, way)
		var tween: Tween = create_tween()
		tween.tween_interval(maxf(souls[i].surge_time, 0.01))
		tween.tween_callback(_burst.bind(bursts[i], spot, way))


func _burst(burst: WindBurstVfx, from: Vector3, way: Vector3) -> void:
	burst.global_position = from
	burst.look_at(from + way, Vector3.UP, true)
	burst.reset_physics_interpolation()
	burst.play()


## Lính trên chòi đứng cố định, không trôi theo gió được nên không đẩy
func _push_guards() -> void:
	for guard: Enemy in _king.guards:
		if not is_instance_valid(guard) or guard == _king.leader or guard.is_dead() or not guard.external_forces_enabled:
			continue
		var way: Vector3 = guard.global_position - _player.global_position
		way.y = 0.0
		if guard.wind_receiver != null and way.length() <= push_radius:
			guard.wind_receiver.push((way.normalized() if way.length() > 0.05 else Vector3.FORWARD) * push_speed)


func _on_king_died(_enemy: Enemy) -> void:
	_phase = Phase.DONE
	clock.stop()
	if _fold:
		_fold.kill()
	hint.withdraw()
	lights.scatter()
	_dim_warmth()


func _way_to_king() -> Vector3:
	var way: Vector3 = _king.leader.global_position - _player.global_position
	way.y = 0.0
	return way.normalized() if way.length() > 0.05 else Vector3.FORWARD


## Chỗ của một người khi đội hình ở center, cùng nhìn về way; sát tường thì ép vào trong sân
func _spot(index: int, center: Vector3, way: Vector3) -> Vector3:
	var place: Vector2 = formation[index] * formation_scale
	var at: Vector3 = to_local(center + way.cross(Vector3.UP) * place.x - way * place.y)
	at.x = clampf(at.x, -arena_half_size.x, arena_half_size.x)
	at.z = clampf(at.z, -arena_half_size.y, arena_half_size.y)
	at.y = 0.0
	return to_global(at)


func _light_warmth() -> void:
	warmth.global_position = Vector3(_player.global_position.x, global_position.y + 2.2, _player.global_position.z)
	warmth.reset_physics_interpolation()
	warmth.light_energy = 0.0
	warmth.show()
	create_tween().tween_property(warmth, ^"light_energy", warmth_energy, 1.0)


func _dim_warmth() -> void:
	if not warmth.visible:
		return
	var tween: Tween = create_tween()
	tween.tween_property(warmth, ^"light_energy", 0.0, 0.8)
	tween.tween_callback(warmth.hide)
