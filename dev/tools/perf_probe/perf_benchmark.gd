extends Node
## Đo tự động cho PerfProbe (--perf-bench): vào từng khu, dịch player tới từng điểm xuất hiện, ghi một đoạn ở mỗi điểm,
## ghi báo cáo rồi thoát. Chặn lưu game từ đầu để save thật không bị đụng tới.

var _probe: PerfRecorder
# Không đổi máu tối đa: thanh máu vẽ mỗi máu một trái tim, đổi máu sẽ làm sai chính số đo HUD
var _no_damage: Callable = func(hurtbox: HurtboxComponent, _info: DamageInfo, damage: int) -> int:
	return 0 if hurtbox.owner is Player else damage


func run(probe: PerfRecorder, zones: PackedStringArray) -> void:
	_probe = probe
	# Chờ menu chính dựng xong để đổi khu không chồng lên lúc khởi động
	while get_tree().current_scene == null or SceneManager.is_busy():
		await get_tree().process_frame
	SaveManager.block_saving()
	GameState.replace_progress(PlayerProgress.new())
	# Quái gần điểm đo không làm player chết rồi nạp lại khu giữa chừng
	HurtboxComponent.add_damage_modifier(_no_damage)
	_probe.start_recording()
	for zone_path in zones:
		await _bench_zone(zone_path.strip_edges())
	_probe.stop_recording()
	HurtboxComponent.remove_damage_modifier(_no_damage)
	print(_probe.write_report("bench"))
	get_tree().quit()


func _bench_zone(zone_path: String) -> void:
	var zone_name := zone_path.get_file().get_basename()
	if not SceneManager.zone_exists(zone_path):
		push_error("PerfBench: không có khu %s" % zone_path)
		return
	_probe.begin_segment(zone_name + ":tai_khu")
	SceneManager.change_zone(zone_path)
	await SceneManager.zone_changed
	var zone := get_tree().current_scene
	await ZoneRoot.wait_combat_ready(zone)
	await _wait(_probe.data.bench_start_delay_sec)
	var player := zone.get_node_or_null(^"Player") as Player
	if player == null:
		push_error("PerfBench: %s không có Player" % zone_name)
		return
	player.set_controls_enabled(false)
	for spawn in _pick_spawns(zone):
		var label := "%s:%s" % [zone_name, spawn.spawn_id]
		_probe.end_segment()
		_probe.mark("dịch tới " + label)
		player.teleport(spawn.global_position, spawn.get_facing())
		await _wait(_probe.data.bench_settle_sec)
		_probe.begin_segment(label)
		await _wait(_probe.data.bench_sample_sec)
	_probe.end_segment()


## Các điểm xuất hiện của khu, sắp theo tên cho lần đo sau lặp lại đúng thứ tự; nhiều quá thì lấy rải đều
func _pick_spawns(zone: Node) -> Array[SpawnPoint]:
	var spawns: Array[SpawnPoint] = []
	for node in get_tree().get_nodes_in_group(SpawnPoint.GROUP):
		var spawn := node as SpawnPoint
		if spawn and zone.is_ancestor_of(spawn) and not spawn.spawn_id.is_empty():
			spawns.append(spawn)
	spawns.sort_custom(func(a: SpawnPoint, b: SpawnPoint) -> bool: return String(a.spawn_id) < String(b.spawn_id))
	var limit := _probe.data.bench_max_spawns
	if spawns.size() <= limit:
		return spawns
	var picked: Array[SpawnPoint] = []
	for i in limit:
		picked.append(spawns[int(float(i) * spawns.size() / limit)])
	return picked


func _wait(seconds: float) -> void:
	# Bỏ qua time_scale: hitstop hay slow-mo không làm lệch thời gian đo
	await get_tree().create_timer(seconds, true, false, true).timeout
