class_name GamepadGlyphs
extends RefCounted
## Đổi InputEvent tay cầm thành tên nút ngắn gọn theo họ tay cầm (Xbox / PlayStation / Nintendo).

enum Family {
	XBOX,
	PLAYSTATION,
	NINTENDO,
}

const XBOX_BUTTONS: Dictionary[int, String] = {
	JOY_BUTTON_A: "A",
	JOY_BUTTON_B: "B",
	JOY_BUTTON_X: "X",
	JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "View",
	JOY_BUTTON_GUIDE: "Guide",
	JOY_BUTTON_START: "Menu",
	JOY_BUTTON_LEFT_STICK: "L3",
	JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "LB",
	JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_DPAD_UP: "D-Up",
	JOY_BUTTON_DPAD_DOWN: "D-Down",
	JOY_BUTTON_DPAD_LEFT: "D-Left",
	JOY_BUTTON_DPAD_RIGHT: "D-Right",
}

const PS_BUTTONS: Dictionary[int, String] = {
	JOY_BUTTON_A: "✕",
	JOY_BUTTON_B: "○",
	JOY_BUTTON_X: "□",
	JOY_BUTTON_Y: "△",
	JOY_BUTTON_BACK: "Share",
	JOY_BUTTON_GUIDE: "PS",
	JOY_BUTTON_START: "Options",
	JOY_BUTTON_LEFT_STICK: "L3",
	JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "L1",
	JOY_BUTTON_RIGHT_SHOULDER: "R1",
	JOY_BUTTON_DPAD_UP: "D-Up",
	JOY_BUTTON_DPAD_DOWN: "D-Down",
	JOY_BUTTON_DPAD_LEFT: "D-Left",
	JOY_BUTTON_DPAD_RIGHT: "D-Right",
}

const NINTENDO_BUTTONS: Dictionary[int, String] = {
	JOY_BUTTON_A: "B",
	JOY_BUTTON_B: "A",
	JOY_BUTTON_X: "Y",
	JOY_BUTTON_Y: "X",
	JOY_BUTTON_BACK: "-",
	JOY_BUTTON_GUIDE: "Home",
	JOY_BUTTON_START: "+",
	JOY_BUTTON_LEFT_STICK: "L3",
	JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "L",
	JOY_BUTTON_RIGHT_SHOULDER: "R",
	JOY_BUTTON_DPAD_UP: "D-Up",
	JOY_BUTTON_DPAD_DOWN: "D-Down",
	JOY_BUTTON_DPAD_LEFT: "D-Left",
	JOY_BUTTON_DPAD_RIGHT: "D-Right",
}


## Nhận diện họ tay cầm từ chuỗi tên thiết bị của OS/SDL
static func detect_family(device_name: String) -> Family:
	var lower: String = device_name.to_lower()
	if lower.contains("playstation") or lower.contains("dualshock") or lower.contains("dualsense") \
			or lower.contains("ps4") or lower.contains("ps5") or lower.contains("sony"):
		return Family.PLAYSTATION
	if lower.contains("nintendo") or lower.contains("switch") or lower.contains("joy-con") \
			or lower.contains("pro controller"):
		return Family.NINTENDO
	return Family.XBOX


## Tên nút ngắn gọn để hiển thị trên HUD / Cài đặt / Hướng dẫn
static func describe(event: InputEvent, family: Family = Family.XBOX) -> String:
	var btn := event as InputEventJoypadButton
	if btn:
		var table: Dictionary[int, String] = XBOX_BUTTONS
		if family == Family.PLAYSTATION:
			table = PS_BUTTONS
		elif family == Family.NINTENDO:
			table = NINTENDO_BUTTONS
		return table.get(btn.button_index, "Pad %d" % btn.button_index)
	var motion := event as InputEventJoypadMotion
	if motion:
		match motion.axis:
			JOY_AXIS_TRIGGER_LEFT:
				if family == Family.PLAYSTATION:
					return "L2"
				if family == Family.NINTENDO:
					return "ZL"
				return "LT"
			JOY_AXIS_TRIGGER_RIGHT:
				if family == Family.PLAYSTATION:
					return "R2"
				if family == Family.NINTENDO:
					return "ZR"
				return "RT"
			JOY_AXIS_LEFT_X:
				return "LS →" if motion.axis_value >= 0.0 else "LS ←"
			JOY_AXIS_LEFT_Y:
				return "LS ↓" if motion.axis_value >= 0.0 else "LS ↑"
			JOY_AXIS_RIGHT_X:
				return "RS →" if motion.axis_value >= 0.0 else "RS ←"
			JOY_AXIS_RIGHT_Y:
				return "RS ↓" if motion.axis_value >= 0.0 else "RS ↑"
		return "Axis %d%s" % [motion.axis, "+" if motion.axis_value >= 0.0 else "-"]
	return "?"
