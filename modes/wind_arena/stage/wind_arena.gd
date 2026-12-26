class_name WindArena
extends CoopStage
## Đấu trường gió: một tới bốn cáo hạ từng đợt quái trong một sân, giữa hai đợt thì chọn nâng cấp, đợt cuối là trùm.
## Sạch đợt cuối là thắng, cả đội cùng gục là thua.
## Chơi online: chỉ máy chủ phòng cho đợt mới ra và phán thắng thua, máy khác chờ lệnh.

## Nghỉ giữa hai đợt: chỉ chủ phòng phát, các máy khác làm theo
signal break_started(index: int)
signal break_ended(index: int)
## Hiệu ứng của trận đã nạp xong, sân hiện ra
signal warmed_up

enum Outcome { NONE, WON, LOST }

## Mở thẳng scene thì hai người chung một bàn phím
const LOCAL_PLAYERS := 2
## Chỗ để quái mẫu lúc nạp trước hiệu ứng: sâu dưới sân và dưới cả lưới an toàn (m)
const WARMUP_DEPTH := 60.0

@export var director: WaveDirector
@export var aggro: ArenaAggro
@export var hud: ArenaHud
@export var draft: UpgradeDraft
## Vẽ trước hiệu ứng của cả trận lúc màn còn che, để nhát chém đầu hay lúc boss ra không khựng. Trống = bỏ qua
@export var shader_warmup: ShaderWarmupData
@export_group("Pace")
@export_range(0.0, 10.0, 0.1, "suffix:s") var start_delay: float = 1.2
## Sạch đợt rồi chờ chừng này mới hiện bảng chọn nâng cấp
@export_range(0.0, 10.0, 0.1, "suffix:s") var break_delay: float = 0.9
@export_range(0.0, 10.0, 0.1, "suffix:s") var wave_delay: float = 1.0
## Vừa được tặng quà thì chờ lâu hơn để ngắm
@export_range(0.0, 10.0, 0.1, "suffix:s") var gift_delay: float = 2.6
## Cả đội phải cùng gục chừng này mới tính thua: chơi online, tin bạn vừa dậy có thể tới trễ
@export_range(0.0, 5.0, 0.1, "suffix:s") var lose_delay: float = 1.0
@export_group("Solo")
## Chơi một mình không có ai cứu: tự dậy được mấy lần
@export_range(0, 9) var solo_revives: int = 2
@export_range(0.0, 10.0, 0.1, "suffix:s") var solo_revive_delay: float = 1.5
@export_group("Win")
## Hạ con cuối cùng thì cả sân chậm lại một nhịp
@export var win_slow_time: float = 0.9
@export_range(0.05, 1.0, 0.05) var win_slow_scale: float = 0.3

var stats: ArenaStats
var outcome: Outcome = Outcome.NONE

var _arena_foxes: Array[ArenaFox] = []
## Những người vào trận từ đầu, kể cả người thoát giữa chừng
var _team: Array[ArenaFox] = []
var _solo_revives_left: int = 0
var _wave_index: int = 0
var _is_warming: bool = false


func _ready() -> void:
	for fox: TwoFox in foxes:
		_arena_foxes.append(fox as ArenaFox)
	stats = ArenaStats.new(_arena_foxes)
	_solo_revives_left = solo_revives
	for fox: ArenaFox in _arena_foxes:
		fox.teammates.assign(_arena_foxes.filter(func(other: ArenaFox) -> bool: return other != fox))
		fox.downed.connect(_on_fox_downed.bind(fox))
		fox.revived.connect(_on_fox_revived.bind(fox))
	hud.bind(_arena_foxes)
	director.wave_started.connect(_on_wave_started)
	director.enemy_spawned.connect(_on_enemy_spawned)
	director.wave_cleared.connect(_on_wave_cleared)
	draft.finished.connect(_on_draft_finished)
	set_process(false)
	_warm_up()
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
	if not on:
		draft.remove(fox)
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
	draft.close()
	set_process(false)
	for fox: ArenaFox in _arena_foxes:
		fox.set_controls_enabled(false)
	if result == Outcome.WON:
		director.finish_off()
		HitStop.slow_motion(win_slow_time, win_slow_scale)
	finished.emit()
	hud.show_results(result == Outcome.WON, stats, _team)


## Sạch đợt: ai đang gục thì dậy, rồi mỗi người chọn một nâng cấp
func begin_break(index: int) -> void:
	if is_finished():
		return
	_wave_index = index
	# Máy người vào phòng: chủ phòng đã nghỉ thì đợt này chắc chắn sạch rồi
	director.finish_off()
	if decides_progress:
		break_started.emit(index)
	for fox: ArenaFox in _get_present():
		if fox.is_downed():
			# Không phải công của ai: bảng tổng kết không tính là một lần cứu
			fox.revive_spot.last_helper = null
			if fox.is_local:
				fox.revive()
		if fox.is_local:
			fox.upgrades.notify_wave_cleared()
	draft.open(_get_present())


## Mọi người chọn xong: phát quà của đợt vừa rồi, chủ phòng cho ra đợt kế
func end_break(index: int) -> void:
	draft.close()
	if is_finished():
		return
	if decides_progress:
		break_ended.emit(index)
	var gifts := director.get_wave(index).gifts
	for gift: ArenaUpgrade in gifts:
		for fox: ArenaFox in _arena_foxes:
			gift.on_added(fox)
		hud.show_gift(gift)
	if decides_progress:
		_start_wave_after(wave_delay if gifts.is_empty() else gift_delay, index + 1)


func _on_draft_finished() -> void:
	if decides_progress:
		end_break(_wave_index)


## Quái của mọi đợt vào sân sẵn, đứng im dưới mây: hiệu ứng mà chúng tự dựng lúc _ready (đạn, vòi rồng của boss)
## cũng được vẽ trước, không phải khai báo từng cái
func _make_warmup_cast() -> Node3D:
	var cast := Node3D.new()
	cast.process_mode = Node.PROCESS_MODE_DISABLED
	cast.position = Vector3.DOWN * WARMUP_DEPTH
	add_child(cast)
	var scenes: Array[PackedScene] = []
	for i in director.get_wave_count():
		for scene: PackedScene in director.get_wave(i).enemies:
			if scene not in scenes:
				scenes.append(scene)
				cast.add_child(scene.instantiate())
	return cast


func _warm_up() -> void:
	if shader_warmup == null:
		return
	_is_warming = true
	var cast := _make_warmup_cast()
	var warmup := ShaderWarmup.new()
	warmup.data = shader_warmup
	add_child(warmup)
	# Camera trong sân chưa chắc đã là camera đang dùng ngay khung đầu
	await warmup.run(self, get_viewport().get_camera_3d())
	warmup.queue_free()
	cast.queue_free()
	_is_warming = false
	warmed_up.emit()


func _start_wave_after(delay: float, index: int) -> void:
	if _is_warming:
		await warmed_up
	await get_tree().create_timer(delay, false, true).timeout
	if is_inside_tree() and not is_finished():
		director.start_wave(index, _get_present().size())


func _on_wave_started(index: int, _team_size: int) -> void:
	hud.show_wave(index + 1, director.get_wave_count(), director.get_wave(index).title)


func _on_wave_cleared(index: int) -> void:
	if not decides_progress:
		return
	if index + 1 < director.get_wave_count():
		await get_tree().create_timer(break_delay, false, true).timeout
		if is_inside_tree():
			begin_break(index)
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
	if _team.size() == 1 and _solo_revives_left > 0:
		_revive_alone(_team[0])
		return
	await get_tree().create_timer(lose_delay, false, true).timeout
	if is_inside_tree() and _is_everyone_down():
		finish(Outcome.LOST)


func _revive_alone(fox: ArenaFox) -> void:
	_solo_revives_left -= 1
	await get_tree().create_timer(solo_revive_delay, false, true).timeout
	if is_inside_tree() and fox.is_downed() and not is_finished():
		fox.revive()
		hud.show_second_wind(_solo_revives_left)


func _on_fox_revived(fox: ArenaFox) -> void:
	if fox.revive_spot.last_helper:
		stats.rescues[fox.revive_spot.last_helper] += 1
	hud.show_revived(fox)


func _get_present() -> Array[ArenaFox]:
	return _arena_foxes.filter(func(fox: ArenaFox) -> bool: return fox.is_present)


func _is_everyone_down() -> bool:
	return not _arena_foxes.any(func(fox: ArenaFox) -> bool: return fox.is_standing())
