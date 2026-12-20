# Lag lúc chơi: Hub, Bãi Tập, map Gió (đo 16–17/12/2026)

Người dùng báo: lag ở cả editor, bản Windows và bản web. FPS thấp liên tục, khựng từng cú, và lag ngay sau khi vào map.
File này là **bước 3 (báo cáo)** của kế hoạch đo → báo cáo → sửa. Chưa sửa gì trong game.

## Máy và cách đo

- Laptop i5-1035G1 + GeForce MX230, Windows, Godot 4.7.2, renderer Compatibility.
- Cửa sổ 1280×720, vsync tắt. Chạy từ source (bản debug).
- Công cụ: autoload `PerfProbe` (`dev/tools/perf_probe/`).
  - Bấm F3 trong bản debug để bật / tắt ghi.
  - Chạy với `-- --perf-probe` để ghi suốt phiên.
  - Chạy với `-- --perf-bench=<khu>,<khu>` để đo tự động: vào từng khu, đứng ở từng điểm xuất hiện 8 giây.
  - Kết quả ghi vào `user://perf/` (CSV + bản tóm tắt).
- Save thật được chặn ghi trong lúc đo. Đã so mã hash `save_1.json`, `save_2.json`, `save_meta.cfg` trước và sau: giống nhau.
- Chẩn đoán GPU dùng script tạm ngoài project: đứng ở một điểm, tắt thử từng thứ rồi đo thời gian GPU vẽ.
  - Mỗi thứ chỉ tắt lúc đo, sau đó bật lại.
  - Mỗi phép đo lấy trung bình 60 frame, dao động khoảng ±1–2 ms.

Lưu ý khi đọc số:
- Cột `process_peak_ms` / `physics_peak_ms` lấy từ `Performance`.
  - Godot chỉ cập nhật cột này khoảng 1 lần/giây: đo thấy giá trị đứng yên suốt cả giây.
  - Vì vậy đây là mức đỉnh, không phải thời gian của từng frame. Thời gian frame thật là `frame_ms`.
- Lần đo đầu tiên bị sai do chính công cụ đo.
  - Để player không chết, em đặt máu tối đa 9999. HUD vẽ 9999 trái tim, sinh ra 18.700 lệnh vẽ.
  - Đã bỏ cách đó, giờ dùng damage modifier như cheat Bất tử. Số trong file này đều đo sau khi sửa.

## 1. Số đo nền (đứng ở từng điểm xuất hiện, 8 giây mỗi điểm)

| Khu | FPS trung bình theo điểm | 1% low thấp nhất | Lệnh vẽ | Tam giác |
|---|---|---|---|---|
| Hub | 70–84 | 15 (cổng Gió) | 330–370 | 0,9–1,1 triệu |
| Bãi Tập | 70 | 21 | 430 | 0,12 triệu |
| Gió tầng 1 | 35–76 | 11,5 | 340–1.080 | 0,19–0,51 triệu |
| Gió tầng 2 | 25–81 | 7,1 | 200–510 | 0,06–0,28 triệu |
| Gió tầng 3 | 35–70 | 9,9 | 220–550 | 0,28–0,67 triệu |

Nhận xét:
- **Gần như luôn nghẽn ở GPU.** Thời gian frame ≈ thời gian GPU vẽ: tầng 2 frame 28 ms thì GPU 27–28 ms, còn CPU vẽ chỉ khoảng 3 ms.
- Số lệnh vẽ thấp (200–1.100), nên không phải do quá nhiều lệnh vẽ.
- **Cùng một chỗ, GPU lúc nhanh lúc chậm gấp đôi.** Tầng 2 test_23:
  - lần đo nền (máy đã chạy 15 phút): GPU 27–38 ms;
  - lần chẩn đoán (máy nguội hơn): GPU 13,8 ms.
  - Card MX230 của laptop hạ xung khi nóng. Người chơi càng chơi lâu càng lag.
  - Giảm tải GPU cũng làm card đỡ nóng.
- **Khựng lúc đứng yên:** có 756 frame trên 45 ms.
  - 545 frame do GPU đột ngột chậm (11 → 46–75 ms trong hàng chục frame liền, lệnh vẽ không đổi). Khớp với hạ xung.
  - 211 frame do CPU, ví dụ tầng 2 test_2c: frame 100–145 ms trong khi GPU chỉ 20 ms. Chưa tìm ra nguồn, xem mục 4.
- **Lag ngay sau khi vào map:** frame đứng hình khi dựng khu là 0,9–3,2 s (tầng 3: 3,2 s, thêm 7.681 node trong 1 frame). Sau đó còn vài giây khựng. Phần này đã có trong `wind_load_lag_2026-12-04.md`.

## 2. GPU tốn vào đâu (tắt thử từng thứ, đo lúc máy nguội)

GPU tiết kiệm được bao nhiêu ms:

| Tắt thử | Gió T2 test_23 | Gió T2 laser court | Gió T1 test_04 | Gió T3 start | Hub cổng Gió | Bãi Tập |
|---|---|---|---|---|---|---|
| GPU lúc đầu | 13,8 | 15,1 | 11,3 | 12,4 | 10,1 | 5,8 |
| **Bóng đổ của đèn mặt trời** | **−4,6** | **−5,1** | **−5,1** | **−2,6** | **−4,6** | **−2,1** |
| Đèn omni/spot (53–59 đèn ở Gió) | −0,8 | 0 | −3,1 | −2,4 | −0,3 | −0,9 |
| Độ phân giải 3D giảm một nửa | −2,9 | −2,4 | −4,2 | −3,7 | −1,2 | −1,6 |
| Sương (fog) | −0,4 | −0,4 | −3,3 | −1,2 | −0,1 | −1,0 |
| Glow | 0 | −0,3 | −1,9 | −0,5 | −0,3 | −0,3 |
| Particle | −0,2 | −0,8 | −1,7 | +0,8 | +0,3 | −0,6 |
| Mesh trong suốt | 0 | +0,3 | −1,8 | −0,1 | −0,2 | +0,7 |

Kết luận:
1. **Bóng đổ đèn mặt trời là thứ tốn nhất: 35–45% thời gian GPU ở mọi khu.**
   - Đèn MoonLight của map Gió dùng mặc định 4 tầng bóng (PSSM 4 splits), `directional_shadow_max_distance = 80`.
   - Hub: `max_distance = 140`, kèm `shadow_blur = 2.5`.
   - Camera đặt ở 38 m, nghiêng 50°, FOV 30°. Mép trên màn hình chạm đất cách camera khoảng 51 m; cộng peek tối đa 8 m vẫn dưới 60 m.
   - Vì vậy phần bóng từ 60 m tới 80 m (Gió) hay tới 140 m (Hub) **không bao giờ lọt vào màn hình**, nhưng vẫn phải vẽ.
   - Mỗi tầng bóng vẽ lại toàn bộ vật đổ bóng trong vùng đó, kể cả vật ở phòng ngoài màn hình.
2. **Nhóm `Rooms` (toàn bộ phòng của một tầng) chiếm 5–11 ms GPU.** Một tầng nạp cả 10 phòng cùng lúc. Phòng ngoài màn hình vẫn đổ bóng vào vùng bóng.
3. Đèn omni/spot tốn 2–3 ms ở tầng 1 và tầng 3. Renderer Compatibility vẽ thêm một lượt cho mỗi đèn chiếu lên một vật.
4. Độ phân giải chỉ chiếm 1–4 ms, nên không phải nghẽn do tô điểm ảnh là chính.
5. Glow, particle và mesh trong suốt tốn ít.

## 3. Code chạy mỗi frame (soát code, chưa đo)

Phần lớn script đã tự tắt khi rảnh, khi ở ngoài màn hình (`OffscreenSleep`), hoặc dùng pool. **Không thấy code nào làm FPS thấp liên tục.**

Nghi gây khựng (CPU):
- `components/ai/offscreen_sleep/offscreen_sleep.gd:81-93`: mỗi lần quái ngủ hoặc thức, gọi `find_children("*")` trên toàn bộ cây con của quái, kể cả rig. Xoay camera trong phòng đông quái có thể làm nhiều con đổi trạng thái cùng một frame.
- `levels/zone_1_wind/level_1/lift/royal_wind_lift.tscn`: lúc thang chạy, `wind_zone_vfx.gd` dựng lại cả hiệu ứng cột gió mỗi frame (khoảng 45 lần `set_shader_parameter` và 1 raycast).
- 17 laser (`laser_vfx.gd`) chạy chu kỳ hiệu ứng liên tục, kể cả ngoài màn hình.

Nhỏ: `blob_shadow.gd` bắn 1 raycast mỗi tick vật lý cho mỗi nhân vật. `interactor_component.gd` gọi `get_overlapping_areas()` mỗi tick vật lý.

## 4. Thủ phạm xếp theo mức ảnh hưởng

| # | Thủ phạm | Ảnh hưởng đo được | Đề xuất sửa (giữ nguyên hình) |
|---|---|---|---|
| 1 | Bóng đèn mặt trời vẽ xa hơn màn hình và vẽ cả vật ngoài màn hình | 2–5 ms GPU, 35–45% | Giảm `directional_shadow_max_distance` về đúng tầm camera nhìn thấy. Bỏ đổ bóng ở vật không bao giờ đổ bóng lên chỗ nhìn thấy. Kiểm bằng ảnh chụp so sánh. |
| 2 | GPU hạ xung khi nóng | GPU chậm gấp 2 sau khoảng 15 phút | Không sửa trực tiếp được. Giảm tải GPU (mục 1, 3) thì đỡ nóng. |
| 3 | Đèn omni/spot nhiều | 2–3 ms ở tầng 1 và 3 | Đèn ở phòng ngoài màn hình hoặc ở xa: tắt bằng visibility range / theo phòng. Giảm phạm vi đèn chồng chéo nếu ảnh chụp không đổi. |
| 4 | Khựng CPU 100–145 ms lúc đứng yên (tầng 2) | 211 frame | Chưa rõ nguồn. Cần đo thêm bằng profiler theo hàm; nghi `OffscreenSleep` và laser. |
| 5 | Đứng hình khi dựng khu | 0,9–3,2 s | Đã có hướng xử lý trong tài liệu ngày 04/12. Làm sau các mục trên. |

## 5. Chưa làm / chưa đo được

- Mới đo ở 1280×720. Màn hình 1080p toàn màn hình sẽ tốn GPU hơn.
- Chưa đo bản Windows export và bản web bằng PerfProbe. Bản export cần chạy với `-- --perf-bench=...`.
- Kết quả GPU dao động theo nhiệt độ máy. Muốn so trước và sau khi sửa thì phải đo xen kẽ trong cùng một lần chạy.

## 6. Thử từng phương án (17/12): lợi GPU và độ đổi hình

Cách thử:
- Tắt/bật từng thứ ngay trong game, đo xen kẽ gốc → phương án → gốc để trừ ảnh hưởng nóng máy.
- Ảnh so sánh chụp liền nhau.
- Mây, gió, nước chuyển động làm 2 ảnh gốc liên tiếp đã lệch 1–50% điểm ảnh. Vì vậy chỉ coi là "đổi hình" khi lệch rõ hơn mức nhiễu này, và có xem lại bằng mắt.

| Phương án | Lợi GPU | Đổi hình | Kết luận |
|---|---|---|---|
| A1 giảm `directional_shadow_max_distance` | −1,9 đến +4,4 ms, không ổn định | không rõ | Bỏ |
| A2 bóng 2 tầng (PSSM2) thay 4 tầng | −1,1 đến −3,2 ms ở 6/6 điểm (lần thử đơn) | ≈ mức nhiễu | **Làm** |
| A4 `directional_shadow/size` 2048 thay 4096 | −0,9 đến −4,1 ms | bóng mềm hơn chút khi nhìn kỹ | **Làm** |
| A3 sàn mỏng không đổ bóng | ≈ 0 | ≈ 0 | Bỏ |
| A5 lọc bóng mềm thấp nhất, A6 `shadow_blur` 0 | không ổn định | ≈ 0 | Bỏ |
| B tắt đèn omni/spot ở xa / ngoài khung nhìn | ≈ 0 ms | 0 | **Bỏ**: đèn xa vốn không tốn; phần tốn là đèn đang chiếu chỗ nhìn thấy |

Đã sửa:
- `directional_shadow_mode = 1` cho MoonLight trong `wind_palace_lighting.tscn`, Sun trong `hub_scenery.tscn`, MoonLight trong `tutorial_lighting.tscn`.
- `rendering/lights_and_shadows/directional_shadow/size=2048` trong `project.godot`. Đây là thiết lập chung nên ảnh hưởng mọi map, kể cả Lửa và Băng.

Đo lại trên file đã sửa, 4 vòng xen kẽ, GPU ms trung bình:

| Điểm | Cũ (PSSM4 + 4096) | Mới | Lợi |
|---|---|---|---|
| Gió T2 test_23 | 14,2 | 11,3 | −20% |
| Gió T1 test_04 | 10,9 | 9,1 | −16% |
| Gió T3 start | 14,1 | 12,7 | −10% |
| Hub cổng Gió | 12,0 | 9,5 | −21% |
| Bãi Tập | 7,6 | 6,4 | −15% |

**VSync / giới hạn FPS:**
- File cài đặt trên máy người dùng có `vsync=false`, trong khi mặc định của game là bật.
- Thử nóng máy 29 phút ở Gió T2 test_23, sau khi đã sửa A2 + A4. Thứ tự: 12 phút giới hạn 60 FPS, 12 phút không giới hạn, 5 phút giới hạn 60 FPS.
  - Giới hạn 60 FPS: GPU 12,0–15,4 ms/frame, cuối pha còn 12,0–12,4 ms.
  - Không giới hạn: 72–75 FPS, GPU 13,0–13,7 ms/frame. Chậm hơn khoảng 10% mỗi frame, nhưng **không thấy hạ xung gấp đôi**.
- Vì vậy chưa chứng minh được "GPU chậm gấp 2 sau 15 phút" (mục 1) là do không giới hạn FPS.
  - Có thể do chế độ pin / nguồn điện, ứng dụng khác chạy cùng, hoặc mức nóng của máy lúc đo nền. Chưa kiểm chứng.
- Giới hạn FPS chỉ đáng làm nếu đo được lợi trên máy người dùng: tạm chưa code.
