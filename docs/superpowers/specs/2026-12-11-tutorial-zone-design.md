# Thiết kế: Khu Tutorial (trước Hub)

Ngày: 11/12/2026. Trạng thái: **bản nháp, chờ duyệt**. Viết ở thư mục nháp vì quy tắc dự án cấm tạo file trong
project khi chưa được đồng ý; duyệt xong sẽ chuyển vào `docs/superpowers/specs/2026-12-11-tutorial-zone-design.md`.

## 1. Mục đích

Nhóm dừng việc đổi hình ảnh map Gió. Tận dụng các model đã làm lại cho map Gió để dựng một khu tutorial riêng,
**người chưa từng chơi thể loại này cũng hiểu và chơi được**. Người chơi học: di chuyển, lướt (để né đòn), kiếm,
cung, và hiểu máu, năng lượng, checkpoint.

## 2. Mục tiêu / không làm / thất bại nếu

**Mục tiêu**
- Hồ sơ mới vào khu này trước, học xong sang Hub. Có nút bỏ qua.
- Mỗi chặng dạy **một** thao tác; làm đúng thì cổng đá chìm xuống. Khoảng 3–5 phút.
- Học xong **giữ luôn kiếm và cung** (đã chốt: tặng luôn).

**Không làm**
- Không dạy bùa, túi đồ, Ngọc Hồn, kỹ năng nguyên tố (đã có bài hướng dẫn tự bật khi nhận lần đầu).
- Không sửa Hub, không sửa phòng map Gió (trừ khi nhóm yêu cầu, xem mục 7).
- Không làm phần intro bằng tranh (thuộc `docs/plans/intro_plan.md`, chờ nhóm duyệt).

**Thất bại nếu** (dù chạy đúng)
- Người mới phải đọc bảng chữ dài mới biết làm gì, hoặc bị kẹt không biết đi đâu.
- Người mới chết / mất máu ở chặng chưa dạy né.
- Nhìn rẻ, lệch phong cách với map Gió.

## 3. Nguyên tắc (từ nghiên cứu Mario 1-1, Kirby, Dark Souls, Zelda BotW, Portal)

1. Mỗi chặng một thao tác, học bằng làm, không bảng chữ dài.
2. Phím hiện **ngay tại chỗ** (phiến đá có hình phím cạnh chỗ cần dùng) + gợi ý góc màn hình có sẵn chờ người chơi
   làm đúng mới tắt; đứng yên ~5 giây thì gợi ý nháy lại.
3. An toàn trước: chặng 1–3 không mất máu.
4. Giải thích đúng lúc: thanh máu khi bị đánh trúng lần đầu, thanh năng lượng khi bắn hết ô lần đầu, kèm mũi tên
   sáng chỉ vào thanh trên HUD.
5. Học riêng rồi mới gộp (chặng cuối).
6. Ngắn, có nút bỏ qua.
7. Đúng với điều khiển cảm ứng (game có bản cảm ứng): gợi ý hiện nút cảm ứng thay cho phím.

## 4. Các chặng (đã chốt với người dùng)

| # | Chặng | Người chơi làm | Mở cổng khi | Ghi chú |
|---|---|---|---|---|
| 1 | Đi lại | Đi theo lối có đèn | Tới cổng | Bài `tut_movement` có sẵn |
| 2 | Kiếm | Nhặt kiếm, chém bù nhìn gỗ (không đánh trả) | Chém trúng 3 lần (đủ 1 combo) | `tut_sword`, `wooden_training_dummy` |
| 3 | Lướt né | Tượng đá cuối hành lang bắn tia có đường cảnh báo; lướt né | Né thành công 2 lần | Trúng tia **không mất máu**, chỉ bị đẩy lùi; né được → Foxy chớp sáng + chữ "Né được!" |
| 4 | Quái đầu tiên | 1 quái chậm, đi thẳng, vung đòn báo trước rõ | Hạ quái | Lần đầu nó vung đòn: gợi ý lướt hiện lại. Lần đầu bị trúng: mũi tên chỉ thanh máu + 1 câu |
| 5 | Cung | Nhặt cung, bắn bia bên kia khe | Bắn trúng bia | Bắn hết ô năng lượng: mũi tên chỉ thanh năng lượng + "Chém trúng địch để nạp lại"; bù nhìn ngay cạnh để nạp |
| 6 | Checkpoint + trận gộp | Chạm checkpoint (hồi máu, lưu), rồi đánh 2 quái yếu | Hạ cả 2 | Thua → quay lại checkpoint ngay trước trận. Thắng → cổng cuối sang Hub |

Lối đi một chiều:
```
 [1 Đi lại] → [2 Kiếm] → [3 Lướt né] → [4 Quái đầu]
                                            ↓
            Hub ← [6 Checkpoint + trận] ← [5 Cung]
```

## 5. Cách làm

### Các cách đã cân nhắc
- **A. Khu riêng (đã chọn).** Màn mới `levels/tutorial/tutorial.tscn`. Tách khỏi Hub và map Gió, nhẹ, dễ sửa/bỏ.
  Đổi lại thêm một lần chuyển màn (mờ đen) trước Hub.
- B. Gắn vào Hub: không chuyển màn nhưng Hub là màn chung, vướng kế hoạch intro (cảnh nhặt đèn chân cầu thang) và làm
  Hub nặng cho mọi lần vào. Loại.
- C. Dùng lại phòng map Gió tier 1: tier 1 là màn chơi thật có cổng thử thách và test gameplay. Loại.

### Đã chốt
- Khu riêng, trước Hub; tặng luôn kiếm và cung.
- Dựng bằng bộ kit `wind_palace_v1` + các model đã làm lại (cổng đá, tường thấp, cầu thang, chiếu nghỉ, cột, cột gãy,
  đèn đứng, đá và cỏ rìa) và ánh sáng mức "C" (sáng vừa) đã duyệt ở cửa sổ xem.

### Dùng lại (có sẵn trong game)
- `ZoneRoot` (gốc khu, điểm xuất hiện `start`), `AreaTitleTrigger` (tên khu).
- `StoneGate` (cổng chìm; nguồn mở qua `sources`), model cổng đá mới làm hình cho nó.
- `TutorialTrigger`, `TutorialData` (gợi ý chờ thao tác: `wait_for_action`, `completion_state`,
  `complete_on_bow_shot`), `TutorialPopup`, `TutorialModal`.
- `wooden_training_dummy` (chém trúng +1 ô năng lượng, không đánh trả).
- `laser_statue` (đường cảnh báo → khóa → bắn; `LaserStatueData` có `damage`, `knockback`, nhịp `aim_time`,
  `lock_time`, `cooldown_time`).
- `WeaponPickup` (nhặt kiếm `resources/combat/weapons/sword.tres`, cung `bow.tres`).
- `checkpoint.tscn` + bài `tut_checkpoint`.
- Lướt đã có miễn sát thương trong lúc lướt (`player.gd` `start_dash` → `_hurtbox.set_invincible`).

### Mới
1. `levels/tutorial/tutorial.tscn` + `ZoneData` `resources/world/zones/tutorial.tres` (đăng ký vào `zone_registry`).
2. Script điều phối chặng (`TutorialCourse`): theo dõi điều kiện từng chặng (số nhát chém trúng bù nhìn, số lần né,
   quái chết, bia trúng) và mở cổng tương ứng.
3. Bài hướng dẫn mới (`.tres`, thêm vào `catalog.tres`): **né đòn**, **máu**, **năng lượng**.
4. Mũi tên/ô sáng chỉ vào thanh máu và thanh năng lượng trên HUD (thành phần UI nhỏ, gọi được từ script chặng).
5. Tượng tia ở chặng 3 không gây mất máu: một `LaserStatueData` riêng với `damage = 0` (giữ đẩy lùi). Cần kiểm
   damage 0 có còn kích hoạt "bị trúng" / đẩy lùi không (xem mục 6).
6. Phát hiện "né thành công": lướt trong lúc đầu tia đi qua vị trí người chơi.
7. Bia bắn cung (vật bị mũi tên trúng thì báo).
8. Luồng vào game: hồ sơ mới chưa có checkpoint và chưa có cờ `tutorial.done` → vào khu tutorial thay vì Hub
   (`SceneManager.go_to_last_checkpoint`, nhánh không có checkpoint). Học xong hoặc bỏ qua: đặt cờ `tutorial.done`,
   chuyển sang Hub ở `start`.
9. Nút bỏ qua: hiện lúc vào khu (giữ phím để bỏ qua, tránh bấm nhầm). Bỏ qua vẫn **tặng kiếm và cung** và lưu như
   khi học xong (xem "Lưu tiến trình và khi chết").
10. Khi tặng kiếm/cung: đặt luôn cờ `level_1.sword` và `level_1.bow` để chỗ nhặt trong map Gió (phòng 1 và phòng 10,
    `persistent_id` đã có sẵn) tự biến mất, không cần sửa file phòng.
12. Máu không xuống dưới 1 ô ở chặng 1–5 (cờ / vùng do `TutorialCourse` bật, không đổi `HealthComponent` cho toàn
    game nếu tránh được).
11. Copy các GLB đã làm lại từ thư mục nháp vào `assets/models/tutorial/` (+ `.import`), dùng chung vật liệu vertex
    color của kit.

### Lưu tiến trình và khi chết (quyết định của Claude, chờ người dùng xem)
Hiện trạng code: file lưu chỉ ghi khi chạm checkpoint (`GameState.commit_progress` / `progress_committed`);
`set_flag` và `add_weapon` chỉ nằm trong bộ nhớ; chết thì quay về bản lưu gần nhất; `go_to_last_checkpoint` ưu tiên
checkpoint đã lưu trước mọi thứ khác.

- **Ra khỏi khu (học xong hoặc bỏ qua):** tặng vũ khí bằng `GameState.grant_weapon_permanent`, đặt cờ
  `tutorial.done`, `level_1.sword`, `level_1.bow`, đặt checkpoint lưu về Hub `start` (`set_checkpoint`) rồi
  `commit_progress()` ngay, sau đó mới chuyển sang Hub. Như vậy chết ở Hub / map Gió hay bấm "Tiếp tục" không bao giờ
  đưa người chơi về lại khu tutorial, và thoát game ngay sau đó cũng không mất vũ khí.
- **Checkpoint chặng 6 chỉ là điểm hồi sinh trong khu**, không ghi file lưu (biến thể checkpoint không gọi lưu, hoặc
  hồi sinh tại chỗ do `TutorialCourse` tự lo). Lý do: tránh checkpoint trong khu trở thành checkpoint của hồ sơ.
- **Chặng 1–5 không thể chết:** trong khu, máu không xuống dưới 1 ô trước chặng 6 (người chơi vẫn thấy mất máu và
  được giải thích thanh máu). Hợp nguyên tắc "an toàn trước" và tránh phải lưu trạng thái cổng qua lần tải lại.
- **Chết ở chặng 6:** hồi sinh ngay tại checkpoint chặng 6, hồi đầy máu, 2 quái đặt lại; các cổng trước vẫn mở và vũ
  khí vẫn còn (xử lý trong khu, không tải lại màn).
- **Kiếm, cung nhặt trong khu** dùng `grant_weapon_permanent` ngay lúc nhặt (không phải `add_weapon`), để thoát game
  giữa chừng thì lần sau vào lại khu vẫn ổn (khu tự bỏ qua bước nhặt nếu đã có).
- **Luồng hồ sơ mới viết thành một chuỗi có thứ tự** (hiện chỉ có: khu tutorial → Hub), để sau này nhóm thêm tranh
  intro vào đầu chuỗi mà không phải viết lại. Thứ tự intro → tutorial → Hub vẫn cần nhóm thống nhất.

## 6. Rủi ro / cần kiểm khi làm
- **Map Gió khi đã có vũ khí:** phòng 1 (cổng kiếm) và phòng 10 (cung) có thể có logic phụ thuộc việc nhặt (cổng mở
  sau khi nhặt, đèn `SwordGlow`/`BowGlow` sáng không có gì). Phải đọc kỹ trước khi đặt cờ; nếu có cổng phụ thuộc thì
  báo nhóm (sửa phòng là việc của người làm map Gió).
- **Test có sẵn** đang giả định người chơi chưa có vũ khí: `tests/levels/wind_map/wind_trial/test_wind_trial.gd`,
  `tests/levels/hub/test_hub.gd`. Chỉ chạy khi người dùng đồng ý.
- **Kế hoạch intro** (`docs/plans/intro_plan.md`) giả định hồ sơ mới vào Hub ở chân cầu thang. Thứ tự đề xuất:
  tranh intro → khu tutorial → Hub. Cần nhóm thống nhất.
- **Gợi ý trên cảm ứng:** kiểm `TutorialPopup` có hiện nút cảm ứng khi chơi bằng cảm ứng chưa.
- Tượng tia `damage = 0`: kiểm hệ va chạm có bỏ qua đòn 0 sát thương (khi đó mất cả đẩy lùi) không.

## 7. Để người làm tự quyết
- Bố cục cụ thể từng chặng (kích thước, vị trí đèn dẫn, góc camera).
- Chọn con quái yếu nhất phù hợp (chậm, đi thẳng, vung đòn báo trước rõ) trong `entities/enemies/palace` hoặc
  `wildlife`, chỉnh chỉ số bằng một data riêng nếu cần.
- Chữ cụ thể của các câu gợi ý (ngắn, một câu).
- Tên khu hiện bằng `AreaTitleTrigger`.

## 8. Cách làm việc
- Làm trên nhánh mới tách từ `origin/main` mới nhất (worktree `wind-map-ui` chậm hơn main và còn thay đổi map Gió
  chưa commit).
- Mọi file mới/sửa phải được người dùng duyệt theo kế hoạch triển khai trước khi làm. Không commit/push khi chưa
  được yêu cầu. Không chạy test khi chưa được đồng ý.
