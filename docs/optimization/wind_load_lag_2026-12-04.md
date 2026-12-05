# Map Gió: vào khu lâu và giật lúc chơi (đo 04/12/2026)

Máy đo: laptop i5-1035G1 + GeForce MX230, Windows, Godot 4.7.2, renderer Compatibility, 1280×720, vsync bật.
Chạy từ source (không phải bản export), save và shader cache để ở thư mục riêng.
Số đo giữa các lần dao động mạnh (máy nóng dần), nên mỗi mục đều đo từ 2 lần trở lên.

Nguyên tắc: **chỉ nhận cách tối ưu giữ nguyên hình ảnh và game feel.**

## 1. Một lần vào map Gió gồm những gì

| Giai đoạn | Thời gian | Ghi chú |
|---|---|---|
| A. Đọc 646 file ở luồng nền | 10–23 s | Màn loading còn chạy, không đứng hình |
| B. Một frame đứng hình khi dựng khu | 3,3–5,6 s | Tải `player.tscn` trên luồng chính 2,8–2,9 s, `_ready` của 14.700 node 1,8–2,0 s |
| C. Warmup shader (đã có shader cache) | 4,7–6,4 s | 1.800 bản sao, lô tối đa 16 → 116 lô |
| C'. Warmup lần đầu trên máy (chưa có cache) | 14,4 s | Godot lưu shader đã dịch ở `user://shader_cache`, lần sau đọc lại |

Chết và hồi sinh cũng nạp lại cả khu, nên B và C lặp lại sau mỗi lần chết (đo được 4,7–12,4 s).

Chi phí từng loại file trong A (tải lần lượt từng phụ thuộc, chạy từ source):
- `.gd`: 8,3 s
- `.tscn`: 7,8 s
- `.scn`: 2,5 s
- `.tres`: 1,5 s
- `.glb`: 0,5 s

Bản export đổi script và scene text sang dạng nhị phân nên A trên bản export sẽ nhỏ hơn. **Chưa đo được trên bản export**:
bản release không chạy script đo bằng `-s`.

File nặng nhất: `tier3_test.tscn` + `tier3_test.gd` khoảng 2,1 s, `armored_polar_bear.tscn` 0,76 s,
`monkey_chieftain.tscn` cùng animation khoảng 1,1 s.

## 2. Đã sửa (chưa commit, nhánh `feature/turtle-reward`)

1. **Giữ prefab player trong bộ nhớ, tải nền song song với khu**
   - `SceneManager.get_player_scene()`, `levels/_base/zone_root.gd`.
   - Nhả trong `_exit_tree` để lúc thoát game không còn tài nguyên bị giữ (lý do commit `4f736063` bỏ preload).
2. **Lô warmup tối đa 128 trên PC, giữ 16 trên web**
   - `ShaderWarmupData.web_batch_size`, `get_max_batch_size()`, `shader_warmup_default.tres`.
   - Phần tự co lô theo `frame_budget_ms` vẫn giữ.

Kết quả (2 lượt trước, 2 lượt sau; mỗi lượt vào khu 1 lần rồi nạp lại 2 lần):

| | Trước | Sau |
|---|---|---|
| Hồi sinh / nạp lại khu (tổng) | 4,7–12,4 s | **2,8–3,0 s** |
| Warmup khi nạp lại | 2,2–4,6 s | **0,4–0,5 s** |
| Vào khu lần đầu: frame đứng dài nhất | 3,2–4,3 s | **1,6–1,7 s** |
| Vào khu lần đầu: warmup | 4,7–6,2 s | **3,1–3,5 s** |

- Warmup vẫn vẽ đủ 1.800/1.800 bản sao (21 lô thay vì 116).
- Log lúc thoát giống hệt trước khi sửa (không rò tài nguyên mới).
- Chưa kiểm tra: bản web, bản export, các khu khác, test TC7 (`test_resource_lifecycle`).

### Việc 4 + 5 (chưa commit)

- **Sàn vỡ** (`crumbling_floor.gd`, `CrumblingFloorState.needs_physics()`, `solid.gd`):
  - Ô ở state `Solid` tự tắt `_physics_process`; đổi state thì bật lại.
  - State mới mặc định vẫn chạy mỗi tick, nên thêm state không cần sửa `crumbling_floor.gd`.
  - Hàm nối signal đặt tên `_on_floor_state_changed` để không trùng `KhamSinkingTile._on_state_changed` (map Lửa).
- **Hurtbox:** chỉ chạy `_physics_process` khi đang đếm ngược bất tử. Vẫn đếm theo delta vật lý nên pause và hitstop dừng
  bất tử như cũ.
- **Bóng dưới chân:** dùng lại một `PhysicsRayQueryParameters3D` thay vì tạo mới mỗi tick.

Kiểm hành vi thật trong map Gió:
- Ô sàn chạy đủ vòng: lành (tắt xử lý) → bước lên → nứt → rơi sau 0,99 s (`crack_time` 0,95) → hiện lại sau 2,6 s → tự tắt
  xử lý sau 5 ms.
- Hurtbox: trước sửa 64/64 hurtbox chạy mỗi tick, sau sửa 0/64. Bất tử 0,5 s hết sau 504 ms (trước sửa 491 ms) và tự tắt.
- Bóng chân player vẫn nằm đúng dưới chân, cách mặt đất 0,03 m, như trước sửa.
- Vật lý mỗi tick (trung bình 8 lần đo): 6,5 → 6,2 ms. Lợi ít, nằm trong độ nhiễu của máy, đúng như dự kiến
  "hiệu quả thấp".
- Chưa chạy thử: `KhamSinkingTile` (map Lửa level 3), chỉ đối chiếu bằng đọc code.

Ghi chú: `levels/_base/tier_zone.gd` đã tắt xử lý các tier mà người chơi không đứng trong. Phần giật ở mục 3 là do quái ở xa
**trong cùng tier**.

## 3. Vật lý lúc chơi: quái ở xa vẫn chạy

> **Sửa lại (05/12):** bảng dưới đây là lần đo đầu. Lúc đó cụm frame 120–150 ms biến mất khi tạm dừng quái ở xa, nhưng
> đo lại thì cụm giật vẫn xuất hiện cả khi quái đã ngủ hết, trong khi GPU chỉ khoảng 22–30 ms và CPU render khoảng 3 ms.
> **Cụm giật không do quái**, nguyên nhân chưa rõ (có thể do laptop: nhiệt độ, chuyển đổi giữa hai GPU). Phần chắc chắn
> chỉ là thời gian vật lý mỗi tick.

Map Gió có 51 quái và 27 ô sàn vỡ. Tất cả chạy state machine và `move_and_slide` mỗi tick vật lý, dù ở rất xa người chơi.
Thử tạm dừng quái cách người chơi hơn 40 m (`PROCESS_MODE_DISABLED` lúc chạy):

| Điểm | Frame chậm nhất 5% | Số frame > 100 ms | Vật lý / tick (trung vị) |
|---|---|---|---|
| test_22 | 134 → 36 ms | 34 → 0 | 6,6 → 4,0 ms |
| test_25 | 127 → 30 ms | 41 → 0 | 6,9 → 6,0 ms |
| test_2c | 127 → 32 ms | 23 → 2 | 11,6 → 5,0 ms |
| wind_trial_gate | 70 → 20 ms | 1 → 0 | 9,7 → 3,1 ms |
| tier3_boss_gate | 55 → 18 ms | 3 → 0 | 11,4 → 4,5 ms |

Tắt thêm vật lý của sàn vỡ đang đứng yên chỉ bớt thêm 0,4–1 ms.

### Việc 3: quái ngủ khi ra khỏi màn hình (đã làm 05/12, chưa commit)

- Component `components/ai/offscreen_sleep/offscreen_sleep.gd` (`OffscreenSleep`, là một `VisibleOnScreenNotifier3D`),
  gắn sẵn trong `enemy.tscn`.
- Ngủ khi: ra khỏi màn hình **và** `can_sleep_offscreen()` trả true. Với quái: chưa có mục tiêu và còn sống.
  Quái đang đuổi hay đang đánh luôn chạy.
- Lúc ngủ:
  - `Character` bỏ qua FSM và `move_and_slide` bằng cờ riêng, không dùng `set_physics_process`, vì quái ném chuối tự
    bật/tắt cái đó.
  - Mọi node con đang xử lý và mọi `AnimationMixer` bị dừng; đánh dấu đúng node đã dừng để lúc thức chỉ bật lại chúng.
  - Va chạm, cảm biến, hurtbox vẫn hoạt động, nên phát hiện player hay bị bắn trúng là tự thức.
- Vùng nhận biết tự đặt theo khung bao model của quái, nới thêm `margin` 3 m (bóng đổ, tay chân vung ra).
- Thêm vật hoặc quái mới: chỉ cần hàm `can_sleep_offscreen()` / `set_offscreen_asleep()`, không sửa component.

Kiểm hành vi thật (map Gió):
- **0 quái đang hiện trên màn hình mà ngủ** (kiểm tại 6 điểm, 3 lần chạy). Số quái ngủ trong tier đang đứng: 15–32 con.
- Player tới gần: thức sau 9–12 ms, nhận mục tiêu sau 12–16 ms.
- Đang đuổi mà ra khỏi màn hình: vẫn chạy (đi được 0,86 m trong 30 frame).
- Bỏ mục tiêu khi đang ngoài màn hình: ngủ lại sau 16 ms.
- Bị đánh lúc ngủ: thức sau 2–12 ms và nhận người đánh làm mục tiêu.
- Quái đang chết không ngủ giữa chừng.
- Vật lý mỗi tick (trung vị):
  - Sau sửa: 2,8–4,9 ms (3 lần).
  - Trước sửa: 7,6–14,6 ms (2 lần chạy ngay sau đó, máy đang nóng), các lần trước 5,1–8,9 ms.
  - Ước tính thận trọng: **giảm khoảng 40–60%**.

## 3b. Việc 7: tách map Gió theo tier (05/12/2026, chưa commit)

`levels/zone_1_wind/level_1/level_1.tscn` (một scene cho cả 3 tier) đã xoá, thay bằng 3 scene `ZoneRoot` trong
`levels/zone_1_wind/level_1/tiers/`, giống cách map Lửa làm:

| Scene | Gồm | Sang tier khác |
|---|---|---|
| `wind_environment.tscn` | Ánh sáng, biển mây, đảo nền, lưới an toàn (cả 3 tier dùng chung) | — |
| `tier_1.tscn` | 15 phòng tier 1, vùng bí mật, checkpoint, bùa máu | Đi thuyền: `ZoneSeam` ở bến (z −120,8) → `zone_1_wind.t2.ferry_landing` |
| `tier_2.tscn` | Phòng 10 (thuyền đậu sẵn), 9 phòng tier 2, đấu trường laser + sàn sụp, sân rùa | Sân rùa: seam z −364 → `zone_1_wind.t3.court_arrival` |
| `tier_3.tscn` | Vườn Khỉ, cầu, cảnh hồn 3 boss | Sân rùa: seam z −358 → `zone_1_wind.t2.court_return` |

- **Tải ngầm: đã tắt (chốt 05/12/2026).** Code vẫn còn (`ZoneRoot.prefetch_zones` → `SceneManager.prefetch_zone`,
  `load_threaded_request`) nhưng không tier nào điền `prefetch_zones`, test TC9 bắt nếu ai bật lại.
  - Lý do: khi bật, thoát game (headless, tier 2) bị crash hoặc treo 4/60 lần. Không có symbol debug nên chưa rõ nguyên
    nhân. Tắt đi thì 1/112 lần (một lần segfault khi gọi `clear_prefetched` ngay trước lúc thoát;
    lượt 24 lần cuối với cấu hình đã chốt: 0/24). Map Lửa: 0/24. Lỗi chỉ xảy ra lúc tắt game, không lúc đang chơi.
  - Giá phải trả: qua ranh giới hiện màn tải có hình thay vì chỉ mờ màn. Bật tải ngầm: 1,3–1,7 s; tắt: 1,1–3,7 s
    (đo trên test tuyến, máy dev, tuỳ lượt).
- **Biển của phòng 01:** mặt biển 900 m và vùng chết khi rơi (`Water` dựng lúc `_ready`) trước đây phủ cả map. Tier 2, 3
  có node `Sea` riêng (cùng thông số), ẩn trong `Tier2Zone` / `Tier3Zone` như cũ.
- **Cảnh hồn 3 boss (tier 3):** phòng sói (tier 1) và phòng gấu (tier 2) không còn nằm sẵn trong khu.
  - `RemoteRoomView` (`objects/world/camera_cutscene/remote_room_view/`) tải ngầm phòng khi đủ 3 cờ boss, dựng lúc quay
    và gỡ ngay sau đó.
  - `wolf_backdrop` / `bear_backdrop` thêm những thứ map cũ lọt khung quay: phòng 03 bên cạnh, mặt biển.
  - So ảnh chụp map cũ với bản mới ở các khung 3, 40, 90, 130: giống nhau.
- **Save cũ:** `ZoneData.legacy_redirects` (`ZoneRedirect`) đổi checkpoint lưu ở `level_1.tscn` sang tier chứa id đó.
  `SaveManager.from_dict` gọi `ZoneRegistry.resolve_checkpoint_zone`. Id không có trong danh sách thì về tier 1.
- **Màn tải, menu hồ sơ:** nhận cả 3 scene là "Khu Gió" (`ZoneData.extra_scene_paths`, `owns_scene`).

Kết quả đo:

| | Map cũ | Tách tier |
|---|---|---|
| Vào khu lần đầu (headless, source, 2 lượt) | 6,5–7,0 s | 3,9–4,3 s |
| Nạp lại khu (hồi sinh, headless) | 1,46 s | 0,63–0,76 s |
| Đi thuyền sang tier 2 (headless, không tải ngầm) | — (cùng khu) | 1,31 s |
| Sân rùa sang tier 3 / về tier 2 (headless, không tải ngầm) | — | 2,44 / 1,07 s |
| Frame dài nhất 3 s đầu tier 1 (headless, không tải ngầm) | — | 7,8 ms (0 frame > 50 ms) |

Kiểm tra:
- Test tuyến `tests/levels/wind_map/tier_split/test_tier_route.tscn`, 48 kiểm tra: PASS trên source và trên bản release
  thật.
- `test_tier_split` (336 kiểm tra cấu trúc) PASS.
- Test liên quan PASS, trừ `test_main_menu` UC7: hỏng sẵn trên code gốc (menu chọn sẵn "Tiếp tục").
  `test_resource_lifecycle` TC7 hỏng khi còn tải ngầm, tắt tải ngầm thì PASS (30/30).
- Quét vệt loang: không có cặp mới do tách. 3 cặp mặt đáy tường trong `laser_arena.tscn` (file không sửa) chỉ lộ ra vì map
  cũ không quét tới phòng này.

**Lỗi bản export tìm được khi kiểm (đã sửa):** `@export var x: PackedStringArray = []` làm bản export release mất giá trị
đã lưu trong scene / `.tres` (mảng thành rỗng; editor chạy đúng). Phải viết `= PackedStringArray()`. Tái hiện và kiểm
lại trên bản release thật.

**Lỗi engine (chưa xử lý):** tải bằng `load_threaded_request` một scene có script preload tài nguyên (ví dụ
`wind_shrine_visual.gd`) thì lúc thoát game Godot báo vài chục ObjectDB bị rò. Số này không tăng khi tải nhiều lần. Màn
tải có hình đã dùng cách tải này từ trước. Test TC7 bắt được khi tier 1 còn tải ngầm tier 2.

## 4. Đã thử và loại

- **Tắt bóng phông nền ở Hub** (`temple_backdrop`, 35 mesh): số tam giác giảm từ 0,94–1,09 triệu xuống 0,48–0,63 triệu.
  Loại vì ảnh chụp so sánh cho thấy mất bóng lớn đổ lên biển mây.
- **`load_threaded_request(..., use_sub_threads = true)`**: chậm hơn ở cả 2 lần đo (15,7 / 22,3 s so với 10,6 / 20,3 s).
- **Giật trong trận ở map Lửa** (TowerT3MotherFight, T2DarkForgePack, Room2BossEncounter): lần đo này không còn frame nào
  quá 100 ms. Các lần giật đo trước đó nhiều khả năng là shader dịch lần đầu.

## 5. Việc còn lại

| # | Việc | Độ khó | Hiệu quả |
|---|---|---|---|
| 3 | ~~Quái ngủ khi ra khỏi màn hình~~ (đã làm, `OffscreenSleep`) | Trung bình | Vật lý giảm ~40–60%; không chữa cụm giật |
| — | Tìm nguyên nhân cụm frame 120–150 ms (không do quái, GPU/CPU render đều nhẹ) | Chưa rõ | Chưa rõ |
| 4 | ~~Sàn vỡ chỉ chạy vật lý khi có người bước lên~~ (đã làm) | Dễ | Thấp |
| 5 | ~~Hurtbox, bóng dưới chân: bỏ việc chạy và tạo object mỗi tick~~ (đã làm) | Dễ | Thấp |
| 6 | Boss và quái lớn chỉ tải khi trận bắt đầu | Trung bình–Khó | Trung bình (~2 s tải) |
| 7 | ~~Chia map Gió theo tier, tải tier sau khi tới gần~~ (đã làm 05/12, mục 3b) | Khó | Vào khu 6,5–7,0 → 3,9–4,3 s |
| 8 | Gộp bản sao warmup trùng shader (1.800 có thể còn vài trăm) | Khó, cần kiểm API | Cao cho lần đầu và web |

## 6. Cách đo

- Script đo chạy bằng `godot --path . -s <probe.gd>`, đặt `APPDATA` riêng để không đụng save và shader cache thật.
- Đường dẫn exe có dấu tiếng Việt thì tạo hardlink sang đường dẫn ASCII.
- Script `-s` không được dùng `class_name` của game (biên dịch trước autoload); gọi autoload qua `root.get_node()`.
- Đo GPU/CPU render bằng `RenderingServer.viewport_set_measure_render_time` và `viewport_get_measured_render_time_*`.
- Dòng thời gian đổi khu: nối vào signal `progress` của node `ShaderWarmup` để lấy thời điểm từng lô.
- Chi phí từng file: duyệt `ResourceLoader.get_dependencies` đệ quy, tải từ lá lên gốc, đo từng `ResourceLoader.load`.
- So trước/sau: `git stash` các file đã sửa, đo, rồi `git stash pop` (editor phải đóng).
