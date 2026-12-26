class_name WindArena
extends CoopStage
## Đấu trường gió: hai tới bốn cáo hạ từng đợt quái trong một sân. Sạch đợt cuối là thắng, cả đội cùng gục là thua.
## Chơi online: chỉ máy chủ phòng cho đợt mới ra và phán thắng thua, máy khác chờ lệnh.

enum Outcome { NONE, WON, LOST }

## Mở thẳng scene thì hai người chung một bàn phím
const LOCAL_PLAYERS := 2

@export var director: WaveDirector
@export var aggro: ArenaAggro
@export var hud: ArenaHud
@export_group("Pace")
@export_range(0.0, 10.0, 0.1, "suffix:s") var start_delay: float = 1.2
@export_range(0.0, 10.0, 0.1, "suffix:s") var wave_delay: float = 1.8
## Cả đội phải cùng gục chừng này mới tính thua: chơi online, tin bạn vừa dậy có thể tới trễ
@export_range(0.0, 5.0, 0.1, "suffix:s") var lose_delay: float = 1.0
## Hạ con cuối cùng thì cả sân chậm lại một nhịp
@export var win_slow_time: float = 0.9
@export_range(0.05, 1.0, 0.05) var win_slow_scale: float = 0.3

var stats: ArenaStats
var outcome: Outcome = Outcome.NONE

var _arena_foxes: Array[ArenaFox] = []
## Những người vào trận từ đầu, kể cả người thoát giữa chừng
var _team: Array[ArenaFox] = []


func _ready() -> void:
	for fox: TwoFox in foxes:
		_arena_foxes.append(fox as ArenaFox)
	stats = ArenaStats.new(_arena_foxes)
	for fox: ArenaFox in _arena_foxes:
		fox.teammates.assign(_arena_foxes.filter(func(other: ArenaFox) -> bool: return other != fox))
		fox.downed.connect(_on_fox_downed.bind(fox))
		fox.revived.connect(_on_fox_revived.bind(fox))
	hud.bind(_arena_foxes)
	director.wave_started.connect(_on_wave_started)
	director.enemy_spawned.connect(_on_enemy_spawned)
	director.wave_cleared.connect(_on_wave_cleared)
	set_process(false)
	# Mở thẳng scene này (F6) thì không có phòng chờ nào bấm bắt đầu
	if get_tree().current_scene == self:
		for i in range(LOCAL_PLAYERS, foxes.size()):
			set_fox_present(i, false)
		set_running.call_deferred(true)


func _process(delta: float) -> void:
	stats.elapsed += delta


func set_running(on: bool) -> void:
	super(on)
	if not on:
		return
	_team = _get_present()
	if not decides_progress:
		return
	aggro.start()
	_start_wave_after(start_delay, 0)


func set_fox_present(index: int, on: bool) -> void:
	var fox := _arena_foxes[index]
	fox.set_present(on)
	hud.show_present(fox, on)
	if not on and is_processing() and decides_progress:
		aggro.refresh()
		_check_lose()


func get_hud() -> CanvasLayer:
	return hud


func is_finished() -> bool:
	return outcome != Outcome.NONE


func finish(result: Outcome) -> void:
	if is_finished():
		return
	outcome = result
	set_process(false)
	for fox: ArenaFox in _arena_foxes:
		fox.set_controls_enabled(false)
	if result == Outcome.WON:
		director.finish_off()
		HitStop.slow_motion(win_slow_time, win_slow_scale)
	finished.emit()
	hud.show_results(result == Outcome.WON, stats, _team)


func _start_wave_after(delay: float, index: int) -> void:
	await get_tree().create_timer(delay, false, true).timeout
	if is_inside_tree() and not is_finished():
		director.start_wave(index, _get_present().size())


func _on_wave_started(index: int, _team_size: int) -> void:
	hud.show_wave(index + 1, director.get_wave_count())


func _on_wave_cleared(index: int) -> void:
	if not decides_progress:
		return
	if index + 1 < director.get_wave_count():
		_start_wave_after(wave_delay, index + 1)
	else:
		finish(Outcome.WON)


func _on_enemy_spawned(_id: int, enemy: Enemy) -> void:
	enemy.hurtbox.hurt.connect(_on_enemy_hurt.bind(enemy))


func _on_enemy_hurt(info: DamageInfo, _damage_taken: int, enemy: Enemy) -> void:
	var fox := info.source as ArenaFox
	if fox and enemy.is_dead():
		stats.kills[fox] += 1


func _on_fox_downed(fox: ArenaFox) -> void:
	hud.show_downed(fox)
	if decides_progress:
		_check_lose()


func _check_lose() -> void:
	if not _is_everyone_down():
		return
	await get_tree().create_timer(lose_delay, false, true).timeout
	if is_inside_tree() and _is_everyone_down():
		finish(Outcome.LOST)


func _on_fox_revived(fox: ArenaFox) -> void:
	if fox.revive_spot.last_helper:
		stats.rescues[fox.revive_spot.last_helper] += 1
	hud.show_revived(fox)


func _get_present() -> Array[ArenaFox]:
	return _arena_foxes.filter(func(fox: ArenaFox) -> bool: return fox.is_present)


func _is_everyone_down() -> bool:
	return not _arena_foxes.any(func(fox: ArenaFox) -> bool: return fox.is_standing())
