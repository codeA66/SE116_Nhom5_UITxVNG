# Khu Tutorial — Kế hoạch triển khai

> **Cho agent thực hiện:** BẮT BUỘC dùng superpowers:subagent-driven-development hoặc superpowers:executing-plans để
> làm theo từng task. Các bước dùng ô `- [ ]` để đánh dấu.

**Mục tiêu:** Hồ sơ mới vào một khu tutorial 6 chặng (đi lại, kiếm, lướt né, quái đầu, cung, checkpoint + trận gộp),
học xong hoặc bỏ qua thì được tặng kiếm + cung, lưu, rồi sang Hub.

**Kiến trúc:** Màn riêng `levels/tutorial/tutorial.tscn` (gốc `ZoneRoot`). Mỗi chặng là một `CourseStep` (có
`activated` + `is_active()`) làm nguồn cho một `StoneGate` có sẵn. Một node `TutorialCourse` lo an toàn máu, hồi sinh
tại chỗ, gợi ý đúng lúc và rời khu. `SceneManager.go_to_last_checkpoint` chuyển hồ sơ mới vào khu khi chưa có cờ
`tutorial.done`.

**Công nghệ:** Godot 4.7.2, GDScript, renderer GL Compatibility. Test là scene tự chạy in `RESULT fails=N` (theo mẫu
`tests/levels/hub/test_hub.gd`). Model: Blender 5.2 → GLB vertex color, script import `palace_import.gd`.

**Thiết kế:** `docs/superpowers/specs/2026-12-11-tutorial-zone-design.md` (bản gốc đang ở
`C:\Users\lebac\AppData\Local\Temp\claude\s\354525354221\scratchpad\tutorial_zone_design.md`). Đọc kèm kế hoạch.

## Ràng buộc chung

- Làm trên nhánh `feature/tutorial-zone` tách từ `origin/main` mới nhất, worktree `D:/SE116/wt_tutorial`. Không động
  vào worktree `wt_wind_map_ui` và repo chính (editor đang mở ở repo chính: không chạy Godot ngầm ở đó).
- Chạy Godot với `APPDATA`/`LOCALAPPDATA` riêng ở thư mục nháp; exe
  `C:/Users/lebac/Downloads/Godot_v4.7.2-stable_win64_console.exe`.
- **Chạy test chỉ khi người dùng đồng ý.** Xin một lần cho cả danh sách test ở các task trước khi bắt đầu Task 1.
- Không commit/push khi người dùng chưa yêu cầu (các bước "Commit" dưới đây chỉ làm khi được bảo).
- File `.tscn` sửa bằng thay chữ (sed/python), không mở rồi lưu lại bằng Godot (diff khổng lồ). File `.tscn` **mới**
  thì được tạo bằng script Godot.
- Không sửa file chỉ đọc: `CLAUDE.md`, `AGENTS.md`, `docs/map_building_rules.md`, `docs/export_release_rules.md`,
  `.claude/settings.json`, `.github/CODEOWNERS`, `.githooks/pre-commit`. Không bỏ qua hook.
- Chữ trong game tiếng Việt, mỗi gợi ý một câu ngắn.
- Cờ: `tutorial.done` (đã xong hoặc bỏ qua), `level_1.sword`, `level_1.bow` (trùng `persistent_id` chỗ nhặt ở phòng
  1 và phòng 10 map Gió).
- Model theo `docs/map_building_rules.md`: vertex color, vật liệu chung của kit, `.glb` trong project, `.blend` ngoài.
- Ánh sáng mức "C": ambient `#8a8670` năng lượng 0.95, saturation 0.95, contrast 1.04, brightness 1.12, sương
  `#a8b0a8` mật độ 0.004, độ đậm bóng 0.6.

## Trọng tâm khi review

1. Thoát game ngay sau khi bỏ qua tutorial → mở lại phải vào Hub, còn kiếm + cung (Task 1 có test).
2. Chết ở Hub / map Gió sau khi rời khu → hồi sinh ở Hub/checkpoint, không bao giờ về khu tutorial (Task 1).
3. Bị đánh xuống 0 máu ở chặng 1–5 → còn 1 ô, không chết (Task 3).
4. Bấm lướt sớm hoặc muộn so với tia → không tính là né, không kẹt cổng; tia vẫn bắn lại để thử tiếp (Task 5).
5. Hết năng lượng khi đang ở chặng cung mà không còn bù nhìn trong tầm → bù nhìn nạp đặt ngay cạnh, cổng chặng cung
   không cần năng lượng nào ngoài cái nạp được (Task 8 bố cục + Task 9 test).

---

### Task 0: Nhánh và tài liệu

**Files:**
- Create: `docs/superpowers/specs/2026-12-11-tutorial-zone-design.md` (copy bản thiết kế đã duyệt)
- Create: `docs/superpowers/plans/2026-12-11-tutorial-zone.md` (copy kế hoạch này)

- [ ] `git -C D:/SE116/SE116_Nhom5_UITxVNG worktree add -b feature/tutorial-zone D:/SE116/wt_tutorial origin/main`
- [ ] Copy `.godot` từ repo chính sang worktree (robocopy, như các worktree khác) rồi `--headless --import` một lần.
- [ ] Copy hai tài liệu vào `docs/superpowers/...`.
- [ ] Commit (khi được yêu cầu): `docs: thiết kế và kế hoạch khu tutorial`.

### Task 1: Luồng hồ sơ mới + rời khu (lưu, tặng vũ khí)

**Files:**
- Create: `resources/world/zones/tutorial.tres` (ZoneData: `id = &"tutorial"`, `display_name = "Bãi Tập"`,
  `scene_path = "res://levels/tutorial/tutorial.tscn"`, `arrival_id = &"start"`)
- Modify: `resources/world/zones/zone_registry.tres` (thêm `tutorial.tres`)
- Modify: `autoload/scene_manager.gd` (nhánh không có checkpoint trong `go_to_last_checkpoint`)
- Create: `levels/tutorial/tutorial_exit.gd`
- Create: `levels/tutorial/tutorial.tscn` (tạm: ZoneRoot + `Start` Marker3D + sàn phẳng; Task 8 dựng thật)
- Test: `tests/levels/tutorial/routing/test_tutorial_routing.gd` + `.tscn`
- Modify: `tests/levels/hub/test_hub.gd` (UC1 đặt `GameState.set_flag(&"tutorial.done")` trước khi vào Hub) —
  **test của người khác: báo người dùng trước khi sửa**

**Interfaces:**
- Produces:
  - `SceneManager.TUTORIAL_ZONE: String = "res://levels/tutorial/tutorial.tscn"`
  - `SceneManager.NEW_PROFILE_ROUTE: Array[Dictionary]` = `[{"zone": TUTORIAL_ZONE, "done_flag": &"tutorial.done"}]`
    (chuỗi có thứ tự; intro sau này thêm vào đầu)
  - `SceneManager.get_new_profile_zone() -> String`: zone đầu tiên trong route có `done_flag` chưa đặt, hết thì
    `START_ZONE`
  - `class_name TutorialExit` (RefCounted) `static func finish(skipped: bool) -> void`: tặng
    `sword.tres` (equip = true) và `bow.tres` (equip = false) bằng `GameState.grant_weapon_permanent`; đặt cờ bằng
    `GameState.set_flag_permanent` cho `tutorial.done`, `level_1.sword`, `level_1.bow` (+ `tutorial.skipped` nếu
    skipped); `GameState.set_checkpoint(SceneManager.START_ZONE, &"start")`; rồi
    `SceneManager.change_zone(SceneManager.START_ZONE, &"start")`.

- [ ] **Viết test lỗi** `test_tutorial_routing.gd` (mẫu `test_hub.gd`: `SaveManager.block_saving()`,
  `GameState.replace_progress(PlayerProgress.new())`, `_check(cond, msg)`, in `TUTORIAL_ROUTING RESULT fails=N`):
  - `TC01` hồ sơ mới: `SceneManager.go_to_last_checkpoint()` → chờ `zone_ready` →
    `get_tree().current_scene.scene_file_path == SceneManager.TUTORIAL_ZONE`
  - `TC02` `TutorialExit.finish(false)` → chờ `zone_ready` → scene là `START_ZONE`;
    `GameState.get_weapon_in_slot(WeaponData.Slot.SWORD) != null`, `...Slot.BOW) != null`;
    `has_flag(&"tutorial.done")`, `has_flag(&"level_1.sword")`, `has_flag(&"level_1.bow")`;
    `GameState.get_checkpoint_zone() == SceneManager.START_ZONE`
  - `TC03` sau TC02, `SceneManager.respawn_at_checkpoint()` → scene là `START_ZONE` (không về tutorial) và vẫn còn
    kiếm + cung (đã chốt vào bản chụp)
  - `TC04` hồ sơ mới, `TutorialExit.finish(true)` → giống TC02 + `has_flag(&"tutorial.skipped")`
  - `TC05` hồ sơ có `tutorial.done` nhưng chưa có checkpoint → `go_to_last_checkpoint()` vào `START_ZONE`
- [ ] Chạy (khi được đồng ý): `godot --path D:/SE116/wt_tutorial --resolution 1280x720
  res://tests/levels/tutorial/routing/test_tutorial_routing.tscn` → kỳ vọng FAIL (chưa có `TUTORIAL_ZONE`).
- [ ] Làm ZoneData, registry, `scene_manager.gd`, `tutorial_exit.gd`, scene tạm.
- [ ] Chạy lại → `TUTORIAL_ROUTING RESULT fails=0`.
- [ ] Sửa UC1 `test_hub.gd` (sau khi người dùng đồng ý), chạy `test_hub.tscn` → `fails=0`.
- [ ] Commit (khi được yêu cầu).

### Task 2: CourseStep và các nguồn mở cổng

**Files:**
- Create: `levels/tutorial/course/course_step.gd`
- Create: `levels/tutorial/course/archery_target/archery_target.gd` + `.tscn`
- Test: `tests/levels/tutorial/course_step/test_course_step.gd` + `.tscn`

**Interfaces:**
- Produces:
  - `class_name CourseStep extends Node`: `signal activated`, `signal progressed(count: int, required: int)`,
    `@export var required: int = 1`, `var count: int`, `func is_active() -> bool` (`count >= required`),
    `func add_progress(amount: int = 1) -> void` (kẹp tại `required`, phát `progressed`, phát `activated` đúng một
    lần khi đạt), `func complete() -> void` (đặt đủ ngay).
  - `class_name ArcheryTarget extends StaticBody3D`: có `HurtboxComponent` (lớp enemy để mũi tên trúng, như
    `arrow.gd` `collision_mask = 5`) + `HealthComponent` đủ lớn; `signal hit`; mỗi lần `hurt` → `hit.emit()`, máu
    hồi đầy, nháy sáng. Cũng là nguồn `StoneGate` (`activated` + `is_active()` sau lần trúng đầu).
  - Nối có sẵn: `StoneGate.sources = [step]` (StoneGate tự nối `activated`, gọi `is_active()`).

- [ ] **Viết test lỗi:** `TC01` step `required = 3`: 2 lần `add_progress` → `is_active() == false`, lần 3 → true và
  `activated` phát đúng 1 lần (lần 4 không phát lại). `TC02` StoneGate thật (`stone_gate.tscn`) với
  `sources = [step]` → `complete()` → `gate.is_open == true`. `TC03` ArcheryTarget: gọi
  `hurtbox.receive_hit(DamageInfo)` (amount 1) → `hit` phát, `is_active() == true`, máu vẫn đầy.
- [ ] Chạy → FAIL. Làm 2 script + scene. Chạy → `fails=0`. Commit (khi được yêu cầu).

### Task 3: TutorialCourse — an toàn máu và hồi sinh tại chỗ

**Files:**
- Create: `levels/tutorial/course/tutorial_course.gd`
- Test: `tests/levels/tutorial/course_safety/test_course_safety.gd` + `.tscn`

**Interfaces:**
- Consumes: `ZoneRoot.player_spawned(player)`, `player.health: HealthComponent` (`health_changed` phát **trước**
  `died` trong `take_damage`), `Player.register_local_respawn(handler: Callable)`,
  `Player.revive_locally(pos: Vector3, facing: Vector3)`.
- Produces: `class_name TutorialCourse extends Node` (con trực tiếp của ZoneRoot):
  - `@export var health_floor: bool = true` — bật: trong `health_changed`, nếu `current == 0` thì
    `health.set_current_health(1)` (để `died` không phát; không sửa `HealthComponent`).
  - `@export var respawn_point: Marker3D` — nơi hồi sinh khi chết (Task 8 đổi sang checkpoint chặng 6).
  - `func set_respawn_point(marker: Marker3D) -> void`, `func set_health_floor(on: bool) -> void`
  - `signal player_revived` (Task 8 nối để đặt lại 2 quái chặng 6).
  - Khi `player_spawned`: nối `health_changed`, gọi `register_local_respawn(_revive)`; `_revive(player)` →
    `player.revive_locally(respawn_point.global_position, -respawn_point.global_basis.z)` rồi `player_revived.emit()`.
  - `_exit_tree`: `unregister_local_respawn`.
  - `func save_quietly() -> void` = `GameState.commit_progress()` (ghi file, **không** đổi checkpoint). Task 8 gọi khi
    chặng 2 và chặng 5 xong, để thoát game giữa khu không mất kiếm / cung (thiết kế: "giữ ngay lúc nhặt"). Lần sau
    vào lại: chưa có checkpoint, chưa `tutorial.done` → vào lại khu, chỗ nhặt đã biến mất nhờ cờ `level_1.*`.

- [ ] **Viết test lỗi** (dựng ZoneRoot nhỏ: sàn, `Start`, TutorialCourse, Marker `Revive`): `TC01` floor bật,
  `player.health.take_damage(99)` → `current_health == 1`, state không phải `Dead`. `TC02` floor tắt, take_damage(99)
  → sau màn chết, player ở `Revive` (khoảng cách < 0.5 m), máu đầy, scene **không** tải lại (cùng instance ZoneRoot),
  `player_revived` phát 1 lần. `TC03` `GameState.add_weapon(sword)` rồi `save_quietly()` → `GameState.replace_progress`
  bằng bản đọc lại từ file lưu của test (`SaveManager.use_storage_dir("user://tutorial_tests")`) còn kiếm và
  `has_checkpoint() == false`.
- [ ] Chạy → FAIL. Làm `tutorial_course.gd`. Chạy → `fails=0`. Commit (khi được yêu cầu).

### Task 4: Bài hướng dẫn mới + làm nổi thanh máu / năng lượng

**Files:**
- Create: `resources/tutorials/data/tut_dodge.tres`, `tut_health.tres`, `tut_energy.tres`
- Modify: `resources/tutorials/catalog.tres` (thêm 3 bài)
- Modify: `resources/tutorials/tutorial_data.gd` (thêm `@export var hud_focus: StringName = &""` trong nhóm
  "Màn hướng dẫn": `&"health"` / `&"energy"`)
- Modify: `ui/hud/tutorials/tutorial_popup.gd` (tổng quát `_show_energy_focus` thành
  `_show_focus(target: Control, hold_time: float, on_finished: Callable)`; khi hiện bài có `hud_focus` thì làm nổi
  `GameHud` `HealthPanel` hoặc `energy_bar` tương ứng)
- Create: `levels/tutorial/course/just_in_time_hints.gd`
- Test: `tests/levels/tutorial/hints/test_tutorial_hints.gd` + `.tscn`

**Nội dung bài (chữ chốt):**
- `tut_dodge`: title "Lướt Né", `input_action = &"dash"`, summary "Lướt xuyên qua đòn đánh để không bị thương.",
  `wait_for_action = true`, `completion_state = &"Dash"`, category "Cơ bản".
- `tut_health`: title "Máu", `hud_focus = &"health"`, summary "Mỗi ô là một phần máu. Hết ô thì ngã, chạm
  checkpoint để hồi đầy.", `pause_game = false`, `display_duration` mặc định.
- `tut_energy`: title "Năng Lượng", `hud_focus = &"energy"`, summary "Bắn cung tốn năng lượng. Chém trúng địch để
  nạp lại."

**Interfaces:**
- Produces: `class_name JustInTimeHints extends Node` (con của TutorialCourse):
  - Nối `player.health.damaged` → lần đầu: `GameState.unlock_tutorial(tut_health)`.
  - Nối `player.energy.insufficient` → lần đầu: `GameState.unlock_tutorial(tut_energy)`.
  - `func show_dodge_hint() -> void` → `GameState.unlock_tutorial(tut_dodge)`; nếu đã mở thì gọi
    `TutorialPopup.show_tutorial(tut_dodge)` để hiện lại (dùng ở chặng 4 khi quái vung đòn lần đầu).
  - `@export var idle_nudge_time: float = 5.0`: khi popup đang chờ thao tác mà player đứng yên quá thời gian này thì
    hiện lại bài đang chờ (gọi lại `show_tutorial`).

- [ ] **Viết test lỗi:** `TC01` `player.health.take_damage(1)` → `GameState.has_tutorial(&"tut_health")`; lần 2 không
  phát popup lần nữa. `TC02` `player.energy.set_current(0)` rồi `energy.spend(1)` → `has_tutorial(&"tut_energy")`.
  `TC03` khi `tut_health` hiện, node focus của TutorialPopup hiển thị và tâm nằm trong rect của `HealthPanel`.
  `TC04` (đúng với cảm ứng) bật chế độ cảm ứng như `touch_controls` → prompt của `tut_dodge` hiện nút cảm ứng (nếu
  hệ hiện tại chưa làm được: dừng, báo người dùng, không tự mở rộng phạm vi).
- [ ] Chạy → FAIL. Làm. Chạy → `fails=0`. Chạy thêm bài test popup có sẵn nếu có (tìm `tests/**/tutorial*`).
  Commit (khi được yêu cầu).

### Task 5: Chặng lướt né (tượng tia không gây sát thương)

**Files:**
- Create: `levels/tutorial/course/dodge_drill/dodge_drill.gd`
- Create: `levels/tutorial/course/dodge_drill/tutorial_laser_statue.tres` (LaserStatueData: `aim_time 2.0`,
  `lock_time 0.8`, `lock_flashes 4`, `sweep_time 0.5`, `cooldown_time 2.0`, `track_speed 4.0`, `damage 1`)
- Test: `tests/levels/tutorial/dodge_drill/test_dodge_drill.gd` + `.tscn`

**Interfaces:**
- Consumes: `laser_statue.tscn` (`signal fired(from, to)`, `is_damaging()`, `data: LaserStatueData`),
  `HurtboxComponent.add_hit_interceptor(cb)` (cb trả true = nuốt đòn, không trừ máu, không `hurt`),
  `player.state_machine.current_state.name`, `CourseStep` (Task 2).
- Produces: `class_name DodgeDrill extends Node3D`:
  - `@export var statue: Node3D`, `@export var step: CourseStep` (`required = 2`), `@export var zone_area: Area3D`
    (hành lang: chỉ hoạt động khi player ở trong).
  - Khi player trong `zone_area`: thêm interceptor vào hurtbox của player, nuốt đòn có `info.source` là `statue`
    (hoặc con của nó) → đếm "trúng" của lượt này + đẩy lùi nhẹ bằng velocity, hiện chữ "Lướt để né!". Ra khỏi vùng
    thì gỡ interceptor.
  - Mỗi `fired`: theo dõi đến hết `sweep_time`; nếu trong lượt đó player ở state `Dash` lúc tia đang gây sát thương
    và không bị "trúng" → `step.add_progress()`, hiện chữ nổi "Né được!" trên đầu Foxy.
  - `step.activated` → tắt tượng (`set_physics_process(false)` / ẩn đường cảnh báo).

- [ ] **Viết test lỗi:** `TC01` player đứng yên trên đường tia, đợi một lượt `fired` → máu không đổi, count 0.
  `TC02` giả lập: khi `locked` phát, ép `transition_to(&"Dash")` đúng lúc → count 1, máu không đổi. `TC03` hai lượt né
  → `step.is_active()`, cổng mở. `TC04` lướt quá sớm (trước `locked`) → count không tăng.
- [ ] Chạy → FAIL. Làm. Chạy → `fails=0`. Commit (khi được yêu cầu).

### Task 6: Màn chọn đầu khu (Học / Bỏ qua)

**Files:**
- Create: `levels/tutorial/intro_choice/intro_choice.gd` + `.tscn` (CanvasLayer, dừng game, 2 nút lớn bấm bằng chuột
  hoặc chạm: "Học cách chơi" (mặc định, có focus) và "Bỏ qua")
- Test: `tests/levels/tutorial/intro_choice/test_intro_choice.gd` + `.tscn`

**Interfaces:**
- Consumes: `TutorialExit.finish(skipped)` (Task 1).
- Produces: `class_name IntroChoice extends CanvasLayer`: `signal chose_learn`; hiện khi `player_spawned` nếu chưa có
  cờ `tutorial.started`; "Học" → đặt cờ `tutorial.started` (thường, không lưu file), bỏ dừng, `chose_learn.emit()`;
  "Bỏ qua" → `TutorialExit.finish(true)`.
- Quyết định của Claude (ghi lại để người dùng thấy): dùng màn chọn hai nút thay vì "giữ phím để bỏ qua" vì người
  chưa chơi game bao giờ dễ hiểu nút hơn; vẫn tránh bấm nhầm vì nút mặc định là "Học".

- [ ] **Viết test lỗi:** `TC01` vào khu → IntroChoice hiện, `get_tree().paused == true`. `TC02` bấm "Học"
  (`button.pressed.emit()`) → ẩn, hết dừng, có cờ `tutorial.started`. `TC03` hồ sơ mới khác, bấm "Bỏ qua" → về
  `START_ZONE`, có kiếm + cung + `tutorial.done`.
- [ ] Chạy → FAIL. Làm. Chạy → `fails=0`. Commit (khi được yêu cầu).

### Task 7: Đưa model vào project

**Files:**
- Create: `assets/models/tutorial/` + `.glb` và `.glb.import` cho: `stone_gate_t1`, `stone_gate_t1_rune`,
  `t1_wall_v3`, `stair_t1`, `landing_t1`, `column_t1`, `column_stump_t1`, `column_fallen_t1`, `lantern_t1`,
  `edge_dress` (nguồn: thư mục nháp `deco_v3/` và `edge_dress.glb`)
- Create: `assets/models/tutorial/stone_gate_t1.tscn` (StoneGate thừa kế `stone_gate.tscn`: ẩn `Slab`/`Rune`, thêm 2
  GLB vào `Visual`, rune dùng `wind_glow.tres`)
- `.blend` nguồn (nếu lưu) đặt ở `D:/SE116/blend_sources/tutorial/`, không vào project.

- [ ] `.import` lấy mẫu từ `assets/models/map_wind/wind_palace_v1/t1v2/standing_lantern.glb.import` (bỏ dòng `uid`,
  `source_file`, `dest_files`, `path`), script import `palace_import.gd`.
- [ ] `--headless --import` ở worktree → không lỗi; mỗi `.import` có `uid` mới.
- [ ] Kiểm theo `docs/map_building_rules.md` mục checklist (vertex color, vật liệu chung, số tam giác ≤ ngân sách).
- [ ] Commit (khi được yêu cầu).

### Task 8: Dựng màn `tutorial.tscn` đủ 6 chặng

**Files:**
- Modify (thay bản tạm): `levels/tutorial/tutorial.tscn`, dựng bằng script Godot
  `D:/SE116/blend_sources/tutorial/build_tutorial_scene.gd` (chạy `-s`, lưu PackedScene; script giữ ngoài project để
  dựng lại được)
- Create: `levels/tutorial/lighting/tutorial_environment.tres` (Environment mức "C" ở Ràng buộc chung)
- Create: `levels/tutorial/course/course_shrine.gd` (vùng chạm checkpoint chặng 6: hồi đầy máu, mở
  `tut_checkpoint`, gọi `TutorialCourse.set_respawn_point`, tắt `health_floor`; **không** gọi `set_checkpoint`;
  hình dùng `objects/core/checkpoint/wind_shrine_visual.tscn`)

**Bố cục (người làm tự chỉnh kích thước):** lối một chiều theo sơ đồ thiết kế; sàn bộ kit `wind_palace_v1`, tường
`t1_wall_v3`, đá + cỏ rìa `edge_dress`, đèn `lantern_t1` sáng dẫn đường, mỗi chặng ngăn bằng `stone_gate_t1.tscn`.

| Chặng | Đặt | Nguồn cổng |
|---|---|---|
| 1 | `Start`, `AreaTitleTrigger` ("Bãi Tập"), `TutorialTrigger` `tut_movement`, `IntroChoice` | `CourseStep` hoàn thành bằng `Area3D` trước cổng |
| 2 | `WeaponPickup` kiếm (`persistent_id = &"level_1.sword"`), `TutorialTrigger` `tut_sword`, `wooden_training_dummy` | `CourseStep required = 3`, đếm `hurt` của bù nhìn |
| 3 | Hành lang ~12 m, `laser_statue` dùng `tutorial_laser_statue.tres`, `DodgeDrill` | `CourseStep required = 2` |
| 4 | 1 `entities/enemies/palace/enemy_1/enemy_1.tscn`; khi nó vào state đòn lần đầu → `JustInTimeHints.show_dodge_hint()` | `CourseStep` hoàn thành khi `HealthComponent.died` của quái |
| 5 | `WeaponPickup` cung (`persistent_id = &"level_1.bow"`), `TutorialTrigger` `tut_bow`, `ArcheryTarget` bên kia khe, 1 `wooden_training_dummy` ngay cạnh | chính `ArcheryTarget` |
| 6 | `CourseShrine`, 2 `enemy_1`, khi `TutorialCourse.player_revived` → đặt lại 2 quái về chỗ cũ, đầy máu | `CourseStep required = 2` (2 quái chết) |
| Cuối | `Area3D` sau cổng 6 → `TutorialExit.finish(false)` | — |

Nối thêm: `activated` của CourseStep chặng 2 và ArcheryTarget chặng 5 → `TutorialCourse.save_quietly()`.

- [ ] Viết script dựng, chạy, mở màn bằng cửa sổ xem (`view_v2.gd` có `VIEW_SHOT`) chụp 3 ảnh tổng quan gửi người
  dùng duyệt nhìn.
- [ ] Kiểm chồng lấn theo `docs/map_building_rules.md` mục 4.
- [ ] Commit (khi được yêu cầu).

### Task 9: Test chơi xuyên suốt khu

**Files:**
- Test: `tests/levels/tutorial/course_flow/test_tutorial_flow.gd` + `.tscn`

- [ ] **Viết test** (đi bộ thật bằng `Input.action_press` như `test_wind_trial.gd`, chỗ khó giả lập thì gọi thẳng):
  `TC01` vào khu: IntroChoice hiện, chọn Học. `TC02` đi tới cổng 1 → mở. `TC03` nhặt kiếm, 3 nhát chém trúng bù
  nhìn → cổng 2 mở, có `tut_sword`. `TC04` 2 lần né tia → cổng 3 mở, máu không đổi. `TC05` quái chặng 4 đánh trúng
  tới 0 máu → còn 1 ô, có `tut_health`; hạ quái → cổng 4 mở. `TC06` nhặt cung, bắn đến hết năng lượng → có
  `tut_energy`; chém bù nhìn → năng lượng tăng; bắn trúng bia → cổng 5 mở. `TC07` chạm shrine → máu đầy, chưa có
  checkpoint lưu (`GameState.has_checkpoint() == false`). `TC08` chết ở chặng 6 → hồi sinh ở shrine, cổng 1–5 vẫn mở,
  2 quái đặt lại. `TC09` hạ 2 quái → qua cổng cuối → vào Hub với kiếm + cung, `tutorial.done`.
  In `TUTORIAL_FLOW RESULT fails=N`.
- [ ] Chạy (khi được đồng ý) → `fails=0` (sửa lỗi ở task tương ứng nếu fail).
- [ ] Commit (khi được yêu cầu).

### Task 10: Ảnh hưởng tới map Gió và test cũ

- [ ] Kiểm phòng 1 (`room_01_dock.scn`) và phòng 10 (`room_10_tier2_gate.scn`) khi đã có cờ `level_1.sword` /
  `level_1.bow`: chỗ nhặt biến mất, đèn `SwordGlow` / `BowGlow` còn sáng không có gì (ghi lại, báo người dùng —
  sửa phòng là việc của người làm map Gió), hội thoại NPC phòng 10 có điều kiện liên quan cung vẫn hợp lý.
- [ ] Xin đồng ý rồi chạy: `tests/levels/wind_map/wind_trial/test_wind_trial.tscn`,
  `tests/levels/hub/test_hub.tscn`, `tests/levels/wind_map/tier_split/test_tier_route.tscn`. Ghi kết quả.
- [ ] Báo người dùng các thứ cần nhóm quyết: thứ tự intro → tutorial → Hub; đèn glow thừa ở phòng 1 / 10.
