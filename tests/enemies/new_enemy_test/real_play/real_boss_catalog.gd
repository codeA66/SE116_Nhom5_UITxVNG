class_name RealBossCatalog
extends RefCounted
## Danh sách 7 boss thuộc các level chơi chính (Map Gió & Map Lửa) và gói tiến độ chuẩn tại mỗi phòng.


static func get_presets() -> Array[RealBossPreset]:
	var list: Array[RealBossPreset] = []

	# 1. Tê Giác Gió — Map Gió Tầng 1 (phòng bí mật 08, chuẩn bị bước qua barrier vào kích encounter)
	var p1 := RealBossPreset.new()
	p1.id = &"wind_rhino"
	p1.title = "1. Tê Giác Gió"
	p1.subtitle = "Map Gió · Tầng 1 (Phòng bí mật 08)"
	p1.zone_group = "Map Gió"
	p1.zone_path = "res://levels/zone_1_wind/level_1/tiers/tier_1.tscn"
	p1.spawn_id = &""
	p1.anchor_node_path = "Rooms/Tier1/Room08RelicRoom/WolfFightExitLanding"
	p1.fallback_anchor_path = "Rooms/Tier1/Room08RelicRoom/WolfFightBarrier"
	p1.anchor_offset = Vector3(0.0, 0.15, 0.0)
	p1.fallback_offset = Vector3(4.6, 0.15, 0.0)
	p1.facing = Vector3(-1.0, 0.0, 0.0)
	p1.weapons = ["res://resources/combat/weapons/sword.tres"]
	p1.abilities = {
		"res://abilities/dash/dash.tres": 1,
		"res://abilities/wind_blast/wind_blast.tres": 1,
	}
	p1.clear_flags = [&"level_1.secret_wolf_defeated"]
	p1.boss_hint_path = "Rooms/Tier1/Room08RelicRoom/WolfFight/Enemies/Rhino"
	list.append(p1)

	# 2. Gấu Gió (Vân Hùng Linh Thủ) — Map Gió Tầng 2 (phòng 26, đứng ngay ngoài cửa vào đánh boss)
	var p2 := RealBossPreset.new()
	p2.id = &"wind_bear"
	p2.title = "2. Gấu Gió (Vân Hùng)"
	p2.subtitle = "Map Gió · Tầng 2 (Phòng Kho Báu 26)"
	p2.zone_group = "Map Gió"
	p2.zone_path = "res://levels/zone_1_wind/level_1/tiers/tier_2.tscn"
	p2.spawn_id = &"zone_1_wind.t2.ferry_landing"
	p2.anchor_node_path = "Rooms/Tier2/T2Room26Treasure/BearFightExitLanding"
	p2.fallback_anchor_path = "Rooms/Tier2/T2Room26Treasure/BearFightBarrier"
	p2.anchor_offset = Vector3(0.0, 0.15, 0.0)
	p2.fallback_offset = Vector3(4.6, 0.15, 0.0)
	p2.facing = Vector3(-1.0, 0.0, 0.0)
	p2.weapons = [
		"res://resources/combat/weapons/sword.tres",
		"res://resources/combat/weapons/bow.tres",
	]
	p2.abilities = {
		"res://abilities/dash/dash.tres": 2,
		"res://abilities/wind_blast/wind_blast.tres": 2,
	}
	p2.charms = [
		"res://resources/player/items/charms/heart_charm.tres",
		"res://resources/player/items/charms/utility/light_step_charm.tres",
	]
	p2.set_flags = [&"level_1.secret_wolf_defeated"]
	p2.clear_flags = [&"level_1.enc_bear_miniboss", &"level_1.bear_wind_seal"]
	p2.boss_hint_path = "Rooms/Tier2/T2Room26Treasure/BearFight/Enemies/WindBear"
	list.append(p2)

	# 3. Vua Khỉ — Map Gió Tầng 3 (đứng ngay trước cổng FiveBananaGate hướng vào BossRoom)
	var p3 := RealBossPreset.new()
	p3.id = &"monkey_king"
	p3.title = "3. Vua Khỉ"
	p3.subtitle = "Map Gió · Tầng 3 (Thánh Điện + Hồn Linh)"
	p3.zone_group = "Map Gió"
	p3.zone_path = "res://levels/zone_1_wind/level_1/tiers/tier_3.tscn"
	p3.spawn_id = &"level_1.tier3_entry"
	p3.anchor_node_path = "Rooms/Tier3/OfferingPuzzle/FiveBananaGate"
	p3.anchor_offset = Vector3(0.0, 0.25, 5.5)
	p3.facing = Vector3(0.0, 0.0, -1.0)
	p3.weapons = [
		"res://resources/combat/weapons/sword.tres",
		"res://resources/combat/weapons/bow.tres",
	]
	p3.abilities = {
		"res://abilities/dash/dash.tres": 2,
		"res://abilities/wind_blast/wind_blast.tres": 2,
		"res://abilities/wind_tornado/wind_tornado.tres": 1,
	}
	p3.charms = [
		"res://resources/player/items/charms/heart_charm.tres",
		"res://resources/player/items/charms/swift_slash_charm.tres",
		"res://resources/player/items/charms/utility/light_step_charm.tres",
	]
	# Mở sẵn cổng 5 chuối và đủ ấn gió để vào thẳng sảnh boss rồi chạy WindSoulSequence khi thắng.
	p3.set_flags = [
		&"level_1.secret_wolf_defeated",
		&"level_1.enc_bear_miniboss",
		&"level_1.bear_wind_seal",
		&"level_1.tier3_offerings_completed",
	]
	p3.boss_hint_path = "Rooms/Tier3/Rooms/BossRoom/KingRetinue/MonkeyKing"
	list.append(p3)

	# 4. Rồng Gió Ashwing — Đỉnh Map Gió Final Boss
	var p4 := RealBossPreset.new()
	p4.id = &"ashwing"
	p4.title = "4. Rồng Gió Ashwing"
	p4.subtitle = "Map Gió · Final Boss (Đấu Trường Gió)"
	p4.zone_group = "Map Gió"
	p4.zone_path = "res://levels/zone_1_wind/final_boss/wind_final_arena.tscn"
	p4.spawn_id = &"wind_final_entry"
	p4.weapons = [
		"res://resources/combat/weapons/sword.tres",
		"res://resources/combat/weapons/bow.tres",
	]
	p4.abilities = {
		"res://abilities/dash/dash.tres": 99,
		"res://abilities/wind_blast/wind_blast.tres": 99,
		"res://abilities/wind_tornado/wind_tornado.tres": 2,
	}
	p4.charms = [
		"res://resources/player/items/charms/heart_charm.tres",
		"res://resources/player/items/charms/swift_slash_charm.tres",
		"res://resources/player/items/charms/combat/keen_eye_charm.tres",
	]
	p4.set_flags = [
		&"level_1.secret_wolf_defeated",
		&"level_1.enc_bear_miniboss",
		&"level_1.bear_wind_seal",
		&"level_1.tier3_offerings_completed",
	]
	p4.clear_flags = [&"zone.wind.cleared"]
	list.append(p4)

	# 5. Hổ Dung Nham — Map Lửa Tầng 1
	var p5 := RealBossPreset.new()
	p5.id = &"fire_tiger"
	p5.title = "5. Hổ Dung Nham"
	p5.subtitle = "Map Lửa · Tầng 1 (Đấu Trường Hổ)"
	p5.zone_group = "Map Lửa"
	p5.zone_path = "res://levels/zone_2_fire/tier_1/tiger_arena/tiger_arena.tscn"
	p5.spawn_id = &"tiger_arena_entry"
	p5.weapons = [
		"res://resources/combat/weapons/sword.tres",
		"res://resources/combat/weapons/bow.tres",
	]
	p5.abilities = {
		"res://abilities/dash/dash.tres": 99,
		"res://abilities/wind_blast/wind_blast.tres": 99,
		"res://abilities/wind_tornado/wind_tornado.tres": 99,
	}
	p5.charms = [
		"res://resources/player/items/charms/heart_charm.tres",
		"res://resources/player/items/charms/swift_slash_charm.tres",
		"res://resources/player/items/charms/combat/keen_eye_charm.tres",
	]
	p5.set_flags = [&"zone.wind.cleared"]
	p5.clear_flags = [&"level_3.boss_defeated", &"level_3.tiger.intro_seen"]
	list.append(p5)

	# 6. Voi Chiến — Map Lửa Tầng 2
	var p6 := RealBossPreset.new()
	p6.id = &"war_elephant"
	p6.title = "6. Voi Chiến"
	p6.subtitle = "Map Lửa · Tầng 2 (Đấu Trường Voi)"
	p6.zone_group = "Map Lửa"
	p6.zone_path = "res://levels/zone_2_fire/tier_2/elephant_arena/elephant_arena.tscn"
	p6.spawn_id = &"elephant_arena_entry"
	p6.weapons = [
		"res://resources/combat/weapons/sword.tres",
		"res://resources/combat/weapons/fire_sword.tres",
		"res://resources/combat/weapons/bow.tres",
	]
	p6.abilities = {
		"res://abilities/dash/dash.tres": 99,
		"res://abilities/wind_blast/wind_blast.tres": 99,
		"res://abilities/wind_tornado/wind_tornado.tres": 99,
		"res://abilities/flame_breath/flame_breath.tres": 1,
		"res://abilities/lava_boots/lava_boots.tres": 1,
	}
	p6.charms = [
		"res://resources/player/items/charms/heart_charm.tres",
		"res://resources/player/items/charms/swift_slash_charm.tres",
		"res://resources/player/items/charms/combat/fire_arrow_charm.tres",
		"res://resources/player/items/charms/combat/wrath_charm.tres",
	]
	p6.set_flags = [&"zone.wind.cleared", &"level_3.boss_defeated"]
	p6.clear_flags = [&"level_3.t2_boss_defeated"]
	list.append(p6)

	# 7. Pyralon — Map Lửa Final Boss
	var p7 := RealBossPreset.new()
	p7.id = &"pyralon"
	p7.title = "7. Pyralon"
	p7.subtitle = "Map Lửa · Final Boss (Đấu Trường Pyralon)"
	p7.zone_group = "Map Lửa"
	p7.zone_path = "res://levels/zone_2_fire/level_3/pyralon_arena/pyralon_arena.tscn"
	p7.spawn_id = &"pyralon_arena_entry"
	p7.weapons = [
		"res://resources/combat/weapons/sword.tres",
		"res://resources/combat/weapons/fire_sword.tres",
		"res://resources/combat/weapons/bow.tres",
	]
	p7.abilities = {
		"res://abilities/dash/dash.tres": 99,
		"res://abilities/wind_blast/wind_blast.tres": 99,
		"res://abilities/wind_tornado/wind_tornado.tres": 99,
		"res://abilities/flame_breath/flame_breath.tres": 99,
		"res://abilities/flame_breath/fire_rain/fire_rain.tres": 2,
		"res://abilities/lava_boots/lava_boots.tres": 99,
	}
	p7.charms = [
		"res://resources/player/items/charms/heart_charm.tres",
		"res://resources/player/items/charms/swift_slash_charm.tres",
		"res://resources/player/items/charms/combat/fire_arrow_charm.tres",
		"res://resources/player/items/charms/combat/wrath_charm.tres",
		"res://resources/player/items/charms/special/timebreak_charm.tres",
	]
	p7.set_flags = [&"zone.wind.cleared", &"level_3.boss_defeated", &"level_3.t2_boss_defeated"]
	p7.clear_flags = [&"zone_2_fire.t3.pyralon_defeated", &"zone_2_fire.t3.pyralon_intro_seen"]
	list.append(p7)

	return list
