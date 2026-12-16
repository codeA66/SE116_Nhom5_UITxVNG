class_name BossLabMoveAdapter
extends RefCounted
## Bộ điều phối dùng chung cho Menu O ở cả AnimationLab và RealPlaySession (phòng boss thật):
## đăng ký danh sách chiêu thức, phát/dừng chiêu thủ công, và bật/tắt AI đồng nhất cho mọi loại boss.


static func resolve_animator(enemy: Enemy) -> AnimationPlayer:
	if not is_instance_valid(enemy):
		return null
	if enemy.has_method(&"animation_player"):
		var ap := enemy.call(&"animation_player") as AnimationPlayer
		if ap != null:
			return ap
	var direct := enemy.get_node_or_null(^"AnimationPlayer") as AnimationPlayer
	if direct != null:
		return direct
	return enemy.find_child("AnimationPlayer", true, false) as AnimationPlayer


static func get_display_name(enemy: Enemy) -> String:
	if not is_instance_valid(enemy):
		return ""
	if enemy.data != null and not enemy.data.display_name.is_empty():
		return enemy.data.display_name
	return String(enemy.name)


static func get_clips(enemy: Enemy, animator: AnimationPlayer) -> PackedStringArray:
	if not is_instance_valid(enemy) or animator == null:
		return PackedStringArray()
	if enemy is WarElephant or enemy is FireSabretooth:
		if animator.has_animation_library(&""):
			return animator.get_animation_library(&"").get_animation_list()
	return animator.get_animation_list()


static func register_moves(
	enemy: Enemy,
	menu: EnemyLabMenu,
	on_move_finished: Callable,
	on_intro_finished: Callable
) -> void:
	if not is_instance_valid(enemy) or menu == null:
		return
	var elephant := enemy as WarElephant
	if elephant:
		if not elephant.skill_finished.is_connected(on_move_finished):
			elephant.skill_finished.connect(on_move_finished)
		if elephant.introduction and not elephant.introduction.finished.is_connected(on_intro_finished):
			elephant.introduction.finished.connect(on_intro_finished)
		menu.set_elephant_moves(elephant.wildlife.skills)
		if elephant.phase:
			if not elephant.phase.finished.is_connected(on_intro_finished):
				elephant.phase.finished.connect(on_intro_finished)
			menu.add_move(ElephantPhase.MOVE_ID, ElephantPhase.MOVE_TITLE)
			menu.add_move(&"elephant_toggle_phase_two", "P2 · Bật / Tắt nhanh Phase 2")
			menu.add_move(&"elephant_p2_triple_stomp", "P2 · Giẫm 3 lần liên hoàn")
			menu.add_move(&"elephant_p2_fast_waves", "P2 · Quật vòi 2 sóng lava nhanh")
			menu.add_move(&"elephant_p2_dash_slash", "P2 · Lướt quật vòi dung nham (4 lần)")
		return

	var tiger := enemy as FireSabretooth
	if tiger:
		var phase := tiger.get_node_or_null(^"Phase") as SabretoothPhase
		if phase:
			if not phase.finished.is_connected(on_intro_finished):
				phase.finished.connect(on_intro_finished)
			menu.add_move(SabretoothPhase.MOVE_ID, SabretoothPhase.MOVE_TITLE)
		for skill: EnemySkillData in tiger.wildlife.skills:
			menu.add_move(skill.skill_id, (skill as SabretoothSkill).title)
		if not tiger.skill_finished.is_connected(on_move_finished):
			tiger.skill_finished.connect(on_move_finished)
		return

	var bird := enemy as Pyralon
	if bird:
		if bird.phase:
			if not bird.phase.finished.is_connected(on_intro_finished):
				bird.phase.finished.connect(on_intro_finished)
			menu.add_move(PyralonPhase.MOVE_ID, PyralonPhase.MOVE_TITLE)
		if bird.phase_three:
			if not bird.phase_three.finished.is_connected(on_intro_finished):
				bird.phase_three.finished.connect(on_intro_finished)
			menu.add_move(PyralonPhaseThree.MOVE_TRANSFORM, PyralonPhaseThree.TITLE_TRANSFORM)
			menu.add_move(PyralonPhaseThree.MOVE_SUPER_SAIYAN, PyralonPhaseThree.TITLE_SUPER_SAIYAN)
			menu.add_move(PyralonPhaseThree.MOVE_DESCEND_KNEEL, PyralonPhaseThree.TITLE_DESCEND_KNEEL)
		for id: StringName in Pyralon.MOVE_TITLES:
			menu.add_move(id, Pyralon.MOVE_TITLES[id])
		var pyralon_done := on_move_finished.bind(null, true)
		if not bird.preview_finished.is_connected(pyralon_done):
			bird.preview_finished.connect(pyralon_done)
		return

	var drake := enemy as AshwingDrake
	if drake:
		if drake.intro:
			if not drake.intro.finished.is_connected(on_intro_finished):
				drake.intro.finished.connect(on_intro_finished)
			menu.add_move(AshwingIntro.MOVE_ID, AshwingIntro.MOVE_TITLE)
		if drake.cyclone_surge:
			if not drake.cyclone_surge.finished.is_connected(on_intro_finished):
				drake.cyclone_surge.finished.connect(on_intro_finished)
			menu.add_move(AshwingCycloneSurge.MOVE_ID, AshwingCycloneSurge.MOVE_TITLE)
		for id: StringName in AshwingDrake.PHASE1_MOVE_TITLES:
			menu.add_move(id, AshwingDrake.PHASE1_MOVE_TITLES[id])
		for id: StringName in AshwingDrake.PHASE2_MOVE_TITLES:
			menu.add_move(id, AshwingDrake.PHASE2_MOVE_TITLES[id])
		menu.add_move(AshwingDrake.DEATH_MOVE_ID, AshwingDrake.DEATH_MOVE_TITLE)
		var drake_done := on_move_finished.bind(null, true)
		if not drake.preview_finished.is_connected(drake_done):
			drake.preview_finished.connect(drake_done)
		return

	if enemy.has_method(&"get_lab_moves") and enemy.has_method(&"play_lab_move"):
		for move: Dictionary in enemy.call(&"get_lab_moves"):
			menu.add_move(move[&"id"], move[&"title"])
		if enemy.has_signal(&"preview_finished"):
			var generic_done := on_move_finished.bind(null, true)
			if not enemy.is_connected(&"preview_finished", generic_done):
				enemy.connect(&"preview_finished", generic_done)


static func stop_manual_move(enemy: Enemy, manual_move: bool) -> bool:
	if not is_instance_valid(enemy):
		return false
	var bird := enemy as Pyralon
	if bird:
		if bird.phase:
			bird.phase.cancel_preview()
		if bird.phase_three:
			bird.phase_three.cancel_preview()
		if bird.is_previewing():
			bird.reset_combat()
			return false
	var phase := enemy.get_node_or_null(^"Phase") as SabretoothPhase
	if phase:
		phase.cancel_preview()
	var tiger := enemy as FireSabretooth
	if tiger:
		tiger.stop_preview_skill()
		return false
	var drake := enemy as AshwingDrake
	if drake:
		drake.cancel_introduction()
		if drake.cyclone_surge:
			drake.cyclone_surge.cancel_preview()
		if drake.is_previewing_move():
			drake.reset_combat(false)
			return false
	if enemy.has_method(&"stop_lab_move") and enemy.has_method(&"is_previewing_move") and bool(enemy.call(&"is_previewing_move")):
		enemy.call(&"stop_lab_move")
		return false
	var elephant := enemy as WarElephant
	if elephant:
		elephant.cancel_introduction()
		if elephant.phase:
			elephant.phase.cancel_preview()
		if manual_move and elephant.state_machine:
			elephant.state_machine.transition_to(&"Idle")
		return false
	return false


static func reset_for_clip(enemy: Enemy) -> void:
	if not is_instance_valid(enemy):
		return
	if enemy is FireSabretooth:
		(enemy as FireSabretooth).restore_preview()
	var bird := enemy as Pyralon
	if bird:
		bird.reset_combat()
	var drake := enemy as AshwingDrake
	if drake:
		drake.reset_combat(drake.is_petrified() or drake.encounter_complete)
	var wind_beast := enemy as WindBeastBoss
	if wind_beast:
		wind_beast.reset_combat()


static func apply_ai_state(enemy: Enemy, enabled: bool, player: Player, menu: EnemyLabMenu) -> void:
	if not is_instance_valid(enemy):
		return
	# Đánh thức boss đang đặt sẵn trong BossFight (PROCESS_MODE_DISABLED) để AI / chiêu hoạt động bình thường.
	enemy.process_mode = Node.PROCESS_MODE_INHERIT
	if enemy is FireSabretooth:
		var tiger := enemy as FireSabretooth
		tiger.restore_preview()
		if enabled:
			tiger.resume_combat()
	elif enemy is Pyralon:
		(enemy as Pyralon).reset_combat()
	elif enemy is AshwingDrake:
		var drake := enemy as AshwingDrake
		drake.cancel_introduction()
		drake.cancel_phase1_attacks()
		if drake.is_petrified() or drake.encounter_complete:
			drake.reset_combat(true)
	elif enemy is WindBeastBoss:
		(enemy as WindBeastBoss).reset_combat()

	enemy.velocity = Vector3.ZERO
	if enemy.state_machine:
		enemy.state_machine.set_physics_process(enabled)
		if enemy.state_machine.has_state(&"Idle"):
			enemy.state_machine.transition_to(&"Idle")
	enemy.hurtbox.invulnerable = not enabled
	enemy.set_dormant(not enabled)
	enemy.set_physics_process(enabled)
	if enemy.wind_receiver:
		enemy.wind_receiver.clear_push()
		enemy.wind_receiver.enabled = enabled
	if enabled:
		var wild := enemy as WildEnemy
		if wild:
			wild.receive_rally(player)
		enemy.target = player
	else:
		enemy.target = null
	if menu != null:
		menu.set_ai(enabled)


static func play_move(
	enemy: Enemy,
	id: StringName,
	title: String,
	player: Player,
	menu: EnemyLabMenu
) -> Dictionary:
	var result := {&"handled": false, &"manual_move": false, &"prepare_preview": false, &"reset_pose": false}
	if not is_instance_valid(enemy):
		return result
	enemy.process_mode = Node.PROCESS_MODE_INHERIT
	if enemy.state_machine:
		enemy.state_machine.set_physics_process(true)

	var bird := enemy as Pyralon
	if bird:
		result[&"handled"] = true
		if id == PyralonPhase.MOVE_ID and bird.phase:
			if bird.phase_three:
				bird.phase_three.set_phase_three_form(false)
			bird.restore_preview()
			menu.set_playing(StringName(title))
			bird.phase.preview(player)
			result[&"prepare_preview"] = true
			return result
		if id == PyralonPhaseThree.MOVE_TRANSFORM and bird.phase_three:
			bird.restore_preview()
			menu.set_playing(StringName(title))
			bird.phase_three.preview_transform(player)
			result[&"prepare_preview"] = true
			return result
		if id == PyralonPhaseThree.MOVE_SUPER_SAIYAN and bird.phase_three:
			bird.restore_preview()
			menu.set_playing(StringName(title))
			bird.phase_three.preview_super_saiyan()
			result[&"prepare_preview"] = true
			return result
		if id == PyralonPhaseThree.MOVE_DESCEND_KNEEL and bird.phase_three:
			bird.restore_preview()
			menu.set_playing(StringName(title))
			bird.phase_three.preview_descend_kneel()
			result[&"prepare_preview"] = true
			return result
		if Pyralon.MOVE_TITLES.has(id):
			menu.set_playing(StringName(title))
			bird.play_move(id, player)
			result[&"manual_move"] = true
			result[&"prepare_preview"] = true
			return result
		result[&"handled"] = false
		return result

	var tiger := enemy as FireSabretooth
	if tiger:
		if id == SabretoothPhase.MOVE_ID:
			var phase := tiger.get_node_or_null(^"Phase") as SabretoothPhase
			if phase:
				tiger.restore_preview()
				menu.set_playing(StringName(title))
				phase.preview(player)
				result[&"handled"] = true
				result[&"prepare_preview"] = true
			return result
		for entry: EnemySkillData in tiger.wildlife.skills:
			if entry.skill_id == id:
				menu.set_playing(StringName(title))
				tiger.preview_skill(entry as SabretoothSkill, player)
				result[&"handled"] = true
				result[&"manual_move"] = true
				result[&"prepare_preview"] = true
				return result

	var drake := enemy as AshwingDrake
	if drake:
		if AshwingDrake.PHASE1_MOVE_TITLES.has(id):
			menu.set_playing(StringName(title))
			drake.play_phase1_move(id, player)
			result[&"handled"] = true
			result[&"manual_move"] = true
			result[&"prepare_preview"] = true
			return result
		if AshwingDrake.PHASE2_MOVE_TITLES.has(id):
			menu.set_playing(StringName(title))
			drake.play_phase2_move(id, player)
			result[&"handled"] = true
			result[&"manual_move"] = true
			result[&"prepare_preview"] = true
			return result
		if id == AshwingDrake.DEATH_MOVE_ID:
			menu.set_playing(StringName(title))
			drake.play_petrify_death_preview(player)
			result[&"handled"] = true
			result[&"manual_move"] = true
			result[&"prepare_preview"] = true
			return result
		if id == AshwingCycloneSurge.MOVE_ID:
			if drake.cyclone_surge.preview(player):
				menu.set_playing(StringName(title))
			result[&"handled"] = true
			result[&"prepare_preview"] = true
			return result
		if id == AshwingIntro.MOVE_ID:
			menu.set_playing(StringName(title))
			drake.play_introduction(player)
			result[&"handled"] = true
			result[&"prepare_preview"] = true
			return result

	if enemy.has_method(&"play_lab_move"):
		result[&"handled"] = true
		result[&"prepare_preview"] = true
		if bool(enemy.call(&"play_lab_move", id, player)):
			result[&"manual_move"] = true
			menu.set_playing(StringName(title))
		return result

	var elephant := enemy as WarElephant
	if elephant:
		result[&"handled"] = true
		result[&"prepare_preview"] = true
		result[&"reset_pose"] = id != &"introduction" and id != ElephantPhase.MOVE_ID
		menu.set_playing(StringName(title))
		if id == &"introduction":
			elephant.play_introduction(player, true)
			return result
		if id == ElephantPhase.MOVE_ID and elephant.phase:
			elephant.phase.preview(player)
			return result
		if id == &"elephant_toggle_phase_two":
			var next_p2 := elephant.phase != null and not elephant.phase.is_in_phase_two
			elephant.set_phase_two_instant(next_p2)
			menu.set_playing(&"Phase 2 (Dung nham vàng-cam)" if next_p2 else &"Phase 1")
			return result
		var mapped_kind := -1
		if id == &"elephant_p2_triple_stomp":
			mapped_kind = ElephantSkill.Kind.STOMP
		elif id == &"elephant_p2_fast_waves":
			mapped_kind = ElephantSkill.Kind.SWEEP
		elif id == &"elephant_p2_dash_slash":
			mapped_kind = ElephantSkill.Kind.CHARGE
		if mapped_kind >= 0:
			if not elephant.is_in_phase_two():
				elephant.set_phase_two_instant(true)
			for entry: EnemySkillData in elephant.wildlife.skills:
				var es := entry as ElephantSkill
				if es != null and es.kind == mapped_kind:
					elephant.target = player
					elephant.set_physics_process(true)
					elephant.begin_preview_skill(es)
					result[&"manual_move"] = true
					return result
			return result
		for skill: EnemySkillData in elephant.wildlife.skills:
			if skill.skill_id == id:
				elephant.target = player
				elephant.set_physics_process(true)
				elephant.begin_preview_skill(skill)
				result[&"manual_move"] = true
				return result
	return result
