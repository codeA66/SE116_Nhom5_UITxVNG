class_name RealPlaySession
extends Node
## Quản lý phiên "Chơi thật" khi dịch chuyển từ sân thử new_enemy_test vào level chính:
## khóa save để không ghi đè file save thật, giả lập trang bị & cờ đúng tiến độ,
## warp tới đúng cửa trước phòng boss, và cung cấp phím U / I / O ngay trong đấu trường thật.

const HUB_SCENE: String = "res://tests/enemies/new_enemy_test/new_enemy_test.tscn"
const MENU_THEME := preload("res://ui/theme/menu_theme.tres")
const FREE_CHARM_STATION := preload("res://tests/enemies/new_enemy_test/animation_lab/free_charm_station.gd")
const CATALOG_PATHS: PackedStringArray = [
	"res://entities/bosses/beasts/rhino.tscn",
	"res://entities/bosses/beasts/bear.tscn",
	"res://entities/enemies/wildlife/monkey_chieftain/monkey_chieftain.tscn",
	"res://entities/bosses/dragons/ashwing_drake.tscn",
	"res://entities/bosses/fire/fire_sabretooth.tscn",
	"res://entities/bosses/fire/war_elephant.tscn",
	"res://entities/bosses/fire/pyralon.tscn",
	"res://entities/bosses/ice/frostguard_jarl/frostguard_jarl.tscn",
]

var _preset: RealBossPreset
var _full_kit: bool = false
var _saved_progress: Dictionary = {}
var _has_snapshot: bool = false
var _returning: bool = false
var _warping: bool = false

var _hud: CanvasLayer
var _hud_label: Label
var _menu: EnemyLabMenu
var _charm_station: Node
var _paused_for_catalog: bool = false
var _roster_cache: Array[PackedScene] = []
var _spawn_slot: Node3D
var _controlled: Enemy
var _animator: AnimationPlayer
var _ai_enabled: bool = true
var _paused_preview: bool = false
var _manual_move: bool = false
var _training_mode: bool = false
var _bound_training_player: Player
var _boss_anchor: Vector3 = Vector3.ZERO
var _has_boss_anchor: bool = false


static func launch(tree: SceneTree, preset: RealBossPreset, full_kit: bool) -> RealPlaySession:
	var root := tree.root
	var session := root.get_node_or_null(^"RealPlaySession") as RealPlaySession
	if session == null:
		session = RealPlaySession.new()
		session.name = &"RealPlaySession"
		root.add_child(session)
	session.start_session(preset, full_kit)
	return session


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	set_physics_process(false)
	_charm_station = FREE_CHARM_STATION.new()
	_charm_station.name = &"FreeCharmStation"
	add_child(_charm_station)
	if not get_tree().scene_changed.is_connected(_on_tree_scene_changed):
		get_tree().scene_changed.connect(_on_tree_scene_changed)


func _exit_tree() -> void:
	_unbind_training_player()
	if get_tree() != null and get_tree().scene_changed.is_connected(_on_tree_scene_changed):
		get_tree().scene_changed.disconnect(_on_tree_scene_changed)


func start_session(preset: RealBossPreset, full_kit: bool) -> void:
	if SceneManager.is_busy():
		return
	_preset = preset
	_full_kit = full_kit
	_returning = false
	_controlled = null
	_animator = null
	_training_mode = false
	_unbind_training_player()
	_teardown_lab_menu()

	# Khóa ghi save suốt phiên test level chính để bảo vệ tiến trình thật của người chơi.
	SaveManager.block_saving()
	if not _has_snapshot:
		_saved_progress = SaveManager.to_dict(GameState.progress)
		_has_snapshot = true

	if get_tree().paused:
		get_tree().paused = false
	Engine.time_scale = 1.0

	_apply_loadout(preset, full_kit)
	# Không dựng thanh RealPlayHUD hướng dẫn phím U / I / O để giữ màn hình sạch khi quay video.

	if not SceneManager.zone_changed.is_connected(_on_zone_changed):
		SceneManager.zone_changed.connect(_on_zone_changed, CONNECT_ONE_SHOT)
	SceneManager.change_zone(preset.zone_path, preset.spawn_id)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if _returning or _preset == null:
		return
	if key.keycode == KEY_U:
		return_to_hub()
		get_viewport().set_input_as_handled()
	elif key.keycode == KEY_I:
		_toggle_catalog()
		get_viewport().set_input_as_handled()
	elif key.keycode == KEY_O and not _paused_for_catalog:
		_toggle_clips_bar()
		get_viewport().set_input_as_handled()


func return_to_hub() -> void:
	if _returning or SceneManager.is_busy():
		return
	_returning = true
	_unbind_training_player()
	_close_catalog()
	_teardown_lab_menu()
	if get_tree().paused:
		get_tree().paused = false
	Engine.time_scale = 1.0
	if _has_snapshot:
		GameState.replace_progress(SaveManager.from_dict(_saved_progress))
		_has_snapshot = false
	if is_instance_valid(_spawn_slot):
		_spawn_slot.queue_free()
		_spawn_slot = null
	_controlled = null
	_animator = null
	_update_hud_text("Đang quay về phòng test...")
	if not SceneManager.zone_changed.is_connected(_on_returned_to_hub):
		SceneManager.zone_changed.connect(_on_returned_to_hub, CONNECT_ONE_SHOT)
	SceneManager.change_zone(HUB_SCENE)


func _on_returned_to_hub(_zone_path: String) -> void:
	if is_instance_valid(_hud):
		_hud.queue_free()
		_hud = null
	queue_free()


func _on_tree_scene_changed() -> void:
	if _returning:
		return
	var current := get_tree().current_scene
	if current != null and current.scene_file_path.begins_with("res://ui/menus/"):
		# Rời phiên Chơi thật về Menu chính: khôi phục tiến trình và nhả quyền đổi bùa tự do ngay.
		_returning = true
		_close_catalog()
		_teardown_lab_menu()
		if _has_snapshot:
			GameState.replace_progress(SaveManager.from_dict(_saved_progress))
			_has_snapshot = false
		if is_instance_valid(_hud):
			_hud.queue_free()
			_hud = null
		queue_free()


func _on_zone_changed(_zone_path: String) -> void:
	if _returning or _preset == null:
		return
	var current_scene := get_tree().current_scene
	if current_scene != null and current_scene.has_method(&"is_combat_ready"):
		await ZoneRoot.wait_combat_ready(current_scene)
	else:
		await get_tree().process_frame
	var player := _find_player()

	# Với các miniboss nằm sâu trong tier (Tê Giác Gió / Gấu Gió / Vua Khỉ), đặt ngay cửa trước phòng boss.
	if player != null and current_scene != null and not _preset.anchor_node_path.is_empty():
		var anchor := current_scene.get_node_or_null(NodePath(_preset.anchor_node_path)) as Node3D
		var offset := _preset.anchor_offset
		if anchor == null and not _preset.fallback_anchor_path.is_empty():
			anchor = current_scene.get_node_or_null(NodePath(_preset.fallback_anchor_path)) as Node3D
			offset = _preset.fallback_offset
		if anchor != null:
			_warping = true
			var target_pos := _snap_point_to_floor(anchor.global_position + offset)
			await SceneManager.warp_player(player, target_pos, _preset.facing)
			_warping = false

	if player != null and player.health != null:
		player.health.heal_full()
		_bind_training_player(player)

	_has_boss_anchor = false
	if current_scene != null:
		for fight_node: Node in current_scene.find_children("*", "BossFight", true, false):
			var fight := fight_node as BossFight
			if fight == null:
				continue
			if not fight.started.is_connected(_on_boss_fight_started):
				fight.started.connect(_on_boss_fight_started)
			var spawn_marker := fight.get_node_or_null(^"Spawn") as Node3D
			if spawn_marker != null and not _has_boss_anchor:
				_boss_anchor = _snap_point_to_floor(spawn_marker.global_position)
				_has_boss_anchor = true
		if not _has_boss_anchor:
			for anchor_name: String in ["Anchors/BossSpawn", "Anchors/BossFocus"]:
				var fallback := current_scene.get_node_or_null(NodePath(anchor_name)) as Node3D
				if fallback != null:
					_boss_anchor = _snap_point_to_floor(fallback.global_position)
					_has_boss_anchor = true
					break
	_ensure_lab_menu()
	_bind_target_enemy()


func is_warping() -> bool:
	return _warping


func _find_player() -> Player:
	var current := get_tree().current_scene
	if current != null:
		var direct := current.get_node_or_null(^"Player") as Player
		if direct != null:
			return direct
		for found: Node in current.find_children("*", "Player", true, false):
			if found is Player:
				return found as Player
	return get_tree().get_first_node_in_group(&"player") as Player


func _apply_loadout(preset: RealBossPreset, full_kit: bool) -> void:
	var fresh := PlayerProgress.new()
	GameState.replace_progress(fresh)

	if full_kit:
		_unlock_full_kit()
	else:
		var last_melee: WeaponData = null
		for path: String in preset.weapons:
			var w := load(path) as WeaponData
			if w != null:
				GameState.add_weapon(w)
				if w.slot == WeaponData.Slot.SWORD and not w.is_ranged():
					last_melee = w
		if last_melee != null:
			# Phải dùng set_weapon vì equip_owned_weapon giữ tay trống nếu progress.weapon đang null.
			GameState.set_weapon(last_melee)

		for ab_path: String in preset.abilities.keys():
			var ab := load(ab_path) as AbilityData
			if ab != null:
				GameState.unlock_ability(ab)
				var target_lvl := int(preset.abilities[ab_path])
				_upgrade_ability_to(ab, target_lvl)

		for ch_path: String in preset.charms:
			var ch := load(ch_path) as CharmData
			if ch != null:
				GameState.add_charm(ch)
				GameState.equip_charm(ch.id)

	for flag_id: StringName in preset.set_flags:
		GameState.set_flag(flag_id)
	for flag_id: StringName in preset.clear_flags:
		GameState.progress.flags.erase(flag_id)


func _unlock_full_kit() -> void:
	var abilities: Array[AbilityData] = []
	for path: String in _scan_tres("res://abilities/"):
		var ab := load(path) as AbilityData
		if ab != null:
			abilities.append(ab)
	var default_melee: WeaponData = null
	for path: String in _scan_tres("res://resources/combat/weapons/"):
		var w := load(path) as WeaponData
		if w != null:
			GameState.add_weapon(w)
			if w.slot == WeaponData.Slot.SWORD and not w.is_ranged():
				default_melee = w
	if default_melee != null:
		GameState.set_weapon(default_melee)
	for path: String in _scan_tres("res://resources/player/items/charms/"):
		var ch := load(path) as CharmData
		if ch != null:
			GameState.add_charm(ch)
	for ab: AbilityData in abilities:
		GameState.unlock_ability(ab)
		_upgrade_ability_to(ab, 99)


func _upgrade_ability_to(ability: AbilityData, target_level: int) -> void:
	var current_ab := ability
	while true:
		var lvl: int = GameState.get_ability_level(current_ab)
		if lvl >= target_level:
			break
		var step: SkillUpgradeData = current_ab.get_upgrade(lvl)
		if step == null:
			break
		for cost: ItemCost in step.requirements:
			if cost != null and cost.item != null:
				GameState.add_item(cost.item, cost.count)
		if not GameState.upgrade_ability(current_ab):
			break
		if step.evolves_into != null:
			current_ab = step.evolves_into


func _scan_tres(dir_path: String) -> Array[String]:
	var found: Array[String] = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return found
	dir.list_dir_begin()
	var item := dir.get_next()
	while not item.is_empty():
		var full := dir_path.path_join(item)
		if dir.current_is_dir() and not item.begins_with("."):
			found.append_array(_scan_tres(full))
		elif item.ends_with(".tres"):
			found.append(full)
		item = dir.get_next()
	dir.list_dir_end()
	return found


func _snap_point_to_floor(world_pos: Vector3) -> Vector3:
	var current := get_tree().current_scene as Node3D
	if current == null or not current.is_inside_tree():
		return world_pos
	var space := current.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(
		world_pos + Vector3(0.0, 2.5, 0.0),
		world_pos + Vector3(0.0, -6.0, 0.0),
		1
	)
	q.collide_with_areas = false
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		var p: Vector3 = hit["position"]
		return p + Vector3(0.0, 0.08, 0.0)
	return world_pos


func _ensure_hud() -> void:
	if is_instance_valid(_hud):
		return
	_hud = CanvasLayer.new()
	_hud.name = &"RealPlayHUD"
	_hud.layer = 31
	_hud.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_hud)
	var panel := PanelContainer.new()
	panel.theme = MENU_THEME
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.04, 0.06, 0.09, 0.78)
	box.border_color = Color(0.95, 0.74, 0.30, 0.65)
	box.set_border_width_all(1)
	box.set_corner_radius_all(6)
	box.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", box)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -640.0
	panel.offset_right = -16.0
	panel.offset_top = 14.0
	panel.offset_bottom = 52.0
	_hud.add_child(panel)
	_hud_label = Label.new()
	_hud_label.add_theme_font_size_override("font_size", 14)
	_hud_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	panel.add_child(_hud_label)


func _update_hud_text(text: String) -> void:
	if is_instance_valid(_hud_label):
		_hud_label.text = text


# ─── Tích hợp Menu I & O dùng chung ngay trong đấu trường level chính ─────────────

func _ensure_lab_menu() -> void:
	if is_instance_valid(_menu):
		return
	_menu = EnemyLabMenu.new()
	_menu.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_menu)
	_menu.set_in_room(true)
	if is_instance_valid(_menu._hint):
		_menu._hint.visible = false
	_menu.spawn_selected.connect(_on_spawn_selected)
	_menu.clear_selected.connect(_on_clear_selected)
	_menu.clip_selected.connect(_on_clip_selected)
	_menu.move_selected.connect(_on_move_selected)
	_menu.preview_pause_requested.connect(_on_preview_pause_requested)
	_menu.ai_changed.connect(_on_ai_changed)
	_menu.training_toggled.connect(_on_training_toggled)
	_menu.set_training_mode(_training_mode)
	_menu.dismissed.connect(_close_catalog)


func _teardown_lab_menu() -> void:
	_close_catalog()
	if is_instance_valid(_menu):
		_menu.queue_free()
		_menu = null


func _toggle_catalog() -> void:
	_ensure_lab_menu()
	if _paused_for_catalog:
		_close_catalog()
		return
	if _roster_cache.is_empty():
		for p: String in CATALOG_PATHS:
			var sc := load(p) as PackedScene
			if sc != null:
				_roster_cache.append(sc)
	_menu.show_catalog(_roster_cache)
	get_tree().paused = true
	_paused_for_catalog = true


func _close_catalog() -> void:
	if is_instance_valid(_menu):
		_menu.hide_catalog()
	if _paused_for_catalog:
		get_tree().paused = false
		_paused_for_catalog = false


func _toggle_clips_bar() -> void:
	_ensure_lab_menu()
	_bind_target_enemy()
	_menu.toggle_clips()


func _bind_target_enemy() -> void:
	_ensure_lab_menu()
	var candidate := _find_live_boss_or_nearest_enemy()
	if candidate == null or not is_instance_valid(candidate):
		_controlled = null
		_animator = null
		_menu.set_enemy("", PackedStringArray())
		_menu.set_preview_pause(false)
		return
	if candidate == _controlled and is_instance_valid(_animator) and _menu._moves.item_count > 0:
		return
	_controlled = candidate
	_ai_enabled = _controlled.process_mode != Node.PROCESS_MODE_DISABLED and _controlled.is_physics_processing()
	_paused_preview = false
	_animator = BossLabMoveAdapter.resolve_animator(_controlled)
	var clips := BossLabMoveAdapter.get_clips(_controlled, _animator)
	_menu.set_enemy(BossLabMoveAdapter.get_display_name(_controlled), clips)
	BossLabMoveAdapter.register_moves(_controlled, _menu, _on_manual_move_finished, _on_manual_intro_finished)
	_menu.set_ai(_ai_enabled)
	_menu.set_preview_pause(true, false)


func _on_boss_fight_started(boss: Node3D) -> void:
	var enemy := boss as Enemy
	if not is_instance_valid(enemy):
		return
	_controlled = enemy
	_animator = null
	_bind_target_enemy()
	_ai_enabled = true
	if is_instance_valid(_menu):
		_menu.set_ai(true)


func _find_live_boss_or_nearest_enemy() -> Enemy:
	if is_instance_valid(_controlled) and not _controlled.is_queued_for_deletion() and not _controlled.is_dead():
		return _controlled
	var current := get_tree().current_scene
	if current != null and _preset != null and not _preset.boss_hint_path.is_empty():
		var hinted := current.get_node_or_null(NodePath(_preset.boss_hint_path)) as Enemy
		if is_instance_valid(hinted) and not hinted.is_queued_for_deletion() and not hinted.is_dead():
			return hinted
	if current != null:
		for fight_node: Node in current.find_children("*", "BossFight", true, false):
			var fight := fight_node as BossFight
			if fight != null and is_instance_valid(fight.boss) and fight.boss is Enemy:
				var fb := fight.boss as Enemy
				if not fb.is_queued_for_deletion() and not fb.is_dead():
					return fb
	var player := _find_player()
	var best: Enemy = null
	var best_d2: float = INF
	if current != null:
		for node: Node in current.find_children("*", "Enemy", true, false):
			var e := node as Enemy
			if not is_instance_valid(e) or e.is_queued_for_deletion() or e.is_dead():
				continue
			var d2 := player.global_position.distance_squared_to(e.global_position) if player != null else 0.0
			if d2 < best_d2:
				best_d2 = d2
				best = e
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e := node as Enemy
		if not is_instance_valid(e) or e.is_queued_for_deletion() or e.is_dead():
			continue
		var d2 := player.global_position.distance_squared_to(e.global_position) if player != null else 0.0
		if d2 < best_d2:
			best_d2 = d2
			best = e
	return best


func _retire_room_default_bosses() -> void:
	var current := get_tree().current_scene
	if current != null:
		for fight_node: Node in current.find_children("*", "BossFight", true, false):
			var fight := fight_node as BossFight
			if fight != null:
				fight.suppress_for_lab(true)
		for enc_node: Node in current.find_children("*", "Encounter", true, false):
			for trigger_node: Node in enc_node.find_children("*", "Area3D", true, false):
				var area := trigger_node as Area3D
				if area != null:
					area.monitoring = false
					area.set_deferred(&"monitoring", false)
		if _preset != null and not _preset.boss_hint_path.is_empty():
			var hinted := current.get_node_or_null(NodePath(_preset.boss_hint_path)) as Enemy
			if is_instance_valid(hinted) and not hinted.is_queued_for_deletion():
				hinted.queue_free()
		for node: Node in current.find_children("*", "Enemy", true, false):
			var e := node as Enemy
			if is_instance_valid(e) and not e.is_queued_for_deletion():
				e.queue_free()
	if is_instance_valid(_spawn_slot):
		_spawn_slot.queue_free()
		_spawn_slot = null


func _suppress_owning_boss_fight(enemy: Enemy) -> void:
	if not is_instance_valid(enemy):
		return
	var current := get_tree().current_scene
	if current == null:
		return
	for fight_node: Node in current.find_children("*", "BossFight", true, false):
		var fight := fight_node as BossFight
		if fight != null and fight.boss == enemy:
			fight.suppress_for_lab(false)
			return


func _on_spawn_selected(scene: PackedScene) -> void:
	_close_catalog()
	_ensure_lab_menu()
	var current := get_tree().current_scene as Node3D
	var player := _find_player()
	if current == null or player == null or scene == null:
		return
	_manual_move = BossLabMoveAdapter.stop_manual_move(_controlled, _manual_move)
	_retire_room_default_bosses()

	_spawn_slot = Node3D.new()
	_spawn_slot.name = &"RealPlaySpawnSlot"
	_spawn_slot.add_to_group(Enemy.ATTACK_POOL_SCOPE)
	current.add_child(_spawn_slot)

	var spawn_pos := _boss_anchor
	if not _has_boss_anchor:
		var fwd := -player.global_basis.z.slide(Vector3.UP)
		if fwd.length_squared() < 0.001:
			fwd = Vector3(0.0, 0.0, -1.0)
		spawn_pos = _snap_point_to_floor(player.global_position + fwd.normalized() * 6.0)
	var spawned := scene.instantiate() as Enemy
	if spawned == null:
		return
	var elephant := spawned as WarElephant
	if elephant:
		elephant.auto_introduction = false
	_spawn_slot.add_child(spawned)
	spawned.global_position = spawn_pos
	spawned.face_instantly((player.global_position - spawned.global_position).slide(Vector3.UP).normalized())
	_controlled = spawned
	_animator = null
	_bind_target_enemy()
	BossLabMoveAdapter.apply_ai_state(spawned, false, player, _menu)
	_ai_enabled = false


func _on_clear_selected() -> void:
	_close_catalog()
	_ensure_lab_menu()
	_manual_move = BossLabMoveAdapter.stop_manual_move(_controlled, _manual_move)
	_retire_room_default_bosses()
	_controlled = null
	_animator = null
	_ai_enabled = false
	_menu.set_enemy("", PackedStringArray())
	_menu.set_preview_pause(false)


func _on_clip_selected(clip: StringName) -> void:
	if not is_instance_valid(_controlled):
		return
	_on_ai_changed(false)
	BossLabMoveAdapter.reset_for_clip(_controlled)
	var bird := _controlled as Pyralon
	if bird and String(clip).begins_with("pyralon/P3_") and bird.phase_three:
		bird.phase_three.set_phase_three_form(true)
	if is_instance_valid(_animator) and _animator.has_animation(clip):
		_animator.speed_scale = 1.0
		_animator.play(clip)
		_paused_preview = false
		_menu.set_playing(clip)
		_menu.set_preview_pause(true, false)


func _on_move_selected(move_id: StringName, title: String) -> void:
	if not is_instance_valid(_controlled):
		return
	_ensure_lab_menu()
	_suppress_owning_boss_fight(_controlled)
	if _ai_enabled:
		_on_ai_changed(false)
	_manual_move = BossLabMoveAdapter.stop_manual_move(_controlled, _manual_move)
	var player := _find_player()
	var outcome := BossLabMoveAdapter.play_move(_controlled, move_id, title, player, _menu)
	if bool(outcome.get(&"handled", false)):
		_manual_move = bool(outcome.get(&"manual_move", false))
		_ai_enabled = false
		_menu.set_ai(false)


func _on_preview_pause_requested() -> void:
	if not is_instance_valid(_animator):
		return
	_paused_preview = not _paused_preview
	_animator.speed_scale = 0.0 if _paused_preview else 1.0
	_menu.set_preview_pause(true, _paused_preview)


func _on_ai_changed(enabled: bool) -> void:
	_ensure_lab_menu()
	_ai_enabled = enabled
	if not is_instance_valid(_controlled):
		return
	_suppress_owning_boss_fight(_controlled)
	_manual_move = BossLabMoveAdapter.stop_manual_move(_controlled, _manual_move)
	var player := _find_player()
	BossLabMoveAdapter.apply_ai_state(_controlled, enabled, player, _menu)


func _on_manual_move_finished(_skill: EnemySkillData = null, _completed: bool = true) -> void:
	if not _manual_move:
		return
	_manual_move = false
	if is_instance_valid(_controlled):
		_controlled.target = null
		_controlled.set_physics_process(false)
	if is_instance_valid(_menu):
		_menu.set_playing(&"")


func _on_manual_intro_finished() -> void:
	if not _ai_enabled and is_instance_valid(_menu):
		_menu.set_playing(&"")


func _on_training_toggled(enabled: bool) -> void:
	_training_mode = enabled
	if is_instance_valid(_menu):
		_menu.set_training_mode(enabled)
	var player := _find_player()
	if player != null:
		_bind_training_player(player)
		if enabled and player.health != null:
			player.health.heal_full()


func _bind_training_player(player: Player) -> void:
	if _bound_training_player == player:
		return
	_unbind_training_player()
	_bound_training_player = player
	if is_instance_valid(_bound_training_player) and _bound_training_player.health != null:
		if not _bound_training_player.health.damaged.is_connected(_on_training_player_damaged):
			_bound_training_player.health.damaged.connect(_on_training_player_damaged)


func _unbind_training_player() -> void:
	if is_instance_valid(_bound_training_player) and _bound_training_player.health != null:
		if _bound_training_player.health.damaged.is_connected(_on_training_player_damaged):
			_bound_training_player.health.damaged.disconnect(_on_training_player_damaged)
	_bound_training_player = null


func _on_training_player_damaged(_amount: int) -> void:
	if _training_mode and is_instance_valid(_bound_training_player) and _bound_training_player.health != null:
		_bound_training_player.health.heal_full()
