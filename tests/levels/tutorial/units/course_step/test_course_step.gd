extends Node
## Test nguồn mở cổng của khu tutorial: CourseStep (đếm tiến độ) và ArcheryTarget (bia bắn cung).
##
## ===== TEST CASE =====
## TC01 CourseStep required = 3: 2 lần chưa xong, lần 3 xong, activated phát đúng 1 lần.
## TC02 StoneGate thật có sources = [step]: complete() -> cổng mở.
## TC03 ArcheryTarget trúng đòn -> phát hit, thành nguồn đang bật, máu vẫn đầy.
## TC05 Signal nguồn không tham số (player_entered, cleared) cũng cộng tiến độ.
## TC04 progress_sources + progress_signal: tín hiệu có tham số của node nguồn cộng tiến độ.

const GATE: PackedScene = preload("res://objects/gates/stone_gate/stone_gate.tscn")
const TARGET: PackedScene = preload("res://levels/tutorial/course/archery_target/archery_target.tscn")

var _fails: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var step := CourseStep.new()
	step.required = 3
	add_child(step)
	var fired: Array[int] = [0]
	step.activated.connect(func() -> void: fired[0] += 1)
	step.add_progress()
	step.add_progress()
	_check(not step.is_active() and step.count == 2, "TC01 hai lần chưa đủ")
	step.add_progress()
	_check(step.is_active(), "TC01 lần ba là xong")
	step.add_progress()
	_check(fired[0] == 1 and step.count == 3, "TC01 activated phát đúng 1 lần, count kẹp ở 3")

	var gate_step := CourseStep.new()
	add_child(gate_step)
	var gate := GATE.instantiate() as StoneGate
	gate.sources = [gate_step]
	add_child(gate)
	await get_tree().process_frame
	_check(not gate.is_open, "TC02 cổng đóng khi chặng chưa xong")
	gate_step.complete()
	_check(gate.is_open, "TC02 chặng xong thì cổng mở")

	var target := TARGET.instantiate() as ArcheryTarget
	add_child(target)
	await get_tree().process_frame
	var hits: Array[int] = [0]
	target.hit.connect(func() -> void: hits[0] += 1)
	_check(not target.is_active(), "TC03 bia chưa trúng thì chưa bật")
	var info := DamageInfo.new()
	info.amount = 1
	var hurtbox := target.get_node(^"HurtboxComponent") as HurtboxComponent
	_check(hurtbox.collision_layer & 4 != 0, "TC03 bia nằm lớp enemy để mũi tên trúng")
	hurtbox.receive_hit(info)
	var health := target.get_node(^"HealthComponent") as HealthComponent
	_check(hits[0] == 1 and target.is_active(), "TC03 trúng thì phát hit và bật")
	_check(health.current_health == health.max_health, "TC03 máu bia vẫn đầy")

	var counted := CourseStep.new()
	counted.required = 2
	var source_box := HurtboxComponent.new()
	add_child(source_box)
	counted.progress_sources = [source_box]
	counted.progress_signal = &"hurt"
	add_child(counted)
	source_box.hurt.emit(DamageInfo.new(), 1)
	_check(counted.count == 1, "TC04 tín hiệu nguồn cộng 1 (thấy %d)" % counted.count)
	source_box.hurt.emit(DamageInfo.new(), 1)
	_check(counted.is_active(), "TC04 đủ 2 lần thì xong")

	var area_step := CourseStep.new()
	var area := CourseTriggerArea.new()
	add_child(area)
	area_step.progress_sources = [area]
	area_step.progress_signal = &"player_entered"
	add_child(area_step)
	area.player_entered.emit()
	_check(area_step.is_active(), "TC05 nguồn có signal không tham số cũng cộng tiến độ")

	print("COURSE_STEP RESULT fails=%d" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		_fails += 1
