class_name PyralonPhaseThreeRig
extends RefCounted
## Dựng và bake toàn bộ animation Phase 3 trên skeleton 159 xương gốc của Pyralon:
## - Dáng đứng thẳng tự nhiên (P3_StandUp, P3_IdleUpright): vai hạ ôm khít giáp, tay & ngón tay cong thả lỏng tự nhiên
## - Bay vỗ cánh từ từ chậm rãi lên không trung (P3_SlowAscend): dáng lơ lửng uyển chuyển có độ cong cơ thể tự nhiên
## - Gồng tụ lực 2 tay chữ X trước ngực + co 2 đầu gối sát bụng (P3_SuperSaiyanCoil)
## - Bung cực mạnh 2 tay 2 chân kiểu Super Saiyan + giữ rung lơ lửng (P3_SuperSaiyanBurst, P3_BurstHold) với cánh nghiêng về sau không xuyên tay
## - Bản ghép thống nhất dùng chung cho cả biến hình & chiêu desperate (P3_FullSuperSaiyan)
## - Vỗ cánh hạ người từ từ xuống đất -> khuỵu 1 gối kiểu 3 kiến Royal Guard (P3_DescendKneel)

const STAND_UP := &"pyralon/P3_StandUp"
const IDLE_UPRIGHT := &"pyralon/P3_IdleUpright"
const SLOW_ASCEND := &"pyralon/P3_SlowAscend"
const COIL_X := &"pyralon/P3_SuperSaiyanCoil"
const BURST_SPREAD := &"pyralon/P3_SuperSaiyanBurst"
const BURST_HOLD := &"pyralon/P3_BurstHold"
const FULL_SUPER_SAIYAN := &"pyralon/P3_FullSuperSaiyan"
const DESCEND_KNEEL := &"pyralon/P3_DescendKneel"
const GROUND_KNEEL := &"pyralon/P3_GroundKneel"
const SWOOP_TILT := &"pyralon/P3_SwoopTilt"
const DASH_WINDUP := &"pyralon/P3_DashWindup"
const DASH_GLIDE := &"pyralon/P3_DashGlide"

const HOVER_HEIGHT: float = 2.65
const STAND_UP_LEN: float = 0.90
const SLOW_ASCEND_LEN: float = 3.20
const COIL_X_LEN: float = 1.75
const BURST_SPREAD_LEN: float = 1.15
const BURST_HOLD_LEN: float = 1.20
const FULL_SUPER_SAIYAN_LEN: float = 6.20
const DESCEND_KNEEL_LEN: float = 4.30
const GROUND_KNEEL_LEN: float = 0.65
const SWOOP_TILT_LEN: float = 0.70
const DASH_WINDUP_LEN: float = 0.60
const DASH_GLIDE_LEN: float = 0.50

var _rig: PyralonRig
var _skeleton: Skeleton3D
var _rest: Array[Transform3D] = []
var _idle: Array[Transform3D] = []

var _root: int
var _pelvis: int
var _spine_p1: int
var _spine_p2: int
var _spine_p3: int
var _chest_ik: int
var _chest: int
var _neck1: int
var _neck2: int
var _head_ik: int
var _head: int
var _jaw: int
var _sh_l: int
var _ua_l: int
var _el_l: int
var _fa_l: int
var _ha_l: int
var _sh_r: int
var _ua_r: int
var _el_r: int
var _fa_r: int
var _ha_r: int
var _mt_l: int
var _mk_l: int
var _ml_l: int
var _mf_l: int
var _tb_l: int
var _t1_l: int
var _mt_r: int
var _mk_r: int
var _ml_r: int
var _mf_r: int
var _tb_r: int
var _t1_r: int
# Phân cấp 3 đốt ngón tay (1 = khớp gốc, 2 = khớp giữa, 3 = đầu móng) + ngón cái để cong vào lòng bàn tay tự nhiên!
var _f1_l: PackedInt32Array = PackedInt32Array()
var _f2_l: PackedInt32Array = PackedInt32Array()
var _f3_l: PackedInt32Array = PackedInt32Array()
var _th_l: PackedInt32Array = PackedInt32Array()
var _f1_r: PackedInt32Array = PackedInt32Array()
var _f2_r: PackedInt32Array = PackedInt32Array()
var _f3_r: PackedInt32Array = PackedInt32Array()
var _th_r: PackedInt32Array = PackedInt32Array()


func build_into(rig: PyralonRig, skeleton: Skeleton3D, library: AnimationLibrary, idle: Array[Transform3D]) -> void:
	_rig = rig
	_skeleton = skeleton
	_idle = idle
	_cache_bones()
	_rest = _build_rest_poses()

	var upright := _upright_pose(0.0)
	var hover_top := _slow_ascend_pose(upright, 1.0)
	var coil_end := _coil_x_pose(hover_top, 1.0)
	var burst_end := _burst_spread_pose(coil_end, hover_top, 1.0)

	library.add_animation(&"P3_StandUp", _rig._bake(STAND_UP_LEN, func(t: float) -> Array[Transform3D]:
		return _stand_up_pose(upright, t)))

	var idle_up := _rig._bake(2.20, func(t: float) -> Array[Transform3D]:
		return _upright_pose(sin(TAU * t)))
	idle_up.loop_mode = Animation.LOOP_LINEAR
	library.add_animation(&"P3_IdleUpright", idle_up)

	library.add_animation(&"P3_SlowAscend", _rig._bake(SLOW_ASCEND_LEN, func(t: float) -> Array[Transform3D]:
		return _slow_ascend_pose(upright, t), 45.0))

	library.add_animation(&"P3_SuperSaiyanCoil", _rig._bake(COIL_X_LEN, func(t: float) -> Array[Transform3D]:
		return _coil_x_pose(hover_top, t), 45.0))

	library.add_animation(&"P3_SuperSaiyanBurst", _rig._bake(BURST_SPREAD_LEN, func(t: float) -> Array[Transform3D]:
		return _burst_spread_pose(coil_end, hover_top, t), 60.0))

	var burst_loop := _rig._bake(BURST_HOLD_LEN, func(t: float) -> Array[Transform3D]:
		return _burst_hold_pose(burst_end, t), 45.0)
	burst_loop.loop_mode = Animation.LOOP_LINEAR
	library.add_animation(&"P3_BurstHold", burst_loop)

	library.add_animation(&"P3_FullSuperSaiyan", _rig._bake(FULL_SUPER_SAIYAN_LEN, func(t: float) -> Array[Transform3D]:
		return _full_super_saiyan_pose(upright, hover_top, coil_end, burst_end, t), 45.0))

	library.add_animation(&"P3_DescendKneel", _rig._bake(DESCEND_KNEEL_LEN, func(t: float) -> Array[Transform3D]:
		return _descend_kneel_pose(upright, t), 45.0))

	library.add_animation(&"P3_GroundKneel", _rig._bake(GROUND_KNEEL_LEN, func(t: float) -> Array[Transform3D]:
		return _ground_kneel_pose(upright, t), 45.0))

	var swoop_tilt := _rig._bake(SWOOP_TILT_LEN, func(t: float) -> Array[Transform3D]:
		return _swoop_tilt_pose(t), 45.0)
	swoop_tilt.loop_mode = Animation.LOOP_LINEAR
	library.add_animation(&"P3_SwoopTilt", swoop_tilt)

	library.add_animation(&"P3_DashWindup", _rig._bake(DASH_WINDUP_LEN, func(t: float) -> Array[Transform3D]:
		return _dash_windup_pose(t), 45.0))

	var dash_glide := _rig._bake(DASH_GLIDE_LEN, func(t: float) -> Array[Transform3D]:
		return _dash_glide_pose(t), 45.0)
	dash_glide.loop_mode = Animation.LOOP_LINEAR
	library.add_animation(&"P3_DashGlide", dash_glide)


func _cache_bones() -> void:
	_root = _skeleton.find_bone(&"Root Bone")
	_pelvis = _skeleton.find_bone(&"Pelvis")
	_spine_p1 = _skeleton.find_bone(&"SpineParent1")
	_spine_p2 = _skeleton.find_bone(&"SpineParent2")
	_spine_p3 = _skeleton.find_bone(&"SpineParent3")
	_chest_ik = _skeleton.find_bone(&"Chest IK")
	_chest = _skeleton.find_bone(&"Chest")
	_neck1 = _skeleton.find_bone(&"Neck1")
	_neck2 = _skeleton.find_bone(&"Neck2")
	_head_ik = _skeleton.find_bone(&"Head IK")
	_head = _skeleton.find_bone(&"Head")
	_jaw = _skeleton.find_bone(&"Jaw")
	_sh_l = _skeleton.find_bone(&"Shoulder.L")
	_ua_l = _skeleton.find_bone(&"UpperArm.L")
	_el_l = _skeleton.find_bone(&"Elbow.L")
	_fa_l = _skeleton.find_bone(&"Forearm.L")
	_ha_l = _skeleton.find_bone(&"Hand.L")
	_sh_r = _skeleton.find_bone(&"Shoulder.R")
	_ua_r = _skeleton.find_bone(&"UpperArm.R")
	_el_r = _skeleton.find_bone(&"Elbow.R")
	_fa_r = _skeleton.find_bone(&"Forearm.R")
	_ha_r = _skeleton.find_bone(&"Hand.R")
	_mt_l = _skeleton.find_bone(&"Main Thigh.L")
	_mk_l = _skeleton.find_bone(&"Main Knee.L")
	_ml_l = _skeleton.find_bone(&"Main Lower Leg.L")
	_mf_l = _skeleton.find_bone(&"Main Foot.L")
	_tb_l = _skeleton.find_bone(&"Toe Base.L")
	_t1_l = _skeleton.find_bone(&"Toe1.L")
	_mt_r = _skeleton.find_bone(&"Main Thigh.R")
	_mk_r = _skeleton.find_bone(&"Main Knee.R")
	_ml_r = _skeleton.find_bone(&"Main Lower Leg.R")
	_mf_r = _skeleton.find_bone(&"Main Foot.R")
	_tb_r = _skeleton.find_bone(&"Toe Base.R")
	_t1_r = _skeleton.find_bone(&"Toe1.R")

	for arr: PackedInt32Array in [_f1_l, _f2_l, _f3_l, _th_l, _f1_r, _f2_r, _f3_r, _th_r]:
		arr.clear()
	for i: int in _skeleton.get_bone_count():
		var bname := _skeleton.get_bone_name(i)
		if "Base" in bname:
			continue
		var is_l := bname.ends_with(".L")
		var is_r := bname.ends_with(".R")
		if not is_l and not is_r:
			continue
		if "Thumb" in bname:
			if is_l: _th_l.append(i)
			else: _th_r.append(i)
		elif "Finger" in bname or "Pinky" in bname:
			if "1." in bname:
				if is_l: _f1_l.append(i)
				else: _f1_r.append(i)
			elif "2." in bname:
				if is_l: _f2_l.append(i)
				else: _f2_r.append(i)
			elif "3." in bname:
				if is_l: _f3_l.append(i)
				else: _f3_r.append(i)


func _build_rest_poses() -> Array[Transform3D]:
	var poses: Array[Transform3D] = []
	for bone: int in _skeleton.get_bone_count():
		poses.append(_skeleton.get_bone_global_rest(bone))
	return poses


func _upright_pose(breath: float) -> Array[Transform3D]:
	# Dáng đứng thẳng tự nhiên uy nghi (xây sạch từ _rest, tuyệt đối không cộng dồn xoay):
	# - Cột sống ưỡn ngực nhẹ tự nhiên, đầu nhìn thẳng hơi chúc nhẹ đầy khí thế
	# - Xương vai (Shoulder.L/R) hạ đồng bộ theo tay để giáp vai ôm khít cơ thể (không hở!)
	# - Khuỷu tay cong mềm tự nhiên, lòng bàn tay hướng vào đùi, ngón cái khép gọn & ngón tay cong thả lỏng tự nhiên
	# - Hai cánh nghiêng lùi sâu về phía sau lưng để không che tay!
	var pose: Array[Transform3D] = _rest.duplicate()
	_pitch_upper_body(pose, -0.07 + breath * 0.025, 0.12 - breath * 0.02)

	# Hạ vai đồng bộ một lần duy nhất từ rest pose để giáp vai ôm khít deltoid từ cả góc thẳng lẫn góc nghiêng!
	_set_shoulders(pose, 0.38, -0.04)

	# Tay buông thoải mái hơi mở tự nhiên (giảm góc kẹp vai-tay -> giáp vai không tách!), khuỷu cong mềm ~24° về trước.
	_rig._aim_segment(pose, _ua_l, _el_l, Vector3(0.35, -0.92, -0.16), 1.0)
	_rig._aim_segment(pose, _fa_l, _ha_l, Vector3(0.18, -0.90, 0.39), 1.0)
	_align_hand(pose, _ha_l, Vector3(0.12, -0.93, 0.34), Vector3(0.92, 0.14, -0.36))

	_rig._aim_segment(pose, _ua_r, _el_r, Vector3(-0.35, -0.92, -0.16), 1.0)
	_rig._aim_segment(pose, _fa_r, _ha_r, Vector3(-0.18, -0.90, 0.39), 1.0)
	_align_hand(pose, _ha_r, Vector3(-0.12, -0.93, 0.34), Vector3(-0.92, 0.14, -0.36))

	# Ngón tay dài có móng vuốt cong thả lỏng mềm mại (nhỏ dần từ ngón trỏ -> út) + ngón cái khép gọn tự nhiên!
	_curl_fingers_natural(pose, 0.22, 0.22)

	# Hai cánh nghiêng lùi sâu về phía sau lưng (z = -0.76..-0.83), tạo khung nền uy nghi phía sau tay.
	_rig._aim_wings(pose, Vector3(0.60, 0.22 + breath * 0.04, -0.76), Vector3(0.54, 0.14 + breath * 0.05, -0.83), 1.0)
	_clamp_floor(pose, 0.05)
	return pose


func _stand_up_pose(upright: Array[Transform3D], t: float) -> Array[Transform3D]:
	var u := smoothstep(0.0, 1.0, t)
	var pose := _rig._blend(_idle, upright, u)
	# Mở cánh hướng lùi về sau theo đà đứng thẳng lên (không vung cánh ra trước che tay!).
	var flare := sin(u * PI) * 0.24
	if flare > 0.001:
		_rig._aim_wings(pose, Vector3(0.64, 0.30, -0.72), Vector3(0.58, 0.24, -0.78), flare)
	_clamp_floor(pose, 0.05)
	return pose


func _slow_ascend_pose(upright: Array[Transform3D], t: float) -> Array[Transform3D]:
	# Vỗ cánh TỪ TỪ, chậm rãi, không vội (3 nhịp vỗ đều êm ái) với dáng bay lơ lửng tự nhiên giàu sức sống:
	# - Xây đích bay sạch từ _rest rồi blend mượt từ upright (t=0 khớp 100% với StandUp, không cộng dồn xoay!).
	# - Khung chậu ngả nhẹ + cột sống uốn S-curve uyển chuyển theo nhịp vỗ cánh, đầu hơi cúi nhìn xuống đầy khí thế!
	# - Chân trái co gối nâng rõ nét kiểu bay lơ lửng anime, chân phải duỗi mềm trôi sau, 2 bàn chân chúc mũi không trọng lực!
	# - Hai cánh vỗ chậm rãi luôn nghiêng lùi phía sau lưng, không bao giờ quét ra trước che tay!
	var climb_u := smoothstep(0.06, 0.96, t)
	var air_w := smoothstep(0.05, 0.42, t)
	var flap_phase := t * 3.0 * TAU
	var flap_sin := sin(flap_phase - PI * 0.35)
	var flap_lag := sin(flap_phase - PI * 0.55)
	var bob := -cos(flap_phase - PI * 0.35) * 0.09 * sin(clampf(t, 0.0, 1.0) * PI)

	var air_pose: Array[Transform3D] = _rest.duplicate()
	if _pelvis >= 0:
		var pv := air_pose[_pelvis]
		pv.basis = Basis(Vector3.RIGHT, -0.14 - flap_sin * 0.03) * pv.basis
		_rig._repose_branch(air_pose, _pelvis, pv)
	_pitch_upper_body(air_pose, 0.06 - flap_sin * 0.04, 0.26 + flap_sin * 0.03)

	# Vai hạ vừa phải ôm sát thân; 2 tay thả lỏng mở mềm hơi bất đối xứng tự nhiên!
	_set_shoulders(air_pose, 0.32, -0.04)
	_rig._aim_segment(air_pose, _ua_l, _el_l, Vector3(0.44, -0.87, -0.22), 1.0)
	_rig._aim_segment(air_pose, _fa_l, _ha_l, Vector3(0.24, -0.84, 0.48), 1.0)
	_align_hand(air_pose, _ha_l, Vector3(0.18, -0.88, 0.44), Vector3(0.90, 0.16, -0.40))

	_rig._aim_segment(air_pose, _ua_r, _el_r, Vector3(-0.38, -0.90, -0.20), 1.0)
	_rig._aim_segment(air_pose, _fa_r, _ha_r, Vector3(-0.22, -0.88, 0.42), 1.0)
	_align_hand(air_pose, _ha_r, Vector3(-0.16, -0.91, 0.38), Vector3(-0.90, 0.16, -0.40))
	_curl_fingers_natural(air_pose, 0.24, 0.24)

	# Hai chân lơ lửng không trọng lực: chân trái nâng gối cong tự nhiên (~48°), chân phải duỗi mềm trôi sau + 2 mũi chân chúc xuống!
	_rig._aim_segment(air_pose, _mt_l, _mk_l, Vector3(0.18, -0.58, 0.79), 1.0)
	_rig._aim_segment(air_pose, _mk_l, _ml_l, Vector3(0.10, -0.78, -0.62), 1.0)
	_rig._aim_segment(air_pose, _ml_l, _mf_l, Vector3(0.08, -0.86, -0.50), 1.0)
	_rig._aim_segment(air_pose, _mf_l, _tb_l, Vector3(0.06, -0.92, -0.38), 1.0)
	_rig._aim_segment(air_pose, _tb_l, _t1_l, Vector3(0.05, -0.92, -0.38), 1.0)

	_rig._aim_segment(air_pose, _mt_r, _mk_r, Vector3(-0.12, -0.90, -0.42), 1.0)
	_rig._aim_segment(air_pose, _mk_r, _ml_r, Vector3(-0.08, -0.88, -0.46), 1.0)
	_rig._aim_segment(air_pose, _ml_r, _mf_r, Vector3(-0.06, -0.90, -0.43), 1.0)
	_rig._aim_segment(air_pose, _mf_r, _tb_r, Vector3(-0.05, -0.94, -0.34), 1.0)
	_rig._aim_segment(air_pose, _tb_r, _t1_r, Vector3(-0.04, -0.94, -0.34), 1.0)

	var pose := _rig._blend(upright, air_pose, air_w)
	_shift_all(pose, Vector3(0.0, climb_u * HOVER_HEIGHT + bob, 0.0))

	# Đôi cánh vỗ chậm rãi luôn nghiêng lùi về sau lưng (z <= -0.66), không bao giờ che tay!
	var w1_y := lerpf(0.22, 0.16, climb_u) + flap_sin * 0.42
	var w1_z := -0.72 - maxf(0.0, flap_sin) * 0.09 + maxf(0.0, -flap_sin) * 0.06
	var w2_y := lerpf(0.16, 0.10, climb_u) + flap_lag * 0.52
	var w2_z := -0.78 - maxf(0.0, flap_lag) * 0.08 + maxf(0.0, -flap_lag) * 0.08
	_rig._aim_wings(pose, Vector3(0.62, w1_y, w1_z), Vector3(0.56, w2_y, w2_z), 1.0)
	return pose


func _coil_x_pose(hover_top: Array[Transform3D], t: float) -> Array[Transform3D]:
	# Gồng tụ lực giữa không trung (xây đích sạch từ _rest rồi blend mượt từ hover_top, không cộng dồn xoay!):
	# - Đưa 2 tay bắt chéo thành hình chữ X chặt trước ngực (nắm chặt bàn tay tự nhiên)
	# - Đồng thời cong 2 đầu gối chân đưa lên cao sát về gần bụng
	# - Hai cánh thu gọn phía sau-hai bên không che khuất chữ X ở mặt trước!
	var w := smoothstep(0.0, 0.78, t)
	var tight := smoothstep(0.55, 1.0, t)
	var tremor := sin(t * 74.0) * 0.014 * tight

	var target: Array[Transform3D] = _rest.duplicate()
	_shift_all(target, Vector3(tremor, HOVER_HEIGHT + 0.12 + cos(t * 62.0) * 0.012 * tight, 0.0))
	_pitch_upper_body(target, 0.24 + 0.06 * tight, 0.26 + 0.06 * tight)

	# Hai tay bắt chéo chữ X sắc nét ngay trước ngực dưới mỏ (khuỷu mở trước ngực, nắm chặt 2 tay!).
	_set_shoulders(target, 0.24, 0.22)
	_rig._aim_segment(target, _ua_l, _el_l, Vector3(0.20, -0.64, 0.74), 1.0)
	_rig._aim_segment(target, _fa_l, _ha_l, Vector3(-0.84, 0.42, 0.16), 1.0)
	_align_hand(target, _ha_l, Vector3(-0.84, 0.42, 0.16), Vector3(0.12, 0.18, 0.98))

	_rig._aim_segment(target, _ua_r, _el_r, Vector3(-0.20, -0.64, 0.74), 1.0)
	_rig._aim_segment(target, _fa_r, _ha_r, Vector3(0.84, 0.42, 0.28), 1.0)
	_align_hand(target, _ha_r, Vector3(0.84, 0.42, 0.28), Vector3(-0.12, 0.18, 0.98))
	_curl_fingers_natural(target, 0.92, 0.92)

	# Co cong 2 đầu gối chân đưa lên cao sát về gần bụng!
	_rig._aim_segment(target, _mt_l, _mk_l, Vector3(0.22, 0.56, 0.80), 1.0)
	_rig._aim_segment(target, _mk_l, _ml_l, Vector3(0.12, -0.78, -0.61), 1.0)
	_rig._aim_segment(target, _ml_l, _mf_l, Vector3(0.08, -0.74, -0.67), 1.0)
	_rig._aim_segment(target, _mf_l, _tb_l, Vector3(0.04, -0.82, 0.57), 1.0)

	_rig._aim_segment(target, _mt_r, _mk_r, Vector3(-0.22, 0.56, 0.80), 1.0)
	_rig._aim_segment(target, _mk_r, _ml_r, Vector3(-0.12, -0.78, -0.61), 1.0)
	_rig._aim_segment(target, _ml_r, _mf_r, Vector3(-0.08, -0.74, -0.67), 1.0)
	_rig._aim_segment(target, _mf_r, _tb_r, Vector3(-0.04, -0.82, 0.57), 1.0)

	# Đôi cánh khép gọn phía sau-bên (z âm) ôm năng lượng nhưng KHÔNG vươn ra trước che tay!
	_rig._aim_wings(target, Vector3(0.58, 0.24, -0.60), Vector3(0.50, 0.06, -0.64), 1.0)
	return _rig._blend(hover_top, target, w)


func _burst_spread_pose(coil_end: Array[Transform3D], _hover_top: Array[Transform3D], t: float) -> Array[Transform3D]:
	var snap := 1.0 - pow(1.0 - clampf(t / 0.24, 0.0, 1.0), 3.2)
	var overshoot := sin(clampf((t - 0.16) / 0.24, 0.0, 1.0) * PI) * 0.12 if t >= 0.16 and t <= 0.40 else 0.0
	var target := _super_saiyan_spread_target(overshoot, t)
	return _rig._blend(coil_end, target, snap)


func _burst_hold_pose(burst_end: Array[Transform3D], t: float) -> Array[Transform3D]:
	var pose: Array[Transform3D] = burst_end.duplicate()
	var pulse := sin(TAU * t)
	var tremor := sin(TAU * t * 6.0) * 0.012
	_shift_all(pose, Vector3(tremor, pulse * 0.06, 0.0))
	# Giữ cánh nghiêng lùi sâu về sau lưng trong suốt trạng thái hover Phase 3 (0% chạm hay che 2 tay dang rộng!).
	_rig._aim_wings(pose, Vector3(0.68, 0.34 + pulse * 0.07, -0.66), Vector3(0.62, 0.28 + pulse * 0.09, -0.72), 0.25)
	return pose


func _super_saiyan_spread_target(overshoot: float, t: float) -> Array[Transform3D]:
	# Xây sạch hoàn toàn từ _rest -> ngón tay nắm đấm uy lực, vai chuẩn, không cộng dồn xoay!
	var pose: Array[Transform3D] = _rest.duplicate()
	var tremor := sin(t * 68.0) * 0.015
	_shift_all(pose, Vector3(tremor, HOVER_HEIGHT + 0.18 + overshoot * 0.35, 0.0))

	# Ưỡn ngực mạnh, ngửa đầu gầm trời, há mỏ uy lực!
	_pitch_upper_body(pose, -0.20 - overshoot * 0.10, -0.40 - overshoot * 0.12)
	if _jaw >= 0:
		var jp := pose[_jaw]
		jp.basis = Basis(Vector3.RIGHT, 0.56) * jp.basis
		_rig._repose_branch(pose, _jaw, jp)

	# Hai tay bung mạnh dang rộng ở PHÍA TRƯỚC mặt phẳng cánh (z dương!) để tuyệt đối không đâm xuyên qua cánh!
	_set_shoulders(pose, 0.12, -0.04)
	_rig._aim_segment(pose, _ua_l, _el_l, Vector3(0.84, -0.44, 0.18), 1.0)
	_rig._aim_segment(pose, _fa_l, _ha_l, Vector3(0.72, -0.46, 0.52), 1.0)
	_align_hand(pose, _ha_l, Vector3(0.72, -0.46, 0.52), Vector3(0.42, 0.80, -0.42))

	_rig._aim_segment(pose, _ua_r, _el_r, Vector3(-0.84, -0.44, 0.18), 1.0)
	_rig._aim_segment(pose, _fa_r, _ha_r, Vector3(-0.72, -0.46, 0.52), 1.0)
	_align_hand(pose, _ha_r, Vector3(-0.72, -0.46, 0.52), Vector3(-0.42, 0.80, -0.42))
	# Bàn tay nắm hơi hờ tự nhiên khi lơ lửng bung năng lượng (không nắm cục, ngón cái áp gọn bên hông ngón trỏ).
	_curl_fingers_natural(pose, 0.52, 0.52)

	# Hai chân duỗi mạnh thẳng tắp và tách rộng chữ V trên không!
	_rig._aim_segment(pose, _mt_l, _mk_l, Vector3(0.42, -0.90, -0.06), 1.0)
	_rig._aim_segment(pose, _mk_l, _ml_l, Vector3(0.38, -0.92, -0.04), 1.0)
	_rig._aim_segment(pose, _ml_l, _mf_l, Vector3(0.36, -0.93, -0.02), 1.0)
	_rig._aim_segment(pose, _mf_l, _tb_l, Vector3(0.32, -0.94, 0.12), 1.0)

	_rig._aim_segment(pose, _mt_r, _mk_r, Vector3(-0.42, -0.90, -0.06), 1.0)
	_rig._aim_segment(pose, _mk_r, _ml_r, Vector3(-0.38, -0.92, -0.04), 1.0)
	_rig._aim_segment(pose, _ml_r, _mf_r, Vector3(-0.36, -0.93, -0.02), 1.0)
	_rig._aim_segment(pose, _mf_r, _tb_r, Vector3(-0.32, -0.94, 0.12), 1.0)

	# Đôi cánh bung nổ mạnh nhưng NGHIÊNG LÙI VỀ SAU LƯNG (z = -0.66..-0.72) cách 2 tay hơn 1m -> 0% đâm xuyên!
	_rig._aim_wings(pose, Vector3(0.68, 0.36, -0.66), Vector3(0.64, 0.30, -0.72), 1.0)
	return pose


func _full_super_saiyan_pose(upright: Array[Transform3D], hover_top: Array[Transform3D],
		coil_end: Array[Transform3D], burst_end: Array[Transform3D], t: float) -> Array[Transform3D]:
	if t < 0.44:
		return _slow_ascend_pose(upright, t / 0.44)
	elif t < 0.70:
		return _coil_x_pose(hover_top, (t - 0.44) / 0.26)
	elif t < 0.86:
		return _burst_spread_pose(coil_end, hover_top, (t - 0.70) / 0.16)
	return _burst_hold_pose(burst_end, (t - 0.86) / 0.14)


func _descend_kneel_pose(upright: Array[Transform3D], t: float) -> Array[Transform3D]:
	if t < 0.54:
		var u := t / 0.54
		var pose: Array[Transform3D] = upright.duplicate()
		var height_u := 1.0 - smoothstep(0.0, 1.0, u)
		var flap_phase := u * 2.8 * TAU
		var flap_sin := sin(flap_phase)
		var flap_lag := sin(flap_phase - 0.45)
		var bob := -cos(flap_phase) * 0.06 * sin(u * PI)
		_shift_all(pose, Vector3(0.0, height_u * HOVER_HEIGHT + bob, 0.0))

		# Cánh vỗ hãm đà chậm rãi nghiêng lùi về sau lưng (z <= -0.66) để lộ rõ toàn bộ thân và tay!
		var w1_y := lerpf(0.22, 0.14, u) + flap_sin * 0.40
		var w2_y := lerpf(0.16, 0.08, u) + flap_lag * 0.50
		_rig._aim_wings(pose, Vector3(0.62, w1_y, -0.70), Vector3(0.56, w2_y, -0.76), 1.0)

		var prep := smoothstep(0.65, 1.0, u)
		if prep > 0.001:
			var knelt_start := _royal_guard_kneel_target(0.0)
			pose = _rig._blend(pose, knelt_start, prep * 0.22)
		return pose

	var kneel_u := smoothstep(0.54, 0.86, t)
	var breath := sin(clampf((t - 0.86) / 0.14, 0.0, 1.0) * PI) * 0.015 if t >= 0.86 else 0.0
	var touch_pose := _descend_touchdown_pose(upright)
	var kneel_pose := _royal_guard_kneel_target(breath)
	var blended := _rig._blend(touch_pose, kneel_pose, kneel_u)
	_clamp_floor(blended, 0.05)
	return blended


func _ground_kneel_pose(upright: Array[Transform3D], t: float) -> Array[Transform3D]:
	var u := smoothstep(0.0, 0.82, t)
	var breath := sin(clampf((t - 0.82) / 0.18, 0.0, 1.0) * PI) * 0.015 if t >= 0.82 else 0.0
	var kneel_pose := _royal_guard_kneel_target(breath)
	var blended := _rig._blend(upright, kneel_pose, u)
	_clamp_floor(blended, 0.05)
	return blended


func _swoop_tilt_pose(t: float) -> Array[Transform3D]:
	# Tư thế nghiêng người khóa mục tiêu trên cao chuẩn bị lao chéo xuống:
	# thân ngả trước ~30°, 2 tay ép gọn dọc sườn, 2 chân duỗi xuôi về sau, cánh xòe rộng lùi sau rung gió.
	var wave := sin(TAU * t)
	var pose: Array[Transform3D] = _rest.duplicate()
	_shift_all(pose, Vector3(0.0, HOVER_HEIGHT * 0.72 + wave * 0.06, 0.0))
	if _pelvis >= 0:
		var pv := pose[_pelvis]
		pv.basis = Basis(Vector3.RIGHT, 0.44 + wave * 0.03) * pv.basis
		_rig._repose_branch(pose, _pelvis, pv)
	_pitch_upper_body(pose, 0.14, -0.42)
	_set_shoulders(pose, 0.28, -0.14)

	_rig._aim_segment(pose, _ua_l, _el_l, Vector3(0.32, -0.68, -0.66), 1.0)
	_rig._aim_segment(pose, _fa_l, _ha_l, Vector3(0.22, -0.48, -0.85), 1.0)
	_align_hand(pose, _ha_l, Vector3(0.22, -0.48, -0.85), Vector3(0.92, 0.16, 0.35))

	_rig._aim_segment(pose, _ua_r, _el_r, Vector3(-0.32, -0.68, -0.66), 1.0)
	_rig._aim_segment(pose, _fa_r, _ha_r, Vector3(-0.22, -0.48, -0.85), 1.0)
	_align_hand(pose, _ha_r, Vector3(-0.22, -0.48, -0.85), Vector3(-0.92, 0.16, 0.35))
	_curl_fingers_natural(pose, 0.36, 0.36)

	_rig._aim_segment(pose, _mt_l, _mk_l, Vector3(0.20, -0.58, -0.79), 1.0)
	_rig._aim_segment(pose, _mk_l, _ml_l, Vector3(0.14, -0.48, -0.86), 1.0)
	_rig._aim_segment(pose, _ml_l, _mf_l, Vector3(0.12, -0.42, -0.90), 1.0)
	_rig._aim_segment(pose, _mf_l, _tb_l, Vector3(0.10, -0.32, -0.94), 1.0)

	_rig._aim_segment(pose, _mt_r, _mk_r, Vector3(-0.20, -0.58, -0.79), 1.0)
	_rig._aim_segment(pose, _mk_r, _ml_r, Vector3(-0.14, -0.48, -0.86), 1.0)
	_rig._aim_segment(pose, _ml_r, _mf_r, Vector3(-0.12, -0.42, -0.90), 1.0)
	_rig._aim_segment(pose, _mf_r, _tb_r, Vector3(-0.10, -0.32, -0.94), 1.0)

	_rig._aim_wings(pose, Vector3(0.76, 0.44 + wave * 0.06, -0.48), Vector3(0.70, 0.38 + wave * 0.08, -0.60), 1.0)
	return pose


func _dash_windup_pose(t: float) -> Array[Transform3D]:
	# Tư thế lấy đà lướt ngang sát sàn kiểu đấu sĩ: khuỵu thấp trọng tâm, thân rạp trước, cánh kéo căng về sau.
	var ease_t := smoothstep(0.0, 1.0, t)
	var pose: Array[Transform3D] = _rest.duplicate()
	_shift_all(pose, Vector3(0.0, lerpf(-0.28, -0.54, ease_t), 0.0))
	_pitch_upper_body(pose, lerpf(0.24, 0.48, ease_t), lerpf(-0.10, -0.36, ease_t))

	_rig._aim_segment(pose, _mt_l, _mk_l, Vector3(0.26, 0.14, 0.95), 1.0)
	_rig._aim_segment(pose, _mk_l, _ml_l, Vector3(0.08, -0.98, 0.18), 1.0)
	_rig._aim_segment(pose, _ml_l, _mf_l, Vector3(0.06, -0.99, 0.10), 1.0)
	_rig._aim_segment(pose, _mf_l, _tb_l, Vector3(0.08, -0.42, 0.90), 1.0)

	_rig._aim_segment(pose, _mt_r, _mk_r, Vector3(-0.22, -0.64, -0.73), 1.0)
	_rig._aim_segment(pose, _mk_r, _ml_r, Vector3(-0.10, -0.92, -0.38), 1.0)
	_rig._aim_segment(pose, _ml_r, _mf_r, Vector3(-0.08, -0.90, -0.42), 1.0)
	_rig._aim_segment(pose, _mf_r, _tb_r, Vector3(-0.06, -0.38, 0.92), 1.0)

	_set_shoulders(pose, 0.24, -0.06)
	# Tay trái thủ phía trước, tay phải kéo lùi tụ lực.
	_rig._aim_segment(pose, _ua_l, _el_l, Vector3(0.46, -0.42, 0.78), 1.0)
	_rig._aim_segment(pose, _fa_l, _ha_l, Vector3(-0.18, 0.34, 0.92), 1.0)
	_align_hand(pose, _ha_l, Vector3(-0.18, 0.34, 0.92), Vector3(0.86, 0.38, 0.34))

	_rig._aim_segment(pose, _ua_r, _el_r, Vector3(-0.38, -0.52, -0.76), 1.0)
	_rig._aim_segment(pose, _fa_r, _ha_r, Vector3(-0.26, -0.22, -0.94), 1.0)
	_align_hand(pose, _ha_r, Vector3(-0.26, -0.22, -0.94), Vector3(-0.92, 0.24, 0.30))
	_curl_fingers_natural(pose, 0.85, 0.90)

	_rig._aim_wings(pose, Vector3(0.62, 0.22, -0.75), Vector3(0.56, 0.14, -0.82), 1.0)
	_clamp_floor(pose, 0.05)
	return pose


func _dash_glide_pose(t: float) -> Array[Transform3D]:
	# Tư thế lao xé gió cực nhanh sát sàn / lao chéo xuống:
	# thân chúi mạnh về trước, 2 tay ép xuôi, chân duỗi xuôi về sau, cánh xòe ngang quét lửa phía sau.
	var flutter := sin(TAU * t * 2.0) * 0.04
	var pose: Array[Transform3D] = _rest.duplicate()
	_shift_all(pose, Vector3(0.0, 0.42 + flutter * 0.5, 0.0))
	if _pelvis >= 0:
		var pv := pose[_pelvis]
		pv.basis = Basis(Vector3.RIGHT, 0.68) * pv.basis
		_rig._repose_branch(pose, _pelvis, pv)
	_pitch_upper_body(pose, 0.16, -0.64)
	_set_shoulders(pose, 0.22, -0.18)

	_rig._aim_segment(pose, _ua_l, _el_l, Vector3(0.28, -0.40, -0.87), 1.0)
	_rig._aim_segment(pose, _fa_l, _ha_l, Vector3(0.18, -0.26, -0.95), 1.0)
	_align_hand(pose, _ha_l, Vector3(0.18, -0.26, -0.95), Vector3(0.94, 0.20, 0.28))

	_rig._aim_segment(pose, _ua_r, _el_r, Vector3(-0.28, -0.40, -0.87), 1.0)
	_rig._aim_segment(pose, _fa_r, _ha_r, Vector3(-0.18, -0.26, -0.95), 1.0)
	_align_hand(pose, _ha_r, Vector3(-0.18, -0.26, -0.95), Vector3(-0.94, 0.20, 0.28))
	_curl_fingers_natural(pose, 0.24, 0.24)

	_rig._aim_segment(pose, _mt_l, _mk_l, Vector3(0.16, -0.34, -0.93), 1.0)
	_rig._aim_segment(pose, _mk_l, _ml_l, Vector3(0.12, -0.28, -0.95), 1.0)
	_rig._aim_segment(pose, _ml_l, _mf_l, Vector3(0.10, -0.24, -0.96), 1.0)
	_rig._aim_segment(pose, _mf_l, _tb_l, Vector3(0.08, -0.18, -0.98), 1.0)

	_rig._aim_segment(pose, _mt_r, _mk_r, Vector3(-0.16, -0.34, -0.93), 1.0)
	_rig._aim_segment(pose, _mk_r, _ml_r, Vector3(-0.12, -0.28, -0.95), 1.0)
	_rig._aim_segment(pose, _ml_r, _mf_r, Vector3(-0.10, -0.24, -0.96), 1.0)
	_rig._aim_segment(pose, _mf_r, _tb_r, Vector3(-0.08, -0.18, -0.98), 1.0)

	_rig._aim_wings(pose, Vector3(0.84, 0.30 + flutter, -0.44), Vector3(0.80, 0.22 - flutter, -0.56), 1.0)
	_clamp_floor(pose, 0.14)
	return pose


func _descend_touchdown_pose(upright: Array[Transform3D]) -> Array[Transform3D]:
	var pose: Array[Transform3D] = upright.duplicate()
	var knelt := _royal_guard_kneel_target(0.0)
	return _rig._blend(pose, knelt, 0.22)


func _royal_guard_kneel_target(breath: float) -> Array[Transform3D]:
	# Xây sạch từ _rest để vai và các ngón tay chính xác tuyệt đối, không cộng dồn xoay từ upright!
	var pose: Array[Transform3D] = _rest.duplicate()
	_shift_all(pose, Vector3(0.0, -0.82 + breath, 0.0))
	_pitch_upper_body(pose, 0.36 - breath * 0.4, 0.28)

	# CHÂN PHẢI (-X): Khuỵu đầu gối phải chạm mặt sàn, cẳng chân & bàn chân duỗi về sau.
	_rig._aim_segment(pose, _mt_r, _mk_r, Vector3(-0.26, -0.93, 0.26), 1.0)
	_rig._aim_segment(pose, _mk_r, _ml_r, Vector3(-0.08, -0.10, -0.99), 1.0)
	_rig._aim_segment(pose, _ml_r, _mf_r, Vector3(-0.06, -0.08, -0.99), 1.0)
	_rig._aim_segment(pose, _mf_r, _tb_r, Vector3(-0.05, -0.18, -0.98), 1.0)
	_rig._aim_segment(pose, _tb_r, _t1_r, Vector3(-0.05, -0.12, -0.99), 1.0)

	# CHÂN TRÁI (+X): Không khuỵu — bàn chân đặt vững trên sàn, đầu gối trái dựng cao phía trước.
	_rig._aim_segment(pose, _mt_l, _mk_l, Vector3(0.28, 0.30, 0.91), 1.0)
	_rig._aim_segment(pose, _mk_l, _ml_l, Vector3(0.05, -0.98, 0.14), 1.0)
	_rig._aim_segment(pose, _ml_l, _mf_l, Vector3(0.04, -0.99, 0.08), 1.0)
	_rig._aim_segment(pose, _mf_l, _tb_l, Vector3(0.08, -0.42, 0.90), 1.0)
	_rig._aim_segment(pose, _tb_l, _t1_l, Vector3(0.10, -0.10, 0.99), 1.0)

	# Vai hạ tự nhiên bám theo thân khi khuỵu gối.
	_set_shoulders(pose, 0.26, 0.08)

	# TAY PHẢI (-X): Duỗi thẳng chống chắc nắm tay xuống mặt sàn ngang cao độ gối phải!
	var ground_ref_y := minf(pose[_mk_r].origin.y, pose[_tb_l].origin.y)
	var hand_r_target := Vector3(pose[_mk_r].origin.x - 0.30, ground_ref_y + 0.04, pose[_mk_r].origin.z + 0.22)
	var sh_to_hand := (hand_r_target - pose[_ua_r].origin).normalized()
	_rig._aim_segment(pose, _ua_r, _el_r, sh_to_hand, 1.0)
	var fa_r_dir := (hand_r_target - pose[_fa_r].origin).normalized()
	_rig._aim_segment(pose, _fa_r, _ha_r, fa_r_dir, 1.0)
	_align_hand(pose, _ha_r, fa_r_dir, Vector3(-0.82, 0.15, 0.55))

	# TAY TRÁI (+X): Gập khuỷu, tỳ cẳng tay trái ngang lên đỉnh đầu gối trái, bàn tay cong thả lỏng tự nhiên!
	var knee_l_top := pose[_mk_l].origin + Vector3(0.02, 0.11, 0.04)
	var elbow_target := knee_l_top + Vector3(0.28, 0.15, -0.14)
	var ua_dir := (elbow_target - pose[_ua_l].origin).normalized()
	_rig._aim_segment(pose, _ua_l, _el_l, ua_dir, 1.0)
	var rest_on_knee := (knee_l_top + Vector3(-0.16, -0.02, 0.14) - pose[_fa_l].origin).normalized()
	_rig._aim_segment(pose, _fa_l, _ha_l, rest_on_knee, 1.0)
	_align_hand(pose, _ha_l, rest_on_knee, Vector3(0.18, 0.94, 0.28))

	# Tay phải nắm chắc chống đất (ngón cái khép gọn), tay trái cong thả lỏng tự nhiên tỳ trên đầu gối trái!
	_curl_fingers_natural(pose, 0.32, 0.92)

	# Đôi cánh xếp xuôi gọn lùi hẳn về sau lưng!
	_rig._aim_wings(pose, Vector3(0.56, -0.08, -0.82), Vector3(0.46, -0.24, -0.86), 1.0)
	_clamp_floor(pose, 0.06)
	return pose


func _set_shoulders(pose: Array[Transform3D], drop_rad: float, forward_rad: float) -> void:
	# Hạ nghiêng Shoulder.L/R đồng bộ theo tay để giáp vai ôm khít 100% cơ thể (không bao giờ tách hở!).
	if _sh_l >= 0:
		var sl := pose[_sh_l]
		sl.basis = (Basis(Vector3.UP, -forward_rad) * Basis(Vector3.BACK, -drop_rad)) * sl.basis
		_rig._repose_branch(pose, _sh_l, sl)
	if _sh_r >= 0:
		var sr := pose[_sh_r]
		sr.basis = (Basis(Vector3.UP, forward_rad) * Basis(Vector3.BACK, drop_rad)) * sr.basis
		_rig._repose_branch(pose, _sh_r, sr)


func _align_hand(pose: Array[Transform3D], hand_idx: int, finger_dir: Vector3, back_of_hand_dir: Vector3, weight: float = 1.0) -> void:
	# Căn chính xác 3 trục Hand.L/R (+Y = dọc ngón tay, +Z = mu bàn tay, -Z = lòng bàn tay) tránh vặn cổ tay bẹp!
	if hand_idx < 0 or weight <= 0.001:
		return
	var y_axis := finger_dir.normalized()
	var z_hint := back_of_hand_dir.normalized()
	var x_axis := y_axis.cross(z_hint)
	if x_axis.length_squared() < 0.0001:
		return
	x_axis = x_axis.normalized()
	var z_axis := x_axis.cross(y_axis).normalized()
	_rig._aim_bone_basis(pose, hand_idx, x_axis, y_axis, z_axis, weight)


func _curl_fingers_natural(pose: Array[Transform3D], left_amount: float, right_amount: float) -> void:
	# Trên cả 2 tay của Pyralon, +Z cục bộ là MU BÀN TAY (-Z là LÒNG BÀN TAY),
	# nên xoay góc ÂM quanh trục +X (Vector3.RIGHT) sẽ gập các đốt ngón tay VÀO TRONG lòng bàn tay hoàn toàn tự nhiên.
	# Đồng thời xoay ngón cái quanh trục +Z (adduction) để khép gọn sát lòng bàn tay, không bị chĩa ngang như càng cua!
	_apply_hand_curl(pose, _f1_l, _f2_l, _f3_l, _th_l, left_amount, 1.0)
	_apply_hand_curl(pose, _f1_r, _f2_r, _f3_r, _th_r, right_amount, -1.0)


func _apply_hand_curl(pose: Array[Transform3D], f1: PackedInt32Array, f2: PackedInt32Array,
		f3: PackedInt32Array, thumb: PackedInt32Array, amount: float, side: float) -> void:
	var a := clampf(amount, 0.0, 1.0)
	# Thả lỏng tự nhiên (a ~ 0.22), nắm hơi hờ (a ~ 0.52), nắm chặt (a ~ 0.92): giới hạn góc giải phẫu để không cuộn cục.
	var ang1 := -lerpf(0.0, 0.96, a)
	var ang2 := -lerpf(0.0, 1.10, clampf(a * 1.08, 0.0, 1.0))
	var ang3 := -lerpf(0.0, 0.68, a)
	for i: int in f1.size():
		var grad := lerpf(0.88, 1.12, float(i) / maxf(1.0, float(f1.size() - 1)))
		var bp := pose[f1[i]]
		bp.basis = bp.basis * Basis(Vector3.RIGHT, ang1 * grad)
		_rig._repose_branch(pose, f1[i], bp)
	for i: int in f2.size():
		var grad := lerpf(0.90, 1.12, float(i) / maxf(1.0, float(f2.size() - 1)))
		var bp := pose[f2[i]]
		bp.basis = bp.basis * Basis(Vector3.RIGHT, ang2 * grad)
		_rig._repose_branch(pose, f2[i], bp)
	for i: int in f3.size():
		var grad := lerpf(0.90, 1.10, float(i) / maxf(1.0, float(f3.size() - 1)))
		var bp := pose[f3[i]]
		bp.basis = bp.basis * Basis(Vector3.RIGHT, ang3 * grad)
		_rig._repose_branch(pose, f3[i], bp)
	for i: int in thumb.size():
		var idx := thumb[i]
		var bp := pose[idx]
		if i == 0:
			# Thumb1 gốc ở cổ tay đã chúc sẵn -27° về lòng bàn tay: giữ đốt 1 duỗi xuôi dọc cạnh ngón trỏ (+flex nhẹ khử độ chúc)
			# kết hợp khép sát (adduct) và xoay đối ngón (roll quanh +Y) để ngón cái ôm bên hông ngón trỏ thay vì thõng xuống dưới cổ tay!
			var adduct := side * lerpf(0.54, 0.78, a)
			var roll := side * lerpf(0.14, 0.44, a)
			var lift := lerpf(0.20, 0.10, a)
			bp.basis = bp.basis * Basis(Vector3.BACK, adduct) * Basis(Vector3.UP, roll) * Basis(Vector3.RIGHT, lift)
		elif i == 1:
			var adduct2 := side * lerpf(0.08, 0.22, a)
			var flex2 := -lerpf(0.08, 0.34, a)
			bp.basis = bp.basis * Basis(Vector3.BACK, adduct2) * Basis(Vector3.RIGHT, flex2)
		else:
			var adduct3 := side * lerpf(0.04, 0.14, a)
			var flex3 := -lerpf(0.06, 0.30, a)
			bp.basis = bp.basis * Basis(Vector3.BACK, adduct3) * Basis(Vector3.RIGHT, flex3)
		_rig._repose_branch(pose, idx, bp)


func _pitch_upper_body(pose: Array[Transform3D], chest_pitch: float, head_pitch: float) -> void:
	if _spine_p1 >= 0:
		var s1 := pose[_spine_p1]
		s1.basis = Basis(Vector3.RIGHT, chest_pitch * 0.35) * s1.basis
		_rig._repose_branch(pose, _spine_p1, s1)
	if _spine_p2 >= 0:
		var s2 := pose[_spine_p2]
		s2.basis = Basis(Vector3.RIGHT, chest_pitch * 0.35) * s2.basis
		_rig._repose_branch(pose, _spine_p2, s2)
	if _chest >= 0:
		var cp := pose[_chest]
		var pivot := cp.origin
		var target_idx := _chest_ik if _chest_ik >= 0 else _chest
		var rot := Basis(Vector3.RIGHT, chest_pitch)
		var adj := pose[target_idx]
		adj.origin = pivot + rot * (adj.origin - pivot)
		adj.basis = rot * adj.basis
		_rig._repose_branch(pose, target_idx, adj)
		if _head_ik >= 0:
			var hik := pose[_head_ik]
			hik.origin = pivot + rot * (hik.origin - pivot)
			hik.basis = rot * hik.basis
			_rig._repose_branch(pose, _head_ik, hik)
	if _head >= 0:
		var hp := pose[_head]
		var hpivot := hp.origin
		var h_target := _head_ik if _head_ik >= 0 else _head
		var hrot := Basis(Vector3.RIGHT, head_pitch)
		var hadj := pose[h_target]
		hadj.origin = hpivot + hrot * (hadj.origin - hpivot)
		hadj.basis = hrot * hadj.basis
		_rig._repose_branch(pose, h_target, hadj)


func _shift_all(pose: Array[Transform3D], offset: Vector3) -> void:
	if _root >= 0:
		var rp := pose[_root]
		rp.origin += offset
		_rig._repose_branch(pose, _root, rp)
	else:
		for i: int in pose.size():
			pose[i].origin += offset


func _clamp_floor(pose: Array[Transform3D], clearance: float) -> void:
	var min_y := INF
	for idx: int in [_mk_r, _mf_r, _tb_r, _t1_r, _mf_l, _tb_l, _t1_l, _ha_r, _ha_l]:
		if idx >= 0:
			min_y = minf(min_y, pose[idx].origin.y)
	if min_y < clearance:
		_shift_all(pose, Vector3(0.0, clearance - min_y, 0.0))
