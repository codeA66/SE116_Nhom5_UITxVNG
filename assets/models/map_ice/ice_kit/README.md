# Bộ model map Băng (zone 2) — ice_kit v1

Tier 1 kiểu Hades: mỗi phòng là một đảo băng riêng giữa biển, đi thuyền giữa các đảo.
Làm theo `docs/art_style_guide.md`: low-poly, vertex color, không texture, pivot ở đáy giữa, scale / rotation đã apply.

- Nguồn Blender (ngoài project): `D:/SE116/blend_sources/ice_kit/ice_kit_v1.blend`
  - `build_ice_kit_v1.py`: thân đảo, viền, sàn, bến
  - `build_ice_depth.py`: module chiều sâu
  - `build_ice_props.py`: phà, cột gọi phà, biển chỉ nhánh, chắn bến, rào trận, cổng tier 2
  - `recolor_reuse.py`: đồ cũ map Lửa / Gió đổi màu (bản sao, không sửa file gốc)
- Vật liệu: `Ice_VertexColor`, `Ice_VertexColor_Emission`. `../ice_import.gd` thay vật liệu sau import (đã gán trong file `.import`).
- Collider: đặt hình cơ bản trong Godot. Riêng `ice_lantern_post` giữ collider `-colonly` có sẵn từ wind_kit.

## Mốc độ cao (theo trục Y của Godot)

Đáy module y = 0, mặt nước y = 1, mặt đảo (chỗ đi lại) y = 3. Lưới 2 m / 4 m.

## Cỡ đảo đã chốt

| Phòng | Cạnh | Ghép từ |
|---|---|---|
| Phòng đấu thường | 32 m (8 × 8 ô) | sàn `ice_arena_floor_16m`, nước `shallow_ring_32m` |
| Phòng nhỏ | 24 m (6 × 6 ô) | sàn `ice_arena_floor_12m`, nước `shallow_ring_24m` |
| Hub, đảo thưởng | 16 m (4 × 4 ô) | gờ `snow_bank_*`, nước `shallow_ring_16m` |

## Danh sách (56 model)

| Nhóm | Model |
|---|---|
| Thân đảo | `ice_floe_center_4m`, `ice_floe_edge_4m`, `ice_floe_corner_out_4m`, `ice_floe_corner_out_8m` (cung bán kính 7,4 m) |
| Viền | `ice_rim_4m`, `ice_rim_2m`, `ice_rim_end` (viền băng cao 1,2 m, phòng đấu); `snow_bank_4m`, `snow_bank_2m` (Hub) |
| Sàn | `ice_floor_dark_4m`, `ice_arena_floor_12m`, `ice_arena_floor_16m` |
| Bến | `dock_pier_4m`, `dock_pier_end` |
| Đồ cũ đổi màu | `ice_campfire` (con `Flame`), `ice_torch_standing` (con `Flame`), `ice_lantern_post` (con `Lantern_Swing`) |
| Mốc cửa ra | `ice_beacon_cairn` (con `Crystal`, vật liệu phát sáng). Đặt 2 cái hai bên khe cửa ra. |
| Chiều sâu | `ice_cliff_chunk_a/b` (ôm chân đảo, mặt trước +Z quay ra biển), `ice_spike_sea_l/m`, `ice_floe_small`, `snow_pine_l/s`, `shallow_ring_32m/24m/16m` |

| Núi leo được | `mtn_cliff_4m`, `mtn_cliff_4m_b` (vách thẳng 4 m, cao 2,5 m), `mtn_cliff_corner_out` (góc lồi ô 4 × 4), `mtn_cliff_corner_in` (góc lõm ô 4 × 4), `mtn_cave_entrance` (vách 4 m có cửa hang), `mtn_ramp_9m` (dốc lên 1 tầng, rộng 3,6 m), `mtn_rock_l/m/s`, `mtn_peak_l/m/s` (đỉnh phông 17 / 12 / 8,5 m, không đi lên), `mtn_backdrop_l` (khối núi nền liền 48 × 34 m, cao tới y 20, gốc = tâm đảo 40 m, xuất từ `mountain_pv`; chỉ để nhìn), `mtn_island_i4` (núi liền của I4, sinh bằng script: bậc 5,5 / 8 / 10,5 m + 2 dốc đi được khớp khuôn kit, đá dâng lên đỉnh 20 m sau cửa hang; gốc = tâm đảo) |
| Đạo cụ tier 1 | `ice_ferry` (thuyền gỗ đóng băng có buồm, 2,3 × 5 m, hai mũi giống nhau, khớp collider `sky_ferry`; con `Crystal` = đèn hai mũi + đỉnh cột buồm), `ice_ferry_post` (cột gọi phà, con `Crystal`), `ice_signpost` (biển 2 nhánh: trái viền băng = đường chính, phải tinh thể = đường lấy chìa), `ice_dock_blocker` (chắn bến khoá rộng 4 m, con `Seal` = dấu khoá, ẩn khi có chìa), `ice_combat_barrier_4m` (rào gai băng 4 m, cao 2,2 m, code dâng lên khi khoá phòng), `ice_tier2_gate` (cổng 6 m, con `Portal` tối, chưa sáng vì tier 2 sắp có), `ice_key_dais` (bệ tinh thể chìa đảo I5, Ø 4 m cao 0,5 m; con `Crystal` cao 1,8 m) |
| Gờ tuyết bo góc | `snow_bank_dock_mouth` (hai góc cong ở miệng bến), `snow_bank_arc_3m` / `snow_bank_arc_3m_thin` (cung 90° bán kính 3,35, đồng tâm ô sàn góc; dày 1,1 / 0,66), `snow_bank_corner_1m_thin` (góc bo 1 m tầng núi), `snow_bank_corner_pier` (góc nối lan can cầu tàu với tấm chắn), `snow_bank_t2_edge` (mép đông tầng 2 I2, riêng chỗ đó), `snow_bank_end_cap_thin` (đầu gờ mỏng bo tròn). Pivot cung = tâm cung, cung nằm ở góc phần tư (+x, +z) Godot |

Mọi model dưới 200 tam giác (riêng `shallow_ring_*` 192).

## Ghép núi leo được

- Nguồn: `build_ice_mountain.py`. Một tầng sườn cao **2,5 m**, lưới 4 m. Hai đầu mỗi đoạn vách giống nhau nên nối khít.
- Mặt trên tầng: `ice_floe_center_4m` đặt ở y = (mặt tầng − 3). Lan can mép tầng: `ice_rim_2m`, chừa đầu dốc.
- Vách đặt tại mép trước ô (mặt +Z quay ra ngoài). Góc xoay quanh trục Y: góc phải trước 0°, góc trái trước −90°, vách trái −90°, vách phải +90°.
- `mtn_ramp_9m`: pivot ở chân dốc, dốc đi lên theo −Z (vào trong núi), đỉnh dốc chạm mép tầng.
- `mtn_cliff_corner_in`: tầng nằm bên trái và phía sau ô, đất ở trước-phải. Nối vách trái (xoay +90°) với vách sau (0°).

## Va chạm (đặt trong phòng, theo cách các phòng map Lửa đang làm: StaticBody3D + BoxShape3D)

Model không mang collider. Khi dựng phòng, đặt hộp theo bảng (toạ độ Godot, gốc = pivot module, y lên, mặt trước +Z).
Luật xây map mục 4.5: hình phải khớp va chạm, kiểm bằng cách cho player đi thử, không chỉ đọc số.

| Module | Hộp va chạm |
|---|---|
| Một tầng sườn (vách + ô mặt tầng) | 1 hộp cho cả tầng: đỉnh ở mặt tầng, mép trước trùng mép vách (z = 0 của vách), không lấy phần chân loe |
| `mtn_cliff_corner_out` / `_in` | gộp vào hộp tầng; phần cung: 2–3 hộp nhỏ xoay theo cung, hoặc bậc vuông lùi 0,4 m sau mép cung |
| `mtn_ramp_9m` | hộp 3,6 × 0,3 × 9,34, xoay quanh trục X **+15,52°** (atan 2,5/9), tâm (0; 1,135; −4,54). Mặt trên trùng mặt dốc: đã đo bằng tia ở 24 điểm, lệch 0,000 m |
| `mtn_cave_entrance` | như vách thường (hang chưa đi vào được) |
| `mtn_rock_*` | trụ CylinderShape3D bán kính ≈ 0,8 × r tảng, cao bằng tảng |
| `mtn_peak_*` | không cần nếu nằm ngoài vùng đi được; sát vùng đi được thì 1 hộp chặn ở chân |

## Bảng màu

| Vai trò | Màu |
|---|---|
| Tuyết | `#C9D3DC` / `#BCC7D1` / `#A3B1BE` |
| Băng sáng / băng / băng tối | `#6FA3BF` / `#3E6E8C` / `#24435A` |
| Băng ánh sáng, tinh thể | `#9FD4EA` |
| Sàn đấu | `#2B4C63` / `#325872`, vết nứt `#3D6884` |
| Đá | `#4E5258` / `#3A3D42` |
| Gỗ | `#4A3A2E` / `#5C4836` / `#3A2D24` |
| Lá thông | `#2E4A44` / `#233A36` |
| Nước nông trong / ngoài | `#2F7F8E` / `#1E5A6E` |
| Lửa | `#FFC24A`, than `#FF7A1A` |

## Chưa chắc

- `Crystal` hiện luôn sáng (vật liệu phát sáng chung). Muốn "tối khi chưa xong phòng, sáng khi xong" thì code đổi `emission_energy` hoặc đổi vật liệu của node này.
- Vòng `shallow_ring_*` nằm ở y = 1,01–1,02, ngay trên mặt nước; nếu shader `Water` có sóng cao hơn thì cần nâng lên.
