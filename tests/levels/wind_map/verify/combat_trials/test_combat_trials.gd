extends Node
## Thử thách Gió phải cho phép nạp lại, mở cửa và nhận thưởng một lần.
const FIRST_RANGE := "tier_1/archery_trial/room_03a_archery_trial.tscn"
const PRESSURE_ROOM := "tier_1/wind_pressure_trial/room_23a_wind_pressure_trial.tscn"
const BASE: String = "res://levels/zone_1_wind/level_1/rooms/"

var _failures: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveManager.use_storage_dir("user://test_combat_trials")
	if GameState.progress_committed.is_connected(SaveManager.save_game):
		GameState.progress_committed.disconnect(SaveManager.save_game)
	GameState.replace_progress(PlayerProgress.new())
	GameState.set_weapon(preload("res://resources/combat/weapons/sword.tres"))
	var tier_two: PackedScene = load("res://levels/zone_1_wind/level_1/tiers/tier_2.tscn")
	var state: SceneState = tier_two.get_state()
	var has_siege: bool = false
	for i: int in range(state.get_node_count()):
		if state.get_node_name(i) == &"SiegeTrial":
			has_siege = true
			break
	_check(not has_siege, "Tier 2 không còn phòng công thành")
	_check_shared_meshes()
	_check_archer_rotation()
	# Chạy riêng với -- --walk để đo đường đi bằng input trên map đầy đủ.
	if "--arena" in OS.get_cmdline_user_args():
		await _walk_tier(2, &"level_1.enc_arena_wave2", Vector3(4, 19.7, -198))
		get_tree().quit(1 if _failures > 0 else 0)
		return
	if "--walk" in OS.get_cmdline_user_args():
		await _walk_tier(1, &"level_1.wind_challenge_cleared", Vector3(50, 3.7, -38))
		await _walk_tier(2, &"level_1.enc_arena_wave2", Vector3(4, 19.7, -198))
		print("WindTrialRoute fails=", _failures)
		get_tree().quit(1 if _failures > 0 else 0)
		return
	await _test_archery(FIRST_RANGE, 0)
	await _test_archery("tier_1/archery_trial/archery_trial_2.tscn", 30)
	GameState.replace_progress(PlayerProgress.new())
	GameState.set_weapon(preload("res://resources/combat/weapons/sword.tres"))
	var path: String = BASE + PRESSURE_ROOM
	if not ResourceLoader.exists(path):
		_check(false, "Thiếu phòng " + path)
		get_tree().quit(1)
		return
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		_check(false, "Lỗi nạp " + path)
		get_tree().quit(1)
		return
	await _test_pressure_room(scene)
	if _failures == 0:
		await _test_reward_limits()
	print("WindCombatTrials fails=", _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check_archer_rotation() -> void:
	# Phòng quay trong tier, còn hướng tới Foxy luôn tính theo thế giới.
	var room := Node3D.new()
	add_child(room)
	var guard: Enemy = preload("res://entities/enemies/palace/wind_archer/wind_archer.tscn").instantiate()
	room.add_child(guard)
	var hood: Node3D = guard.get_node("Model/Visual/ArcherSkin/Hood")
	var aim := Vector3(-3, 0, 1).normalized()
	for angle: int in [0, -90, 90, 180]:
		room.rotation_degrees.y = angle
		guard.face_instantly(-aim)
		for step: int in range(60):
			guard.face_direction(aim, 1.0 / 60.0)
		_check(hood.global_basis.z.normalized().dot(aim) > 0.99, "Bám mục tiêu ở %d°" % angle)
		guard.face_instantly(aim)
		_check(hood.global_basis.z.normalized().dot(aim) > 0.99, "Khóa hướng ở %d°" % angle)
		_check(guard.get_facing_direction().dot(aim) > 0.99, "Hướng thế giới ở %d°" % angle)
	room.free()


func _check_shared_meshes() -> void:
	var gate: Node3D = preload("res://levels/zone_1_wind/level_1/rooms/tier_1/wind_trial/grille/trial_grille.tscn").instantiate()
	var dummy: Node3D = preload("res://objects/combat/training_dummy/wooden_training_dummy.tscn").instantiate()
	var chest: Node3D = preload("res://objects/core/pickups/chest/treasure_chest.tscn").instantiate()
	# Đo trong hệ trục của từng cụm để không phụ thuộc góc xoay của phòng.
	var left: MeshInstance3D = gate.get_node("Left/InnerCap")
	var right: MeshInstance3D = gate.get_node("Right/InnerCap")
	var a: AABB = gate.get_node("Left").transform * (left.transform * left.get_aabb())
	var b: AABB = gate.get_node("Right").transform * (right.transform * right.get_aabb())
	_check(b.position.x >= a.end.x, "Hai chóp cửa không đè lên nhau")
	for side: String in ["Front", "Back"]:
		var crossbar: MeshInstance3D = gate.get_node("Left/" + side + "InlayA")
		var diagonal: MeshInstance3D = gate.get_node("Left/" + side + "InlayB")
		var relative: Transform3D = crossbar.transform.affine_inverse() * diagonal.transform
		_check(not crossbar.get_aabb().intersects(relative * diagonal.get_aabb()), "Nẹp chéo " + side)
	var post: MeshInstance3D = dummy.get_node("Frame/Post")
	for part: String in ["FootFrontBack", "FootLeftRight"]:
		var foot: MeshInstance3D = dummy.get_node("Frame/" + part)
		_check((post.transform * post.get_aabb()).position.y >= (foot.transform * foot.get_aabb()).end.y - 0.0001, "Chân hình nhân " + part)
	var body: MeshInstance3D = chest.get_node("Model/ChestBig_001")
	var lid: MeshInstance3D = body.get_node("Lid_002")
	_check(_lock_front(lid, lid.transform) > _lock_front(body, Transform3D.IDENTITY) + 0.02, "Khóa nắp nhô khỏi thân rương")
	gate.free()
	dummy.free()
	chest.free()


func _lock_front(part: MeshInstance3D, local: Transform3D) -> float:
	var front: float = -INF
	for point: Vector3 in local * part.mesh.get_faces():
		if absf(point.x) < 0.1:
			front = maxf(front, point.z)
	return front


func _test_pressure_room(scene: PackedScene) -> void:
	var room: Node = scene.instantiate()
	_check(not room.has_node("EnergyHint"), "Không còn chữ trên hình nhân")
	add_child(room)
	await get_tree().physics_frame
	var encounter: Encounter = room.get_node("Encounter") as Encounter
	var stations: Node = room.get_node("EnergyStations")
	var gate: Node = room.get_node("EntranceGate")
	var exit_gate: Node = room.get_node_or_null("ExitGate")
	_check(exit_gate != null and not exit_gate.get("is_open"), "Chặn đi tắt trước trận")
	var chest: AbilityChest = room.get_node("Reward") as AbilityChest
	var interaction: InteractableComponent = chest.get_node("InteractableComponent") as InteractableComponent
	_check(not interaction.can_interact(null), "Không mở rương trước khi thắng")
	var enemies: Node = encounter.get_node("Enemies")
	_check(enemies.get_child_count() == 5, "Đủ quái")
	_check(stations.get_child_count() == 1, "Đủ hình nhân")
	for station: Node in stations.get_children():
		var dummy: TrainingDummy = station as TrainingDummy
		_check(dummy != null and not dummy.wind_enabled and not dummy.knockback_enabled, "Trạm nạp cố định")
	_check(gate.get("is_open") and not chest.visible, "Chưa đánh chưa nhận thưởng")
	var positions: Array[Vector3] = []
	for guard: Enemy in enemies.get_children():
		positions.append(guard.position)
	await get_tree().create_timer(8.0).timeout
	_check(enemies.get_child_count() == positions.size(), "Không chết vì gai trước khi Foxy vào")
	for guard: Enemy in enemies.get_children():
		_check(guard.position.is_equal_approx(positions[guard.get_index()]), "Đứng yên chờ mở trận")
	var player: Player = preload("res://entities/player/player.tscn").instantiate() as Player
	player.position = Vector3.UP * 0.05
	add_child(player)
	player.energy.set_current(0)
	await get_tree().create_timer(0.12).timeout
	_check(not gate.get("is_open"), "Cổng khoá khi vào trận")
	await _test_pressure(room, player, enemies)
	for enemy: Node in enemies.get_children():
		if not (enemy as Enemy).is_dead():
			(enemy as Enemy).on_lethal_zone_entered()
	# Hạ cả quái chưa kịp vào lượt, tránh bỏ sót tín hiệu khi nó biến mất.
	for frame: int in range(480):
		if gate.get("is_open") and chest.visible:
			break
		await get_tree().physics_frame
	_check(exit_gate != null and exit_gate.get("is_open"), "Thắng trận mở lối đi tiếp")
	_check(gate.get("is_open") and chest.visible, "Còn hình nhân vẫn mở cửa")
	_check(GameState.has_flag(encounter.persistent_id), "Nhớ kết quả")
	for station: Node3D in stations.get_children():
		await _recharge(player, station)
	player.teleport(chest.global_position + Vector3.BACK, Vector3.FORWARD)
	var initial: int = GameState.get_currency(&"soul_jade")
	interaction.interact(player)
	interaction.interact(player)
	# Đo ngay khi mở để không tính cả ngọc rơi từ quái đang bay tới Foxy.
	var gain: int = GameState.get_currency(&"soul_jade") - initial
	_check(gain == 30, "Đúng thưởng một lần (+%d)" % gain)
	await get_tree().create_timer(0.6).timeout
	player.queue_free()
	room.queue_free()
	await get_tree().process_frame
	var again: Node = scene.instantiate()
	add_child(again)
	await get_tree().process_frame
	_check(again.get_node("EntranceGate").get("is_open") and again.get_node("Reward").visible, "Quay lại sau khi nhận rương")
	_check(again.get_node("ExitGate").get("is_open"), "Tải lại vẫn đi được qua cửa ra")
	_check(not again.get_node("Reward/InteractableComponent").can_interact(null), "Không nhận lại")
	again.queue_free()
	await get_tree().process_frame


func _recharge(player: Player, station: Node3D) -> void:
	player.teleport(station.global_position + Vector3(0.0, 0.05, 1.5), Vector3.FORWARD)
	player.energy.set_current(0)
	await get_tree().create_timer(0.25).timeout
	Input.action_press(&"attack")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(&"attack")
	await get_tree().create_timer(0.8).timeout
	_check(player.energy.current > 0, "Chém thật từ 0 năng lượng")


func _test_archery(path: String, reward: int) -> void:
	GameState.replace_progress(PlayerProgress.new())
	GameState.set_weapon(preload("res://resources/combat/weapons/sword.tres"))
	if not ResourceLoader.exists(BASE + path):
		_check(false, "Thiếu phòng " + path)
		return
	var scene: PackedScene = load(BASE + path)
	var room: Node = scene.instantiate()
	if not room.has_node("Waves"):
		_check(false, "Thiếu ba đợt xạ thủ")
		room.free()
		return
	add_child(room)
	var player: Player = preload("res://entities/player/player.tscn").instantiate()
	player.position = Vector3.UP * 0.05
	add_child(player)
	_check(room.has_node("FrontRail") if reward else not room.get_node("ExitGate").is_open, "Không đi tắt")
	_check(not room.has_node("EnergyHint"), "Không còn chữ trên hình nhân cung")
	var world: Node = room.get_node("World")
	if reward == 30:
		_check(room.find_children("Shaft", "", true, false).is_empty(), "Bệ nổi không có trụ chống")
	else:
		_check(world.has_node("Entry/floor_4m"), "Hành lang lát đá Tier 1")
	for prefix: String in ["Cover*", "Torch*", "Beacon*"]:
		_check(world.find_children(prefix, "", false, false).is_empty(), "Đã bỏ " + prefix)
	for pillar: Node3D in room.get_node("Pillars").get_children():
		var distance: float = 12.0 if pillar.name in [&"P0", &"P1", &"P2"] else 17.0
		_check(is_equal_approx(-pillar.home.z, distance), "Hàng trụ %.1f m" % distance)
	# Bắn trúng không hoàn mana. Chỉ lần hạ đầu mở trang, mọi lần hạ đều được đếm.
	var discoveries: Array[StringName] = []
	var record_entry: Callable = func(entry: BestiaryEntryData) -> void:
		discoveries.append(entry.id)
	GameState.bestiary_entry_discovered.connect(record_entry)
	await _clear_archers(room, player)
	GameState.bestiary_entry_discovered.disconnect(record_entry)
	_check(discoveries.count(&"wind_archer") == 1, "Mở trang Xạ thủ Phong Linh đúng một lần")
	_check(GameState.get_kill_count(&"wind_archer") == (9 if reward else 14), "Sổ ghi đủ số xạ thủ cả ba đợt")
	if reward == 30:
		_check(not room.has_node("Crosswind"), "Hết trận tắt gió")
	await _recharge(player, room.get_node("EnergyStations/Dummy0"))
	if reward:
		var chest: AbilityChest = room.get_node("Reward")
		var initial: int = GameState.get_currency(&"soul_jade")
		chest.get_node("InteractableComponent").interact(player)
		chest.get_node("InteractableComponent").interact(player)
		_check(GameState.get_currency(&"soul_jade") - initial == reward, "Thưởng %d" % reward)
	player.queue_free()
	room.queue_free()
	await _frames(3)
	var again: Node = scene.instantiate()
	add_child(again)
	await _frames(4)
	if reward:
		_check(not again.get_node("Reward/InteractableComponent").can_interact(null), "Không nhận lại thưởng cung")
	else:
		_check(again.get_node("ExitGate").is_open and again.get_node("Bridge").visible, "Tải lại có cầu")
	again.queue_free()
	await _frames(3)


func _clear_archers(room: Node, player: Player = null, next_room: Node3D = null) -> void:
	var moving: bool = room.has_node("Waves/Wave1/Motion")
	for wave: int in range(3):
		var encounter: Encounter = room.get_node("Waves/Wave%d" % (wave + 1))
		for frame: int in range(500):
			if encounter.is_running():
				break
			await get_tree().physics_frame
		_check(encounter.is_running() and not room.get_node("EntranceGate").is_open, "Khóa khi đánh đợt %d" % (wave + 1))
		var guards: Node = encounter.get_node("Enemies")
		var count: int = [2, 3, 4][wave] if moving else [3, 4, 7][wave]
		var raised: int = 0
		for pillar: Node3D in room.get_node("Pillars").get_children():
			if pillar.visible and absf(pillar.position.y) < 0.02:
				raised += 1
		_check(raised == count, "Đúng số trụ nổi")
		for frame: int in range(240):
			if guards.get_child_count() >= count:
				break
			await get_tree().physics_frame
		_check(guards.get_child_count() == count, "Đủ xạ thủ")
		if guards.get_child_count() == 0:
			return
		if player:
			_check_cursor(player)
		elif wave == 0:
			# Đo ngay lúc nhả dây trên map thật trước khi dọn quái để đi tiếp.
			var shooter: Enemy = guards.get_child(0)
			var alignment: Array[float] = []
			shooter.connect(&"fired", func(direction: Vector3) -> void:
				var hood: Node3D = shooter.get_node("Model/Visual/ArcherSkin/Hood")
				alignment.append(hood.global_basis.z.normalized().dot(direction.normalized()))
			, CONNECT_ONE_SHOT)
			for frame: int in range(180):
				if not alignment.is_empty():
					break
				await get_tree().physics_frame
			_check(not alignment.is_empty() and alignment[0] > 0.99, "Mặt cùng hướng tên tại " + room.name + str(alignment))
		if moving:
			var first: Enemy = guards.get_child(0)
			var start_x: float = first.global_position.x
			await _frames(12)
			_check(absf(first.global_position.x - start_x) > 0.005, "Bệ di chuyển trong đợt %d" % (wave + 1))
			if wave == 2:
				var near_pad: Node3D = room.get_node("Pillars/P0")
				var far_pad: Node3D = room.get_node("Pillars/P3")
				_check(absf(near_pad.position.x + far_pad.position.x - near_pad.home.x - far_pad.home.x) < 0.01, "Hai hàng ngược pha")
			for rider: Enemy in guards.get_children():
				var gap: float = INF
				for pad: Node3D in room.get_node("Pillars").get_children():
					gap = minf(gap, pad.global_position.distance_to(rider.global_position))
				_check(gap < 0.02, "Xạ thủ ở giữa bệ")
		if player and wave < 2:
			# Chỉ cho một xạ thủ bắn để tên chéo từ làn khác không làm test đạt giả.
			var guard: Enemy = guards.get_child(0)
			for candidate: Enemy in guards.get_children():
				if candidate.global_position.x < guard.global_position.x:
					guard = candidate
			for other: Enemy in guards.get_children():
				if other != guard:
					other.set_physics_process(false)
			var anchor: Vector3 = guard.global_position
			var hits: Array[Node] = []
			var hurtbox: HurtboxComponent = player.get_node("HurtboxComponent")
			var record: Callable = func(info: DamageInfo, amount: int) -> void:
				if amount > 0:
					hits.append(info.source)
			hurtbox.hurt.connect(record)
			# Đo tầm bắn vào mục tiêu đứng yên. Lực gió được đo riêng với Foxy tự do.
			var received_wind: float = player.wind_receiver.wind_multiplier
			player.wind_receiver.wind_multiplier = 0.0
			player.teleport(Vector3(anchor.x, 0.05, 0), Vector3.FORWARD)
			player.health.set_current_health(player.health.max_health)
			player.set_damage_protection(self, false)
			var hp: int = player.health.current_health
			var shots: Array[float] = []
			guard.connect(&"fired", func(direction: Vector3) -> void:
				var hood: Node3D = guard.get_node("Model/Visual/ArcherSkin/Hood")
				shots.append(hood.global_basis.z.normalized().dot(direction.normalized()))
			, CONNECT_ONE_SHOT)
			if moving:
				await _frames(68)
				var arrow: ArrowProjectile = guard.get_node("ArrowPool").get_child(0)
				var origin: Vector3 = arrow.global_position
				var line: Vector3 = arrow.get_flight_direction()
				await _frames(10)
				var travel: Vector3 = arrow.global_position - origin
				_check(travel.length() > 1.0 and travel.cross(line).length() < 0.01, "Tên không trôi theo bệ")
				await _frames(107)
			else:
				await _frames(185)
			_check(not shots.is_empty() and shots[0] > 0.99, "Mặt nhìn theo tên")
			hurtbox.hurt.disconnect(record)
			player.wind_receiver.wind_multiplier = received_wind
			_check(hits.has(guard) and player.health.current_health < hp, "Xạ thủ bắn trúng từ %.1f m" % -anchor.z)
			for other: Enemy in guards.get_children():
				if other != guard:
					other.set_physics_process(true)
			player.set_damage_protection(self, true)
			player.teleport(Vector3(anchor.x, 0.05, 0), Vector3.FORWARD)
			await _frames(5)
			var bow: WeaponData = preload("res://resources/combat/weapons/bow.tres")
			player.energy.set_current(1)
			player.shoot_arrow(bow, bow.combo[0], Vector3.BACK)
			await _frames(42)
			_check(player.energy.current == 0, "Tên hụt không hồi mana")
			player.energy.set_current(1)
			await _fire_at(player, bow, guard)
			await _frames(46)
			_check(player.energy.current == 0, "Tên trúng xạ thủ không hồi mana")
			_check(not is_instance_valid(guard) or guard.health.current_health < guard.data.max_health, "Foxy bắn trúng từ %.1f m" % -anchor.z)
			if not moving:
				_check(not is_instance_valid(guard) or guard.global_position.distance_to(anchor) < 0.05, "Trúng đòn vẫn đứng yên")
		if player:
			# Tách phép đo đường tên khỏi bài kiểm tra Foxy nhận sát thương ở trên.
			player.set_damage_protection(self, true)
		if moving and player and wave == 0:
			await _check_gust(room, player)
		# Hạ hàng gần trước vì bệ di động có thể cắt đường ngắm hàng sau.
		var targets: Array[Node] = guards.get_children()
		targets.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.position.z > b.position.z)
		for enemy: Enemy in targets:
			if player:
				var support: Node3D
				for pad: Node3D in room.get_node("Pillars").get_children():
					if pad.global_position.distance_to(enemy.global_position) < 0.02:
						support = pad
						break
				# Theo dõi từ trước khi bắn: hạ con cuối thì đợt sau có thể dựng lại đúng bệ này trước khi kịp nhìn.
				var sunk: Array[bool] = [false]
				if support:
					_watch_sink(support, sunk)
				await _shoot_target(player, enemy)
				await _frames(45)
				_check(sunk[0], "Hạ bệ sau khi hạ xạ thủ (đợt %d)" % (wave + 1))
			elif not enemy.is_dead():
				enemy.on_lethal_zone_entered()
	if next_room:
		for frame: int in range(300):
			if next_room.visible:
				break
			await get_tree().physics_frame
		await _frames(16)
		_check(next_room.visible and not next_room.can_process() and next_room.global_position.y < 3.59,
				"Phòng trồi lên trước khi bật va chạm " + next_room.name)
	await _frames(360)
	for pad: Node3D in room.get_node("Pillars").get_children():
		if moving:
			_check(not pad.visible and pad.get_node("Body/Shape").disabled, "Bệ phòng cuối đã chìm")
		else:
			var mark: Marker3D = room.get_node("Bridge/" + str(pad.name))
			_check(pad.global_position.distance_to(mark.global_position) < 0.01, "Bệ dừng đúng nhịp cầu")
	if player:
		player.set_damage_protection(self, false)
		_check(player.controls_enabled, "Trả điều khiển sau khi ghép cầu")
		_check_cursor(player)
	if moving:
		_check(not room.has_node("Bridge") and room.get_node("Reward").visible and room.get_node("EntranceGate").is_open, "Mở lối về và hiện rương")
	else:
		_check(room.get_node("ExitGate").is_open and not room.has_node("Reward"), "Ghép cầu, không có rương")


## Ghi nhận lúc bệ chìm hẳn và tắt va chạm, chạy song song với việc bắn
func _watch_sink(pad: Node3D, sunk: Array[bool]) -> void:
	var shape: CollisionShape3D = pad.get_node("Body/Shape")
	for frame: int in range(900):
		if not is_instance_valid(pad):
			return
		if not pad.visible and shape.disabled:
			sunk[0] = true
			return
		await get_tree().physics_frame


func _check_cursor(player: Player) -> void:
	var view: Camera3D = player.get_viewport().get_camera_3d()
	_check(view == player.get_node("CameraRig/Camera3D"), "Giữ camera Foxy")
	for offset: Vector3 in [Vector3(3, 0, -4), Vector3(-4, 0, 2), Vector3(0, 0, -8)]:
		var target: Vector3 = player.global_position + offset
		var cursor: Vector2 = view.unproject_position(target)
		var aim: Vector3 = player.project_cursor_to_height(cursor, target.y)
		_check(aim.distance_to(target) < 0.01, "Sai số ngắm chuột %.4f m" % aim.distance_to(target))


func _check_gust(room: Node, player: Player) -> void:
	var wind: WindZone = room.get_node_or_null("Crosswind")
	_check(wind != null, "Có gió ngang")
	if not wind:
		return
	player.teleport(Vector3.UP * 0.05, Vector3.FORWARD)
	var warned: bool = false
	var pushed: bool = false
	var sample: Node3D = room.get_node("Pillars/P0")
	var lo: float = INF
	var hi: float = -INF
	for tick: int in range(450):
		await get_tree().physics_frame
		warned = warned or wind.warning
		pushed = pushed or (warned and wind.active and absf(player.position.x) > 0.2)
		lo = minf(lo, sample.position.x)
		hi = maxf(hi, sample.position.x)
	_check(warned and pushed, "Gió báo trước và đẩy Foxy")
	_check(absf(hi - lo - 5.0) < 0.02, "Bệ quét ngang 5 m")
	_check(is_equal_approx(wind.data.on_time, 2.0) and is_equal_approx(wind.data.off_time, 3.0), "Nhịp gió 2/3 s")


func _fire_at(player: Player, bow: WeaponData, enemy: Enemy) -> void:
	var previous: Vector3 = enemy.global_position
	await _frames(3)
	var aim: Vector3 = enemy.global_position - player.global_position
	aim.y = 0.0
	var speed: Vector3 = (enemy.global_position - previous) * Engine.physics_ticks_per_second / 3.0
	var lead: Vector3 = speed * aim.length() / bow.projectile_speed
	player.shoot_arrow(bow, bow.combo[0], (aim + lead).normalized())


func _shoot_target(player: Player, enemy: Enemy) -> void:
	var bow: WeaponData = preload("res://resources/combat/weapons/bow.tres")
	var spot: Vector3 = Vector3(enemy.global_position.x, 0.05, -4.6)
	player.teleport(spot, Vector3.FORWARD)
	await _frames(4)
	for attempt: int in range(4):
		if not is_instance_valid(enemy) or enemy.is_dead():
			break
		player.energy.set_current(bow.energy_cost)
		await _fire_at(player, bow, enemy)
		await _frames(38)
		_check(player.energy.current == 0, "Không hồi mana kể cả tên kết liễu")
	var killed: bool = not is_instance_valid(enemy) or enemy.is_dead()
	_check(killed, "Bắn hạ xạ thủ từ %s" % spot)
	if not killed:
		enemy.on_lethal_zone_entered()


func _test_reward_limits() -> void:
	var scene: PackedScene = load(BASE + PRESSURE_ROOM) as PackedScene
	for amount: int in [1, 37, 500]:
		GameState.replace_progress(PlayerProgress.new())
		var room: Node = scene.instantiate()
		room.set(&"jade_amount", amount)
		var encounter: Encounter = room.get_node("Encounter") as Encounter
		GameState.set_flag(encounter.persistent_id)
		add_child(room)
		await get_tree().physics_frame
		var chest: AbilityChest = room.get_node("Reward") as AbilityChest
		var interaction: InteractableComponent = chest.get_node("InteractableComponent") as InteractableComponent
		interaction.interact(null)
		interaction.interact(null)
		GameState.discard_pending_flags()
		_check(GameState.get_currency(&"soul_jade") == amount and GameState.has_flag(chest.persistent_id),
				"Giữ đúng %d ngọc và cờ rương sau khi mất tiến trình tạm" % amount)
		room.queue_free()
		await get_tree().process_frame


func _test_pressure(room: Node, player: Player, enemies: Node) -> void:
	var spikes: Node3D = room.get_node("Hazards/Spikes0") as Node3D
	var guard: Enemy = enemies.get_child(0) as Enemy
	guard.teleport(spikes.global_position + Vector3(2.1, 0.05, 0))
	var blast: WindBlastArea = preload("res://abilities/wind_blast/wind_blast_area.tscn").instantiate() as WindBlastArea
	room.add_child(blast)
	blast.global_position = spikes.global_position + Vector3(4.0, 1.0, 0)
	blast.rotation.y = -PI * 0.5
	blast.activate(preload("res://abilities/wind_blast/wind_blast.tres"))
	await get_tree().create_timer(0.45).timeout
	blast.deactivate()
	_check(not is_instance_valid(guard) or guard.is_dead(), "Gió đẩy Liềm vào gai")
	var health: HealthComponent = player.get_node("HealthComponent") as HealthComponent
	var before: int = health.current_health
	player.teleport(spikes.global_position + Vector3(0.65, 0.05, 0))
	await get_tree().create_timer(0.25).timeout
	print("HP gai ", before, " -> ", health.current_health)
	_check(health.current_health == before - 1 and not health.is_dead(), "Gai chỉ trừ một máu Foxy")
	_check(player.global_position.x > spikes.global_position.x + 0.65, "Gai hất Foxy ra khỏi bẫy")
	player.teleport(Vector3.UP * 0.05)


func _walk_tier(tier: int, prerequisite: StringName, start: Vector3) -> void:
	var scene: PackedScene = load("res://levels/zone_1_wind/level_1/tiers/tier_%d.tscn" % tier)
	var level: Node = scene.instantiate()
	level.set("shader_warmup", null)
	get_tree().root.add_child(level)
	get_tree().current_scene = level
	var player: Player = level.get_node("Player") as Player
	await _frames(525)

	if tier == 2:
		GameState.set_flag(prerequisite)
		player.teleport(start, Vector3.RIGHT)
		await _frames(50)
		for offset: float in [-1.8, -0.9, 0.0, 0.9, 1.8]:
			_check(_solid_edge(player, Vector3(6.0, 20.3, start.z + offset)), "Tường phía đông kín tại z=%.1f" % (start.z + offset))
		Input.action_press(&"move_right")
		await _frames(75)
		Input.action_release(&"move_right")
		await _frames(8)
		_check(player.is_on_floor() and player.global_position.x > 6.0 and player.global_position.x < 7.5, "Foxy dừng trước tường đấu trường")
		if player.global_position.x < 7.5:
			await _walk(player, &"move_left", Vector3.AXIS_X, start.x)
		get_tree().current_scene = self
		level.queue_free()
		await get_tree().process_frame
		return
	var room: Node = level.get_node("Rooms/ArcheryTrial")
	var gate: Node = room.get_node("EntranceGate")
	_check(not gate.get("is_open"), "Đợi thắng phòng trước")
	_check_stage(level, 0)
	_check(_solid_edge(player, Vector3(52, 4.6, -38)), "Chặn mép phòng 05.3")
	_check(not level.has_node("Rooms/ArenaEdge") and not level.has_node("Rooms/PressureTrial"), "Bỏ phòng áp lực và cửa về")
	_check(_solid_edge(player, Vector3(50, 4.0, -69)), "Lan can chặn mép phòng 05.2")
	GameState.set_flag(prerequisite)
	await _frames(18)
	_check(room.visible and room.position.y < 3.59 and room.position.y > -12.0, "Phòng đầu đang trồi lên")
	await _frames(75)
	_check_stage(level, 1)
	await _frames(40)
	_check(gate.get("is_open"), "Thắng phòng trước mở nhánh phụ")
	player.teleport(start, Vector3.RIGHT)
	await _frames(50)
	await _walk(player, &"move_right", Vector3.AXIS_X, 61.0)

	await _clear_archers(room, null, level.get_node("Rooms/ArcheryTrial2"))
	_check_stage(level, 2)
	await _walk(player, &"move_right", Vector3.AXIS_X, 102.9)
	await _clear_archers(level.get_node("Rooms/ArcheryTrial2"))
	_check_stage(level, 3)
	_check(_solid_edge(player, Vector3(50, 4.0, -69)), "Lan can vẫn chặn sau khi thắng")
	var reward: AbilityChest = level.get_node("Rooms/ArcheryTrial2/Reward")
	var center: float = reward.global_position.x
	if absf(player.global_position.x - center) > 0.25:
		await _walk(player, &"move_left" if player.global_position.x > center else &"move_right", Vector3.AXIS_X, center)
	await _walk(player, &"move_back", Vector3.AXIS_Z, reward.global_position.z - 1.4)
	_check(player.global_position.distance_to(reward.global_position) < 2.0, "Đi bộ tới rương trên sàn")
	var initial: int = GameState.get_currency(&"soul_jade")
	for attempt: int in range(2):
		reward.get_node("InteractableComponent").interact(player)
	_check(GameState.get_currency(&"soul_jade") - initial == 30, "Rương duy nhất thưởng 30 ngọc một lần")
	await _walk(player, &"move_forward", Vector3.AXIS_Z, -38.0)
	await _walk(player, &"move_left", Vector3.AXIS_X, 61.0)
	await _walk(player, &"move_left", Vector3.AXIS_X, start.x)
	get_tree().current_scene = self
	level.queue_free()
	await get_tree().process_frame
	var restored: Node = scene.instantiate()
	restored.set("shader_warmup", null)
	get_tree().root.add_child(restored)
	await _frames(3)
	_check_stage(restored, 3)
	restored.queue_free()
	await get_tree().process_frame


func _solid_edge(player: Player, origin: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(origin, origin + Vector3.RIGHT * 2.5, 1)
	return not player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _check_stage(level: Node, count: int) -> void:
	var names: Array[String] = ["ArcheryTrial", "ArcheryTrial2"]
	for i: int in range(names.size()):
		var trial: Node3D = level.get_node("Rooms/" + names[i])
		var ready_now: bool = i < count
		_check(trial.is_visible_in_tree() == ready_now and trial.can_process() == ready_now,
				"Hiện và chạy đúng phòng %s ở bước %d" % [names[i], count])
		if ready_now:
			_check(is_equal_approx(trial.position.y, 3.6), "Phòng ngang sàn khi đi qua")
	_check(not level.has_node("Rooms/ArcheryTrial2/TurnPath") and not level.has_node("Rooms/RevealReturn")
			and level.has_node("Rooms/ReturnRail"), "Bỏ đường vòng, giữ lan can")


func _walk(player: Player, action: StringName, axis: int, target: float) -> void:
	var direction: float = signf(target - player.global_position[axis])
	var height: float = player.global_position.y
	Input.action_press(action)
	for frame: int in range(700):
		await get_tree().physics_frame
		if direction * (target - player.global_position[axis]) <= 0.05:
			break
	Input.action_release(action)
	await _frames(8)
	var arrived: bool = absf(player.global_position[axis] - target) < 1.0
	_check(arrived and player.is_on_floor() and absf(player.global_position.y - height) < 0.15,
			"%s tới %.1f, đo được %s" % [action, target, player.global_position])


func _frames(count: int) -> void:
	for frame: int in range(count):
		await get_tree().physics_frame


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures += 1
	print("PASS " if ok else "FAIL ", label)
