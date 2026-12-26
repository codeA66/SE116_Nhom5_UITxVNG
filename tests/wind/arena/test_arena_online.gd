extends Node
## Chạy thật nhiều máy của Đấu trường gió trong một tiến trình, nối bằng LoopRelay có trễ. Viết TRƯỚC khi code.
##
## ===== USE CASE =====
## UC1 Một người chơi được luôn, không cần máy chủ, không gửi gói nào; gục thì tự dậy được đúng số lần cho phép.
## UC2 Bốn máy có trễ: sạch đợt thì máy nào cũng mở bảng chọn, ai chọn gì thì cả bốn máy đều thấy như nhau.
## UC3 Người đang gục được dậy khi sạch đợt.
## UC4 Sạch đợt quái thứ 3 thì cả bốn cáo có Vòng Cổ Thần ở mọi máy; vòng sáng ở máy này thì máy kia cũng thấy.
## UC5 Boss: máu, pha, số cột vỡ và chỗ đứng khớp nhau; né và trúng đòn do máy của từng người quyết định.
## UC6 Hạ boss thì mọi máy cùng thắng.
##
## ===== TEST CASE =====
## TC1 (UC1)  TC2 (UC2, UC3)  TC3 (UC4)  TC4 (UC5)  TC5 (UC6): chạy nối nhau trong một trận, 4 máy, trễ 60 ms + 30 ms.
## Tham số sau "--": solo | team để chạy riêng từng nửa; slow = mạng xấu (trễ 150 ms + 80 ms).

const ONLINE := "res://modes/wind_arena/net/wind_arena_online.tscn"
const PLAYERS := 4
const BOSS_WAVE := 3

var _fails: int = 0
var _worst_gap: float = 0.0
var _delay: float = 60.0
var _jitter: float = 30.0


func _ready() -> void:
	SaveManager.use_storage_dir("user://test_arena_online/")
	var only := OS.get_cmdline_user_args()
	if "slow" in only:
		_delay = 150.0
		_jitter = 80.0
	if only.is_empty() or "solo" in only:
		await _test_solo()
	if only.is_empty() or "team" in only:
		await _test_team()
	print("RESULT fails=%d" % _fails)
	get_tree().quit(mini(_fails, 1))


func _check(ok: bool, what: String) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", what])
	_fails += int(not ok)


## Mỗi máy một thế giới riêng
func _make_machine(relay: LoopRelay, delay: float, jitter: float) -> WindArenaOnline:
	var view := SubViewport.new()
	view.own_world_3d = true
	view.size = Vector2i(320, 180)
	add_child(view)
	var machine := (load(ONLINE) as PackedScene).instantiate() as WindArenaOnline
	var channel := LoopChannel.new()
	channel.relay = relay
	channel.delay_ms = delay
	channel.jitter_ms = jitter
	machine.get_node(^"Session").add_child(channel)
	(machine.get_node(^"Session") as NetSession).channel = channel
	view.add_child(machine)
	return machine


func _arena(machine: WindArenaOnline) -> WindArena:
	return machine.get_stage() as WindArena


func _wait(condition: Callable, seconds: float) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if condition.call():
			return true
		await get_tree().physics_frame
	return condition.call()


func _pause(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _enemies(arena: WindArena) -> Array:
	return arena.director.enemies_root.get_children().filter(func(node: Node) -> bool: return node is Enemy and not (node as Enemy).is_dead())


## Đánh thật bằng gói sát thương của con cáo máy này, như hitbox làm
func _strike(fox: ArenaFox, enemy: Enemy, amount: int = 100) -> void:
	var info := DamageInfo.new(amount, DamageInfo.Type.PHYSICAL, Vector3.ZERO, fox)
	info.attack = fox.tuning.strikes[0]
	enemy.hurtbox.receive_hit(info)


func _clear_wave(arena: WindArena, fox: ArenaFox) -> void:
	for enemy: Enemy in _enemies(arena):
		while not enemy.is_dead():
			_strike(fox, enemy)
			await _pause(0.05)


func _test_solo() -> void:
	var relay := LoopRelay.new()
	var machine := _make_machine(relay, 0.0, 0.0)
	await get_tree().process_frame
	machine.play_solo()
	_check(await _wait(func() -> bool: return _arena(machine) != null, 20.0), "Một người: vào sân không cần mã phòng")
	var arena := _arena(machine)
	_check(relay.channels.is_empty(), "Một người: không nối máy chủ")
	_check(await _wait(func() -> bool: return _enemies(arena).size() >= 3, 8.0), "Một người: quái ra sân")
	var fox := arena.foxes[0] as ArenaFox
	_check(fox.is_present and not (arena.foxes[1] as ArenaFox).is_present, "Chỉ có một con cáo")
	for i in arena.solo_revives:
		await _knock_down(fox)
		_check(await _wait(func() -> bool: return not fox.is_downed(), 5.0), "Tự dậy lần %d" % (i + 1))
	await _knock_down(fox)
	_check(await _wait(func() -> bool: return arena.outcome == WindArena.Outcome.LOST, 5.0), "Hết lượt tự dậy thì thua")
	var again := arena.hud.get_node(^"%Again") as Button
	_check(await _wait(func() -> bool: return again.is_visible_in_tree() and not again.disabled, 6.0), "Hiện bảng tổng kết")
	again.pressed.emit()
	_check(await _wait(func() -> bool: return _arena(machine) != null and _arena(machine) != arena and _enemies(_arena(machine)).size() >= 3, 20.0), "Chơi lại: vào thẳng trận mới, không cần sẵn sàng")
	_check((_arena(machine).foxes[0] as ArenaFox).upgrades.list.is_empty(), "Trận mới bắt đầu lại từ đầu")
	machine.get_parent().queue_free()
	await get_tree().process_frame


func _knock_down(fox: ArenaFox) -> void:
	while not fox.is_downed():
		var info := DamageInfo.new()
		info.ignores_invincibility = true
		fox.hurtbox.receive_hit(info)
		await get_tree().physics_frame


func _test_team() -> void:
	var relay := LoopRelay.new()
	var machines: Array[WindArenaOnline] = []
	for i in PLAYERS:
		var machine := _make_machine(relay, _delay, _jitter)
		machines.append(machine)
		await get_tree().process_frame
		var session := machine.get_node(^"Session") as NetSession
		if i == 0:
			session.create_room(PLAYERS)
			await _wait(func() -> bool: return session.code == LoopRelay.CODE, 3.0)
		else:
			session.join_room(LoopRelay.CODE)
			await _wait(func() -> bool: return session.slot == i, 3.0)
	_check(await _wait(func() -> bool: return machines.all(func(m: WindArenaOnline) -> bool: return _arena(m) != null), 30.0), "Bốn máy mở sân")
	await _pause(0.6)
	for machine: WindArenaOnline in machines:
		(machine.get_node(^"%ReadyRoom") as ReadyRoom).accept()
	var arenas: Array[WindArena] = []
	for machine: WindArenaOnline in machines:
		arenas.append(_arena(machine))
	_check(await _wait(func() -> bool: return arenas.all(func(a: WindArena) -> bool: return _enemies(a).size() == 5), 12.0), "Đợt 1: máy nào cũng có 5 quái")

	for wave in BOSS_WAVE:
		if wave == 0:
			await _knock_down(arenas[2].foxes[2] as ArenaFox)
			_check(await _wait(func() -> bool: return arenas.all(func(a: WindArena) -> bool: return (a.foxes[2] as ArenaFox).is_downed()), 2.0), "Mọi máy thấy Cáo Tím gục")
		await _clear_wave(arenas[wave], arenas[wave].foxes[wave] as ArenaFox)
		_check(await _wait(func() -> bool: return arenas.all(func(a: WindArena) -> bool: return a.draft.is_open()), 6.0), "Sạch đợt %d: bốn máy mở bảng chọn" % (wave + 1))
		if wave == 0:
			_check(await _wait(func() -> bool: return arenas.all(func(a: WindArena) -> bool: return not (a.foxes[2] as ArenaFox).is_downed()), 2.0), "Người đang gục được dậy ở mọi máy")
		for i in PLAYERS:
			if arenas[i].draft.is_open():
				arenas[i].draft.choose(i % 3)
			await _pause(0.08)
		_check(await _wait(func() -> bool: return arenas.all(func(a: WindArena) -> bool: return not a.draft.is_open()), 4.0), "Chọn đủ thì bốn máy cùng đóng bảng")
		for i in PLAYERS:
			var mine := _ids(arenas[i].foxes[i] as ArenaFox)
			var same := arenas.all(func(a: WindArena) -> bool: return _ids(a.foxes[i] as ArenaFox) == mine)
			_check(same and mine.size() == wave + 1, "Nâng cấp của cáo %d giống nhau: %s" % [i, mine])
		if wave < BOSS_WAVE - 1:
			await _wait(func() -> bool: return arenas.all(func(a: WindArena) -> bool: return _enemies(a).size() >= 5), 10.0)

	_check(arenas.all(func(a: WindArena) -> bool: return a.foxes.all(func(f: TwoFox) -> bool: return (f as ArenaFox).halo != null)), "Bốn cáo có Vòng Cổ Thần ở cả bốn máy")
	var dodger := arenas[1].foxes[1] as ArenaFox
	dodger.state_machine.transition_to(&"Roll")
	dodger.hurtbox.receive_hit(DamageInfo.new())
	_check(await _wait(func() -> bool: return arenas.all(func(a: WindArena) -> bool: return (a.foxes[1] as ArenaFox).halo.is_shining()), 1.0), "Vòng bừng sáng ở mọi máy")
	_check(await _wait(func() -> bool: return arenas.all(func(a: WindArena) -> bool: return not (a.foxes[1] as ArenaFox).halo.is_shining()), 4.0), "Rồi tắt ở mọi máy")

	await _test_boss(arenas)
	for machine: WindArenaOnline in machines:
		machine.get_parent().queue_free()
	await get_tree().process_frame


func _ids(fox: ArenaFox) -> Array:
	return fox.upgrades.list.map(func(u: ArenaUpgrade) -> StringName: return u.id)


func _boss(arena: WindArena) -> WindRhino:
	for node: Node in arena.director.enemies_root.get_children():
		if node is WindRhino:
			return node as WindRhino
	return null


func _broken_bits(boss: WindRhino) -> int:
	var bits := 0
	for i in boss.pillars.get_pillar_count():
		bits |= int(boss.pillars.get_pillars()[i].is_broken()) << i
	return bits


func _test_boss(arenas: Array[WindArena]) -> void:
	if not await _wait(func() -> bool: return arenas.all(func(a: WindArena) -> bool: return _boss(a) != null), 12.0):
		_check(false, "Boss ra sân ở bốn máy")
		return
	var bosses: Array[WindRhino] = []
	for arena: WindArena in arenas:
		bosses.append(_boss(arena))
	await _pause(0.3)
	var full := bosses[0].health.max_health
	_check(full > 3000 and bosses.all(func(b: WindRhino) -> bool: return b.health.max_health == full), "Máu boss tăng theo số người (%d)" % full)
	_check(bosses[0].pillars.get_pillar_count() == 4, "Boss nhận ra 4 cột của sân (%d)" % bosses[0].pillars.get_pillar_count())
	# Máu cáo thật nhiều để trận kéo đủ ba pha
	for arena: WindArena in arenas:
		for fox: TwoFox in arena.foxes:
			(fox as ArenaFox).health.set_max_health(200)
			(fox as ArenaFox).health.heal_full()
	# Mỗi người nấp sau một cột để boss húc trúng cột
	for i in PLAYERS:
		var pillar := bosses[i].pillars.get_pillars()[i].get_center().slide(Vector3.UP)
		var behind := bosses[i].global_position.slide(Vector3.UP).direction_to(pillar) * 2.5
		(arenas[i].foxes[i] as ArenaFox).teleport(pillar + behind + Vector3.UP * 0.1)
	var most_broken := 0
	var broken_streak := 0
	var longest_mismatch := 0
	var charges: Array[int] = [0, 0, 0, 0]
	for i in PLAYERS:
		bosses[i].state_machine.state_changed.connect(func(_from: StringName, to: StringName) -> void: charges[i] += int(to == &"RhinoGaleCharge"))
	var gaps := 0
	var samples := 0
	var phases: Array[int] = [0]
	var turn := 0
	var deadline := Time.get_ticks_msec() + 60000
	while bosses.all(func(b: WindRhino) -> bool: return is_instance_valid(b) and not b.is_dead()) and Time.get_ticks_msec() < deadline:
		await _pause(0.1)
		if not bosses.all(func(b: WindRhino) -> bool: return is_instance_valid(b) and not b.is_dead()):
			break
		# Cả bốn người luân phiên đánh, kể cả lúc boss đang gầm bất tử ở máy khác
		turn += 1
		_strike(arenas[turn % PLAYERS].foxes[turn % PLAYERS] as ArenaFox, bosses[turn % PLAYERS], roundi(full / 260.0))
		var broken := bosses.map(func(b: WindRhino) -> int: return _broken_bits(b))
		most_broken = maxi(most_broken, bosses[0].pillars.get_broken_count())
		broken_streak = 0 if broken.count(broken[0]) == PLAYERS else broken_streak + 1
		longest_mismatch = maxi(longest_mismatch, broken_streak)
		phases[0] = maxi(phases[0], bosses[0].current_phase_index)
		for i in range(1, PLAYERS):
			if bosses[i].state_machine.current_state.name == bosses[0].state_machine.current_state.name:
				var gap := bosses[i].global_position.distance_to(bosses[0].global_position)
				_worst_gap = maxf(_worst_gap, gap)
				samples += 1
				gaps += int(gap > 3.5)
	_check(phases[0] == 2, "Boss qua đủ ba pha (%d)" % (phases[0] + 1))
	_check(charges[0] >= 4, "Boss húc nhiều lần (%s)" % [charges])
	_check(charges.all(func(n: int) -> bool: return absi(n - charges[0]) <= 1), "Số lần húc khớp nhau")
	_check(most_broken >= 1, "Boss húc vỡ cột (nhiều nhất %d cột một lúc)" % most_broken)
	_check(longest_mismatch <= 8, "Cột vỡ giống nhau, lệch lâu nhất %.1f s" % (longest_mismatch * 0.1))
	_check(samples > 100 and float(gaps) / maxf(samples, 1.0) < 0.05, "Boss đứng khớp giữa các máy: %d/%d lần lệch quá 3.5 m, xa nhất %.1f m" % [gaps, samples, _worst_gap])
	_check(await _wait(func() -> bool: return bosses.all(func(b: WindRhino) -> bool: return not is_instance_valid(b) or b.is_dead()), 3.0), "Boss chết ở bốn máy")
	_check(await _wait(func() -> bool: return arenas.all(func(a: WindArena) -> bool: return a.outcome == WindArena.Outcome.WON), 12.0), "Bốn máy cùng thắng")
	Engine.time_scale = 1.0
