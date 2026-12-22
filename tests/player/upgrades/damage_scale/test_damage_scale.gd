extends Node3D
## Thang sát thương 100: một đòn chuẩn = 100, máu quái nhân theo, để nâng cấp cộng được phần trăm mà vẫn là số nguyên.
##
## Use case:
## UC1 Chưa nâng cấp: số đòn kiếm / tên để hạ từng loại quái y như trước khi đổi thang.
## UC2 Mỗi cấp Luyện Kiếm / Luyện Cung tăng 25% đòn gốc, luôn là số nguyên.
## UC3 Đánh thật vào hurtbox của quái trong scene: số đòn khớp tính toán.
## UC4 Cáo không đổi: mỗi đòn mất đúng 1 máu dù đòn của quái mang số lớn.
## UC5 Nguồn phụ làm quái mất máu (cháy, gió, dội đạn, bùa) cũng theo thang mới.
##
## Chạy: Godot --headless --path . res://tests/player/upgrades/damage_scale/test_damage_scale.tscn

const HIT: int = 100
const SWORD_UPGRADE: UpgradeData = preload("res://resources/player/currency/upgrades/sword_damage.tres")
const BOW_UPGRADE: UpgradeData = preload("res://resources/player/currency/upgrades/bow_damage.tres")
const BOW: BowData = preload("res://resources/combat/weapons/bow.tres")
const PLAYER: PackedScene = preload("res://entities/player/player.tscn")
## Số đòn cơ bản để hạ, chép từ máu quái trước khi đổi thang (lúc đó một đòn = 1)
const HITS_BEFORE: Dictionary[String, int] = {
	"res://resources/enemies/burrow_beetle/burrow_beetle.tres": 1,
	"res://resources/enemies/roof_banana_grunt/roof_banana_grunt.tres": 1,
	"res://resources/enemies/enemy_1/enemy_1.tres": 3,
	"res://resources/enemies/wisp_caster/wisp_caster.tres": 3,
	"res://resources/enemies/shield_bearer/shield_bearer.tres": 4,
	"res://resources/enemies/ice/frost_caster/frost_caster_data.tres": 3,
	"res://resources/enemies/ice/ice_charger/ice_charger_data.tres": 4,
	"res://resources/enemies/ice/snow_stalker/snow_stalker_data.tres": 3,
	"res://resources/enemies/ice_penguin/ice_penguin_data.tres": 3,
	"res://resources/enemies/snow_stoat/snow_stoat_data.tres": 6,
	"res://resources/enemies/avalanche_yeti/avalanche_yeti_data.tres": 10,
	"res://resources/enemies/volcano/fire_caster/fire_caster.tres": 6,
	"res://resources/enemies/volcano/fire_spider/fire_spider.tres": 6,
	"res://resources/enemies/volcano/lava_slime/lava_slime.tres": 3,
	"res://resources/enemies/volcano/lava_slime/lava_slime_mother.tres": 20,
	"res://resources/enemies/volcano/shadow_wolf/shadow_wolf.tres": 6,
	"res://resources/enemies/volcano/soul_mask/soul_mask.tres": 6,
	"res://entities/enemies/wildlife/werewolf/werewolf_data.tres": 15,
	"res://entities/enemies/wildlife/variants/werewolf_cub/werewolf_cub_data.tres": 8,
	"res://entities/enemies/wildlife/variants/polar_bear_cub/polar_bear_cub_data.tres": 15,
	"res://entities/enemies/wildlife/variants/banana_bomber/config/banana_bomber_data.tres": 3,
	"res://entities/enemies/wildlife/monkey_grunt/monkey_grunt_data.tres": 6,
	"res://entities/enemies/wildlife/monkey_chieftain/monkey_chieftain_data.tres": 20,
	"res://entities/enemies/wildlife/armored_polar_bear/armored_polar_bear_data.tres": 45,
	"res://resources/enemies/fire_bosses/fire_sabretooth.tres": 15,
	"res://resources/enemies/fire_bosses/pyralon.tres": 32,
	"res://resources/enemies/fire_bosses/war_elephant.tres": 32,
	"res://resources/enemies/bosses/beasts/bear.tres": 36,
	"res://resources/enemies/bosses/beasts/rhino.tres": 30,
	"res://resources/enemies/bosses/dragons/ashwing_drake.tres": 40,
	"res://resources/enemies/bosses/boss_1/boss_1_data.tres": 50,
	"res://resources/enemies/bosses/forge_boss/forge_boss_data.tres": 30,
	"res://resources/enemies/bosses/fire_toad/fire_toad_data.tres": 40,
	"res://resources/enemies/bosses/fire_toad/fire_toad_solo.tres": 30,
	"res://resources/enemies/bosses/fire_toad/fire_toad_duo.tres": 22,
	"res://resources/enemies/bosses/ice/frostguard_jarl_data.tres": 60,
	"res://resources/enemies/bosses/ice/ice_usurper_data.tres": 60,
}
## Quái, đồ vật đánh thật trong scene -> số đòn gốc
const SCENES: Dictionary[String, int] = {
	"res://entities/enemies/wildlife/ice/snowman/snowman.tscn": 3,
	"res://entities/enemies/wildlife/ice/snow_mortar/snow_mortar.tscn": 4,
	"res://objects/combat/training_dummy/training_dummy.tscn": 5,
	"res://objects/combat/spawner_cage/spawner_cage.tscn": 10,
	"res://objects/combat/spider_web/web_patch.tscn": 4,
	"res://objects/ice_puzzle/ice_pillar/ice_pillar.tscn": 3,
}

var _fails: int = 0
var _checks: int = 0


func _ready() -> void:
	SaveManager.block_saving()
	_run.call_deferred()


func _run() -> void:
	GameState.replace_progress(PlayerProgress.new())
	_test_data()
	_test_upgrades()
	await _test_scenes()
	await _test_player()
	_test_secondary_sources()
	print("DAMAGE_SCALE RESULT checks=%d fails=%d" % [_checks, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


func _test_data() -> void:
	for index in 3:
		var slash := load("res://resources/combat/attacks/sword/sword_slash_%d.tres" % (index + 1)) as AttackData
		_check(slash.damage == HIT, "UC1 nhát kiếm %d = %d" % [index + 1, slash.damage])
	_check(BOW.get_shot_damage(1.0) == HIT and BOW.get_shot_damage(0.0) == HIT, "UC1 tên bắn nhanh / kéo căng đều = %d" % HIT)
	for path: String in HITS_BEFORE:
		var hp: int = load(path).get(&"max_health")
		_check(_hits(hp, HIT) == HITS_BEFORE[path] and hp == HITS_BEFORE[path] * HIT,
			"UC1 %s: %d máu, %d đòn" % [path.get_file(), hp, _hits(hp, HIT)])


func _test_upgrades() -> void:
	for upgrade: UpgradeData in [SWORD_UPGRADE, BOW_UPGRADE]:
		var effect := upgrade.effect as StatUpgradeEffect
		for level in range(1, 4):
			var totals: Dictionary[StringName, float] = {}
			effect.collect_stat_bonuses(level, totals)
			_check(is_equal_approx(totals[effect.stat], 25.0 * level), "UC2 %s cấp %d cộng %d" % [upgrade.id, level, totals[effect.stat]])
		_check("25%" in upgrade.description and not "+1" in upgrade.description, "UC2 mô tả %s ghi 25%%" % upgrade.id)


func _test_scenes() -> void:
	for path: String in SCENES:
		var target := (load(path) as PackedScene).instantiate() as Node3D
		add_child(target)
		target.process_mode = Node.PROCESS_MODE_DISABLED
		await get_tree().process_frame
		var hurtbox := target.find_child("HurtboxComponent", true, false) as HurtboxComponent
		_check(hurtbox != null and hurtbox.health != null, "UC3 %s có hurtbox" % path.get_file())
		if hurtbox != null and hurtbox.health != null:
			var count := 0
			while not hurtbox.health.is_dead() and count < 60:
				var info := DamageInfo.new(HIT)
				info.ignores_invincibility = true
				hurtbox.receive_hit(info)
				count += 1
				if hurtbox.health.current_health == hurtbox.health.max_health:
					break
			_check(count == SCENES[path], "UC3 %s vỡ / gục sau %d đòn (cần %d)" % [path.get_file(), count, SCENES[path]])
		target.queue_free()
		await get_tree().process_frame


func _test_player() -> void:
	var player := PLAYER.instantiate() as Player
	add_child(player)
	await get_tree().process_frame
	var sword: AttackData = load("res://resources/combat/attacks/sword/sword_slash_1.tres")
	GameState.add_currency(&"soul_jade", 1000)
	for level in range(0, 4):
		if level > 0:
			GameState.buy_upgrade(SWORD_UPGRADE)
			GameState.buy_upgrade(BOW_UPGRADE)
			await get_tree().process_frame
		var bonus_sword: int = player.get_weapon_damage_stat_bonus(WeaponData.Slot.SWORD)
		var bonus_bow: int = player.get_weapon_damage_stat_bonus(WeaponData.Slot.BOW)
		_check(sword.damage + bonus_sword == 100 + 25 * level and BOW.full_damage + bonus_bow == 100 + 25 * level,
			"UC2 luyện thật cấp %d: kiếm %d, cung %d" % [level, sword.damage + bonus_sword, BOW.full_damage + bonus_bow])
	var before: int = player.health.current_health
	var heavy := DamageInfo.new(3 * HIT)
	heavy.ignores_invincibility = true
	(player.get_node("HurtboxComponent") as HurtboxComponent).receive_hit(heavy)
	_check(before - player.health.current_health == 1, "UC4 cáo trúng đòn 300 chỉ mất 1 máu")
	player.queue_free()
	await get_tree().process_frame


func _test_secondary_sources() -> void:
	_check((load("res://resources/combat/fire/burn_lava.tres") as BurnData).tick_damage == HIT, "UC5 lửa cháy mỗi nhịp = 100")
	_check(WindBlastData.new().damage == HIT, "UC5 gió thổi = 100")
	_check(AttackData.new().damage == HIT, "UC5 đòn chưa ghi số lấy mặc định 100")
	var charm: Resource = load("res://resources/player/items/charms/special/timebreak_charm.tres")
	_check(charm.get(&"effects")[0] != null and _find_damage(charm) == 4 * HIT, "UC5 bùa Phá Thời = 400 (%d)" % _find_damage(charm))
	_check(is_equal_approx(_wrath_bonus(), HIT), "UC5 bùa Phẫn Nộ vẫn cộng một đòn chuẩn")


func _find_damage(charm: Resource) -> int:
	for effect: Resource in charm.get(&"effects"):
		for info: Dictionary in effect.get_property_list():
			var value: Variant = effect.get(info["name"])
			if value is Resource and (value as Resource).get(&"damage") is int:
				return (value as Resource).get(&"damage")
	return -1


func _wrath_bonus() -> float:
	var charm: Resource = load("res://resources/player/items/charms/combat/wrath_charm.tres")
	return charm.get(&"effects")[0].get(&"bonus")


func _hits(hp: int, damage: int) -> int:
	return ceili(float(hp) / float(damage))


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
	print("%s %s" % ["PASS" if ok else "FAIL", message])
