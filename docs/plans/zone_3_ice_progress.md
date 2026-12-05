# Tiến trình Map Băng (`levels/zone_3_ice/`) — Gói 4

## 1. Thông tin & Quy ước đã chốt

- **Hướng thiết kế:** Gói 4 (**Pháo Đài + Hồ Băng**), 3 tier tách scene (`tier_1`, `tier_2`, `tier_3`), thuần mechanic, **không NPC/cốt truyện**, **không giải đố nhiều bước**.
- **Ràng buộc lối chơi:**
  - Không nhảy, không hố rơi, Dash chỉ để né trong combat (theo `docs/map_building_rules.md`).
  - Mặt Băng Trơn (`IceSurface`) và Tuyết Sâu (`DeepSnow`) **chỉ ảnh hưởng Player**, không ảnh hưởng quái.
  - Kỹ năng Băng, Fusion Băng và **Boss Tier 3** do thành viên khác thực hiện; phía mình chỉ chuẩn bị phòng sân Boss ở Tier 3 và các interface public/hook môi trường (`shatter()`, `trigger_crack()`, `refreeze()`, `set_phase()`, signal) để cắm vào sau.
- **Quy trình làm việc:** Luôn viết **use case → test case → unit test (TDD)** chạy FAIL trước khi viết code triển khai cho tới khi PASS hết; trước khi dựng phòng phải xong mechanic lõi + unit test, sau khi dựng map phải quét chống loang (0 cặp), test tự đi hết tuyến, test bản export release và để người dùng chơi thử toàn bộ.

---

## 2. Trạng thái 4 Chặng

### Chặng 1 — Bộ 5 Mechanic Môi trường + Unit Test TDD (`objects/ice_puzzle/`, `tests/ice/`)
- [x] **Cơ sở quản lý chồng vùng:** `SurfaceMovementStack` (`objects/ice_puzzle/_base/surface_movement_stack.gd`) + `PlayerSurfaceZone` (`objects/ice_puzzle/_base/player_surface_zone.gd`)
- [x] **Băng Trơn (`IceSurface`):** `objects/ice_puzzle/ice_surface/`
- [x] **Tuyết Sâu (`DeepSnow`):** `objects/ice_puzzle/deep_snow/`
- [x] **Cột Băng Giòn (`IcePillar`):** `objects/ice_puzzle/ice_pillar/`
- [x] **Bão Tuyết Chu Kỳ (`BlizzardZone`):** `objects/ice_puzzle/blizzard_zone/`
- [x] **Sàn Băng Nứt → Nước Lạnh Nông (`CrackingIce`):** `objects/ice_puzzle/cracking_ice/`
- [x] **Unit test TDD (PASS 100% trên Godot 4.7.2 headless):**
  - `tests/ice/sandbox/ice_sandbox.tscn`
  - `tests/ice/surface_movement/test_surface_movement.tscn` (`RESULT fails=0`, `EXIT=0`)
  - `tests/ice/ice_pillar/test_ice_pillar.tscn` (`RESULT fails=0`, `EXIT=0`)
  - `tests/ice/blizzard_zone/test_blizzard_zone.tscn` (`RESULT fails=0`, `EXIT=0`)
  - `tests/ice/cracking_ice/test_cracking_ice.tscn` (`RESULT fails=0`, `EXIT=0`)

### Chặng 2 — Quái Băng & Hook Kỹ Năng (`entities/enemies/ice/`, `tests/ice/`)
- [x] Thiết kế & viết unit test TDD trước khi code cho 3 loại quái thường (FSM node):
  - [x] **Ice Charger** (`entities/enemies/ice/ice_charger/`): lao trượt thẳng, đâm trúng `IcePillar` (vỡ ngay lập tức) hoặc tường thì chuyển `Stunned`.
  - [x] **Frost Caster** (`entities/enemies/ice/frost_caster/`): dò đường ngắm, bắn `IceBolt` từ `ObjectPool`, sinh mảng `IceSurface` tạm tự thu hồi.
  - [x] **Snow Stalker** (`entities/enemies/ice/snow_stalker/`): nghe `DeepSnow` (layer 11 `1024`) bằng signal để tăng tốc trong tuyết sâu.
- [x] Chạy PASS 100% 3 bộ test quái + test hồi quy bề mặt trên Godot 4.7.2 headless (`tests/ice/enemies/`).
- [ ] Kiểm tra hook/cơ chế khóa 1 chạm để gắn kỹ năng Băng (khi thành viên khác hoàn thiện).

### Chặng 3 — Dựng 3 Tier (`levels/zone_3_ice/`, 29 phòng: 9/10/10) + 4 Hazard mới (`objects/ice_hazards/`) & Kit Model (`assets/models/map_ice/`)
- [x] Chuẩn bị spec & dựng trọn bộ kit 30 model `assets/models/map_ice/fortress_kit/` qua Blender MCP (5 nhóm × 6 model, bám lưới 2 m, `y = 0` tại mặt sàn đi được, vertex color tông sáng tuyết đo luminance thực tế `0.364` ở sàn và `0.114` ở tường, unit test TDD `tests/kits/map_ice/test_ice_kit.tscn` PASS `fails=0`), đã tích hợp vào `levels/zone_3_ice/_shared/modules/`, `ice_floor_mat.tres`, `ice_wall_mat.tres`, `IcePillar` và `WarmBrazier`.
- [x] **4 Cơ chế Hazard mới + Unit Test TDD (`objects/ice_hazards/`, `tests/ice_hazards/`):**
  - `FallingIcicle` (`objects/ice_hazards/falling_icicle/`): mặc định chế độ kích hoạt theo rung chấn (`TriggerMode.TREMOR`), kết nối toàn map qua `IceTremorBus` (`objects/ice_hazards/_base/ice_tremor_bus.gd`) và `IcicleTremorController` (`objects/ice_hazards/icicle_tremor_controller/`, dùng `ObjectPool` gắn ở cả 3 tier), kích hoạt khi `IcePillar.shatter()` hoặc `IceCharger.notify_crashed()`, có cooldown chống spam và không gây rung chấn dây chuyền.
  - `IceChute` (`objects/ice_hazards/ice_chute/`): dốc/luồng băng đẩy trượt một chiều và giảm ma sát hãm.
  - `WarmBrazier` (`objects/ice_hazards/warm_brazier/`): lò lửa ấm (`WarmZone`) chặn lạnh của `ColdZone` xung quanh.
  - `GroundIceWave` (`objects/ice_hazards/ground_ice_wave/`): sóng băng quét mặt sàn gây sát thương và để lại mảng `IceSurface` tạm tự tan.
  - Unit test TDD: `tests/ice_hazards/test_ice_hazards.tscn` (`RESULT fails=0`, `EXIT=0`).
- [x] **Bộ kit kiến trúc & hành lang dùng chung (`levels/zone_3_ice/_shared/`, `levels/zone_3_ice/_connectors/`):**
  - `_shared/materials/` (5 material `.tres`), `_shared/modules/` (6 module: trụ pháo đài, cổng vòm, dốc bậc thang, cột đèn, cụm pha lê, nền hồ băng `560×560`), `ice_lighting.tscn`.
  - `_connectors/bridges/` (5 cầu/hành lang: `ice_bridge_16m`, `ice_bridge_24m`, `ice_corridor_turn_l`, `ice_stair_bridge_12m`, `ice_chute_bridge_16m`) & `_connectors/fillers/` (4 phòng filler + rương Soul Jade `ice_soul_jade_chest.tscn` kèm `chest_currency_reward.gd`); mọi thư mục đều `<= 6` mục con.
- [x] Dựng & mở rộng **Tier 1 (`tier_1/`)** — bố cục pháo đài tách cụm trên mặt hồ băng (`173 × 140 m`, 3 cao độ `y = 0 / +2 / +4 m` nối bằng cầu bậc 12 m và cầu trượt 16 m, tách `rooms/wing_a/` & `rooms/wing_b/` `<= 5` mục/thư mục) — **9 phòng** (`room_01_hub` → `room_09_chute_loop`), 3 checkpoint, 9 encounter / 28 quái (gồm `SnowStalker` + `DeepSnow` ở 2 nhánh phụ tùy chọn có rương Soul Jade `30` & `40`), cổng `GateTier1Exit` → `PortalToTier2`.
- [x] Dựng **Tier 2 (`tier_2/`)** khối tạm tối ưu — **10 phòng**, mỗi phòng 1 cơ chế riêng (`room_01_hub` → `room_10_chute_loop`, thêm `BlizzardZone`, `DeepSnow`, `WarmBrazier` + `ColdZone`), 4 checkpoint, 6 encounter, cổng `GateTier2Exit` → `PortalToTier3`. *(Chờ người dùng chơi thử duyệt Tier 1 trước khi mở rộng theo bộ `_connectors/`).*
- [x] Dựng **Tier 3 (`tier_3/`)** khối tạm tối ưu — **10 phòng** (`room_01_hub` → `room_10_boss_arena`, kết hợp `CrackingIce`, `GroundIceWave`, `FallingIcicle`, `WarmBrazier`, `IceChute`, sân `BossArena` có `BossSpawn`), 3 checkpoint, 6 encounter, cổng `GateBossEntry`. *(Chờ người dùng chơi thử duyệt Tier 1 trước khi mở rộng theo bộ `_connectors/`).*
- [x] Quét chống vệt loang (z-fighting) toàn bộ 3 tier tới **0 cặp** (`tests/levels/zone_3_ice/test_z_fighting.tscn`: Tier 1 `975` mesh, Tier 2 `147` mesh, Tier 3 `148` mesh → `vi phạm=0`, `RESULT fails=0`, `EXIT=0`). *(Chụp ảnh camera game ở bước thay model thật).*
- [x] Viết & chạy test tự đi hết tuyến qua cả 3 tier (29 phòng, đủ mọi checkpoint & encounter) dùng save riêng (`tests/levels/zone_3_ice/test_walkthrough.tscn`, `RESULT fails=0`, `EXIT=0`).

### Chặng 4 — Cân Bằng, Kiểm Tra Bản Export Release & Nghiệm Thu
- [ ] Cân bằng thông số `@export` & kiểm tra đọc địa hình / combat từ góc camera `38 m`.
- [ ] Kiểm tra tuân thủ `docs/export_release_rules.md` và test chạy đi hết map trên bản **export release thật**.
- [ ] Người dùng chơi thử toàn bộ map từ đầu đến cuối và xác nhận đạt.

---

## 3. Nhật ký cập nhật

- **2026-12-01:**
  - Chốt plan Map Băng Gói 4; hoàn tất **Chặng 1** (5 mechanic môi trường + `SurfaceMovementStack` + 4 bộ unit test TDD PASS 100% trên Godot 4.7.2 headless). Bỏ phần làm Boss Tier 3 khỏi phạm vi (thành viên khác làm; Chặng 3 chỉ dựng sẵn phòng sân Boss và hook môi trường).
  - Hoàn tất **Chặng 2** (3 quái Băng: `IceCharger`, `FrostCaster`, `SnowStalker` + bộ resource `.tres` + 3 bộ unit test TDD và test hồi quy `DeepSnow` PASS 100% trên Godot 4.7.2 headless).
  - Bổ sung giảm tốc & quãng roll cho Player trong `DeepSnow` (`roll_speed_scale = 0.45`, test PASS 100%, quãng roll giảm từ 3.56 m xuống 1.60 m).
  - Mở rộng Map Băng lên **29 phòng (9/10/10 mỗi Tier)** với mỗi phòng 1 cơ chế đặc biệt riêng + **4 cơ chế hazard mới (`objects/ice_hazards/`)** và unit test TDD `test_ice_hazards.tscn` PASS (`RESULT fails=0`, `EXIT=0`).
  - Hoàn tất **Chặng 3 (bản khối tạm tối ưu 29 phòng)**: dựng đủ `tier_1` (9 phòng), `tier_2` (10 phòng), `tier_3` (10 phòng) tổ chức theo `wing_a/` và `wing_b/` (mọi thư mục `<= 5` mục con); quét chống loang `test_z_fighting.tscn` đạt **0 cặp** ở cả 3 tier; test tự đi hết tuyến `test_walkthrough.tscn` PASS 100% (`RESULT fails=0`, `EXIT=0`).
- **2026-12-02:**
  - Bổ sung chênh lệch độ cao và bộ chi tiết kiến trúc dùng chung (`levels/zone_3_ice/_shared/{materials/,modules/}`), làm giàu chi tiết và cao độ cho **Tier 1**.
  - Chuyển `FallingIcicle` sang mặc định kích hoạt theo rung chấn toàn map (`IceTremorBus` + `IcicleTremorController` dùng `ObjectPool` gắn trên cả 3 tier) khi vỡ `IcePillar` hoặc `IceCharger` đâm tường/cột; bổ sung unit test TDD (`test_ice_hazards.tscn` PASS `RESULT fails=0`, cùng `test_ice_pillar.tscn` và `test_ice_charger.tscn` PASS).
  - Xây dựng bộ cầu, hành lang & phòng filler dùng chung (`levels/zone_3_ice/_connectors/{bridges/,fillers/}` và `ice_soul_jade_chest.tscn`), mở rộng **Tier 1** thành pháo đài tách cụm `173 × 140 m` (3 cao độ `0 / +2 / +4 m`, 9 encounter / 28 quái, 2 nhánh phụ tùy chọn có `SnowStalker` + rương Soul Jade); chạy lại `test_z_fighting.tscn` (Tier 1 `975` mesh → `0` vi phạm) và `test_walkthrough.tscn` đều PASS (`RESULT fails=0`, `EXIT=0`). Tier 2 & Tier 3 chờ người dùng chơi thử duyệt Tier 1 trước khi mở rộng tương tự.
  - Dựng trọn bộ kit 30 model Map Băng (`assets/models/map_ice/fortress_kit/`) tông sáng tuyết qua Blender MCP (`.blend` nguồn lưu tại `C:\Users\thinh\Desktop\DoAn\VNG\DoAnVNG\IceMap\`), bổ sung shader procedural world-space (`assets/shaders/ice/ice_fortress_floor.gdshader`, `ice_fortress_wall.gdshader`) cho toàn bộ 29 phòng và nâng chi tiết 3D cho 12 model `ground/` & `walls/`; đo luminance thực tế tại góc camera 38 m (`stone_floor = 0.386`, `wall = 0.140`, `tier1_hub_walkway = 0.580`, `tier1_hub_wall = 0.142`), tích hợp vào `levels/zone_3_ice/_shared/`, `IcePillar`, `WarmBrazier`; chạy `test_ice_kit.tscn`, `test_z_fighting.tscn` (0 cặp ở cả 3 tier), `test_walkthrough.tscn`, `test_ice_pillar.tscn`, `test_ice_hazards.tscn` đều PASS `fails=0`.
- **2026-12-04:**
  - Kéo `origin/main` (gộp đổi tên `zone_3_ice` + Tier 1 của nhóm); đẩy pháo đài `tier_1_fortress` lên thành `levels/zone_3_ice/tier_3/` (`GateTier3Exit` → `PortalTier3Exit` chờ nối phòng boss), xóa 2 tier cũ (`tier_2`, `tier_3` khối tạm), cập nhật tham chiếu vật liệu/scene/test sang `tier_3/`.
