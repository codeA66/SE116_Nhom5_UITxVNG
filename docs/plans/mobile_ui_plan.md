# Kế hoạch UI cảm ứng cho web điện thoại

Chốt với người dùng 11/12/2026: chơi trên **trình duyệt điện thoại** (bản itch), điều khiển kiểu Liên Quân, có unit test
viết trước, thư mục `ui/hud/layout/touch_controls/` và `entities/player/aim/`. Yêu cầu thêm: **không làm nặng game**.

## 1. Điều khiển

| Nút | Chạm nhanh | Giữ và kéo |
|---|---|---|
| Đánh thường (`attack`) | Đánh ra trước mặt, soft lock nhẹ về quái phía trước (logic sẵn có của state Attack) | — |
| Cung (`aim`, giữ) | Kéo dây tới mức tối thiểu rồi bắn về quái gần / hướng đang nhìn | Mũi tên chỉ hướng, thả là bắn |
| Kỹ năng hướng: Gió, Lốc (`skill`), Phun lửa (`skill_fire`) | Dùng về quái gần nhất / hướng đang nhìn | Vạch ngắm dưới đất, thả là dùng |
| Kỹ năng chọn điểm: Mưa lửa (`skill_fire` cấp 2) | Dùng lên điểm trước mặt | Vòng tầm + điểm đích, thả là dùng |
| Chiêu cuối charm (`charm_ultimate` → `charm_ultimate_confirm`) | Bay lên rồi đáp vào điểm trước mặt | Kéo chọn điểm đáp, thả là xác nhận |
| Huỷ | | Kéo vào ô Huỷ (chỉ hiện lúc ngắm) rồi thả |
| Lướt, Tương tác, Băng (`skill_ice`), Tạm dừng, Túi đồ | Bấm là dùng | — |

Cần điều khiển nổi ở nửa trái. Nút Tương tác chỉ hiện khi có vật để tương tác; nút kỹ năng / cung chỉ hiện khi đã có.

## 2. Kiến trúc

- **Autoload `TouchControls`** (`ui/hud/layout/touch_controls/touch_controls.tscn`, CanvasLayer dưới menu tạm dừng):
  - Nhận biết chế độ: chạm màn hình → cảm ứng; chuột thật (không phải chuột giả do chạm tạo ra) → máy tính.
  - **Máy tính: không tạo nút nào**, không chạy gì. Nút chỉ tạo một lần ở lần chạm đầu tiên.
  - Chia ngón tay cho từng nút (nhiều ngón cùng lúc), nút gửi `InputEventAction` vào Input Map, nên state của player
    không cần biết đang chơi cảm ứng.
  - Giữ trạng thái ngắm (độ lệch kéo, tầm); sau khi thả giữ lại thêm một chút để state kịp đọc.
  - Chạm sinh "chuột trái giả" (Godot đổi chạm thành chuột cho menu). Ở chế độ cảm ứng, gỡ nút chuột khỏi các action
    chiến đấu để chạm không tự đánh; trở về chuột thì trả lại; `Settings` vẫn lưu đủ phím.
- **Dữ liệu** (`TouchLayoutData`, `TouchButtonData`): vị trí, cỡ, kiểu nút (bấm / giữ / ngắm), tầm, điều kiện hiện.
  Thêm kỹ năng mới = thêm một mục dữ liệu.
- **`entities/player/aim/`**: `AimCursor` đổi độ lệch kéo trên màn hình thành điểm trên mặt đất (đúng hướng nhìn thấy
  trên màn hình), `AimIndicator` vẽ vòng tầm + vạch + điểm đích, tạo một lần, chỉ cập nhật khi đang ngắm.
- **Player**: `get_aim_cursor()` thay chỗ đọc chuột trực tiếp (chuột như cũ; cảm ứng lấy điểm kéo, không ngắm thì INF →
  state tự dùng hướng trước mặt + soft lock).

## 3. Hiệu năng

- Máy tính: lớp cảm ứng rỗng, không xử lý mỗi frame.
- Điện thoại: không `_process` khi đứng yên; chỉ phản ứng theo sự kiện chạm. Cần điều khiển chỉ gửi lực khi ngón tay
  di chuyển. Vòng hồi chiêu vẽ lại chỉ trong lúc hồi. Chỉ báo ngắm chỉ chạy lúc đang ngắm, không đổ bóng.
- Không tạo node / mảng mới trong lúc chơi; nút vẽ bằng `_draw` và chỉ vẽ lại khi đổi trạng thái.

## 4. Web điện thoại

- `web_shell.html`: chạm lần đầu thì xin toàn màn hình và khoá xoay ngang (Chrome Android; Safari iPhone không hỗ trợ
  khoá, chưa kiểm tra), chặn cuộn / kéo tải lại trang.
- Màn dọc: hiện lời nhắc "Xoay ngang điện thoại".
- Lề an toàn (tai thỏ, góc bo) chỉnh trong dữ liệu bố cục.

## 5. Test

Test viết trước: `tests/ui/hud/touch_controls/test_touch_controls.tscn` (use case + test case trong đầu file). Sau đó chơi
thật trên điện thoại: hết tuyến Hub → khu Gió, nhiều ngón cùng lúc, kéo vào ô Huỷ, xoay máy, màn 16:9 và 19.5:9,
đo FPS và thời gian tải.

## 6. Để sau

- Tab Cài đặt "Cảm ứng" (cỡ nút, độ mờ, tay trái).
- Túi đồ: chạm chọn rồi chạm ô để gắn (hiện kéo thả dùng chạm giả lập chuột, cần thử trên máy thật).
- Màn rộng 19.5:9 đang có viền đen (co giãn `keep`); đổi sang `expand` ảnh hưởng khung hình máy tính, cần người dùng quyết.
