class_name TollService
extends NpcService
## Thu tiền qua cổng: hỏi giá kèm lựa chọn Trả / Thôi. Đủ tiền -> trừ tiền, bật cờ (lưu), mở lối.
## Thiếu tiền vẫn hỏi (người chơi biết giá), bấm Trả thì bị từ chối. Trả một lần là mở mãi.
## Giá / tiền / cờ là của từng cổng: nhiều cổng trong một map không đụng nhau.

## Đã trả xong (cổng / cầu khác có thể nối thêm vào đây)
signal paid

@export var data: TollData
# Dữ liệu tiền chứa prefab VFX nên chỉ giữ theo vòng đời dịch vụ.
@export var currency: CurrencyData = load("res://resources/player/currency/soul_jade.tres")
## 0 = miễn phí: nói chuyện là nhận thưởng (nếu có) và mở lối, không hỏi giá
@export var price: int = 50
## Cờ lưu "đã trả" của RIÊNG cổng này, ví dụ "zone_1_wind.tier_2.toll". Trống = không lưu (chỉ để thử)
@export var paid_flag: StringName
## Phần thưởng trao sau khi trả (trống = không thưởng). unlock_flag của nó nên trùng paid_flag:
## cờ bật là thưởng có hiệu lực, save cũ đã trả cũng tự nhận
@export var reward: RewardData
## Lời NPC nói khi trao thưởng, ngay sau lời cảm ơn và trước màn nhận thưởng
@export var reward_lines: Array[DialogueLine] = []

var _paid_this_session: bool = false


func _ready() -> void:
	if paid_flag.is_empty():
		push_warning("%s: TollService chưa có paid_flag, trả tiền xong sẽ không được lưu" % get_path())


func is_available() -> bool:
	return not is_paid()


func is_paid() -> bool:
	return _paid_this_session or (not paid_flag.is_empty() and GameState.has_flag(paid_flag))


func _on_open() -> void:
	var keeper := npc as Gatekeeper
	# Giá 0 = cho qua miễn phí: không hỏi Trả / Thôi (tránh lựa chọn "Trả 0"), vào thẳng phần nhận thưởng và mở lối
	if price > 0:
		var choice: int = await npc.ask(_format(data.question), PackedStringArray([_format(data.pay_option), _format(data.decline_option)]))
		if not is_active():
			return
		if choice == DialogueBox.RESULT_CANCELLED:
			finish(true)
			return
		if choice != 0:
			await _say(data.decline_lines)
			finish()
			return
	if not GameState.spend_currency(currency.id, maxi(price, 0)):
		if keeper:
			keeper.play_one_shot(data.refuse_animation)
		await _say(data.refuse_lines)
		finish()
		return
	_paid_this_session = true
	GameState.set_flag(paid_flag)
	paid.emit()
	if keeper:
		keeper.play_one_shot(data.accept_animation)
	if reward:
		await _grant_reward()
	else:
		await _say(data.thanks_lines, data.after_payment_story)
	if not is_active():
		return
	npc.close_dialogue()
	if keeper:
		await keeper.open_passage(true)
	finish()


## Cảm ơn + lời trao thưởng -> màn nhận thưởng -> chuyện kể sau khi trả (nếu có)
func _grant_reward() -> void:
	var lines: Array[DialogueLine] = []
	lines.append_array(data.thanks_lines)
	lines.append_array(reward_lines)
	await _say(lines)
	if not is_active():
		return
	npc.close_dialogue()
	var presenter := get_tree().get_first_node_in_group(RewardAcquireScreen.PRESENTER_GROUP) as RewardAcquireScreen
	if presenter:
		await presenter.present(reward)
	else:
		push_warning("%s: không tìm thấy RewardAcquireScreen, thưởng vẫn được nhận nhưng không hiện màn" % get_path())
	var no_lines: Array[DialogueLine] = []
	await _say(no_lines, data.after_payment_story)


func _say(lines: Array[DialogueLine], story: Dialogue = null) -> void:
	if not is_active():
		return
	var formatted: Array[DialogueLine] = []
	for line: DialogueLine in lines:
		if line == null:
			continue
		var copy := DialogueLine.new()
		copy.speaker = line.speaker
		copy.text = _format(line.text)
		formatted.append(copy)
	if story and not story.is_available(npc):
		story = null
	if story:
		formatted.append_array(story.lines)
	if formatted.is_empty():
		return
	var result: int = await npc.say(formatted)
	if is_active() and story and result == DialogueBox.RESULT_DONE:
		GameState.set_flag(story.flag_on_finish)


func _format(text: String) -> String:
	var name_text := tr(currency.display_name) if currency else ""
	var have := GameState.get_currency(currency.id) if currency else 0
	return tr(text).format({"price": price, "currency": name_text, "have": have})
